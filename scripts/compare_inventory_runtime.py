#!/usr/bin/env python3
"""Paired actual runtime full-traversal comparison, same harness and coverage."""
import argparse
import json
from pathlib import Path
import statistics
import subprocess
import tempfile
ROOT=Path(__file__).resolve().parents[1]
BASELINES={"0.7.20":"7673135b91f62fd6fd003b8192a60e214abd37a3","0.7.21":"7fdcf6ac5fb7f658da57f70dd1631bfba332d6e5"}
CASES=((5000,500,100),(25000,1500,100),(40000,2500,1030))
from compare_inventory import FIELDS
def run(lua,checkout,case):
    p=subprocess.run([lua,"tests/inventory_performance.lua","traversal",*map(str,case)],cwd=checkout,
                     capture_output=True,text=True,timeout=180)
    if p.returncode: raise RuntimeError(p.stderr+"\n"+p.stdout)
    lines=[line for line in p.stdout.splitlines() if line.startswith("INVENTORY\t")]
    assert len(lines)==1,p.stdout
    _,mode,*values=lines[0].split("\t")
    assert mode=="traversal" and len(values)==len(FIELDS)
    return dict(zip(FIELDS,map(float,values)))
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--lua",required=True)
    parser.add_argument("--output",required=True,type=Path)
    parser.add_argument("--baseline",choices=tuple(BASELINES),default="0.7.20")
    args=parser.parse_args()
    baseline=BASELINES[args.baseline]
    workloads,checks={},{}
    with tempfile.TemporaryDirectory(prefix="wortfilter-inventory-runtime-") as tmp:
        old=Path(tmp)/"baseline"
        subprocess.run(["git","worktree","add","--detach",str(old),baseline],cwd=ROOT,check=True)
        try:
            path="tests/inventory_performance.lua"
            assert (ROOT/path).read_bytes()==(old/path).read_bytes(),"benchmark drift"
            path="tests/regression.lua"
            assert (ROOT/path).read_bytes().split(b'\ncase("',1)[0]==(old/path).read_bytes().split(b'\ncase("',1)[0],"fixture drift"
            for case in CASES:
                n,fonts,changed=case
                key="_".join(map(str,case)); samples={"baseline":[],"candidate":[]}
                for repeat in range(3):
                    for mode in ("baseline","candidate") if repeat%2==0 else ("candidate","baseline"):
                        samples[mode].append(run(args.lua,old if mode=="baseline" else ROOT,case))
                medians={mode:{k:statistics.median(r[k] for r in rows) for k in FIELDS} for mode,rows in samples.items()}
                a,b=medians["baseline"],medians["candidate"]
                expected_baseline=5*n if args.baseline=="0.7.20" else 5*(n-fonts)
                checks[key+"/type_queries"]=all(r["get_type"]==expected_baseline for r in samples["baseline"]) and all(
                    r["get_type"]==0 for r in samples["candidate"])
                checks[key+"/same_coverage_counts"]=all(
                    len({r[k] for rows in samples.values() for r in rows})==1
                    for k in ("visits","get_children","get_regions","get_parent","get_text","is_visible"))
                checks[key+"/cpu"]=not (b["scan_cpu_ms"]>a["scan_cpu_ms"]*1.25 and b["scan_cpu_ms"]-a["scan_cpu_ms"]>2)
                checks[key+"/peak"]=not (b["peak_scan_cpu_ms"]>a["peak_scan_cpu_ms"]*1.25 and b["peak_scan_cpu_ms"]-a["peak_scan_cpu_ms"]>2)
                checks[key+"/heap"]=b["retained_delta_kib"]-a["retained_delta_kib"]<=64
                workloads[key]={"samples":samples,"medians":medians}
        finally:
            subprocess.run(["git","worktree","remove","--force",str(old)],cwd=ROOT,check=True)
    report={"schema_version":1,"comparison":"inventory_runtime","baseline_commit":baseline,"baseline_version":args.baseline,
            "candidate_commit":subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip(),
            "lua":args.lua,"checks":{"output_parity":True,**checks},"workloads":workloads,
            "limits":{"cpu_ratio":1.25,"cpu_margin_ms":2,"heap_margin_kib":64,"user_approved":False},
            "limitations":["Same mock tree and production traversal; no scheduling or discovery cadence change.",
                           "Warm initial scan excluded in both paths; tests compare repeated scans.",
                           "No actual client CPU/FPS or proof of native object identity lifetime beyond API assumptions."]}
    args.output.write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(report,indent=2))
    if not all(report["checks"].values()): raise SystemExit("inventory runtime regression")
if __name__=="__main__": main()
