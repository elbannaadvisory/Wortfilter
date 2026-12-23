#!/usr/bin/env python3
"""Cold plus dynamic production traversal against the pinned 0.7.18."""
import argparse
import json
from pathlib import Path
import statistics
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
BASELINE="a156b368624756d1a9a93cf37dc771abe084694e"
HARNESS=ROOT/"tests/inventory_lifecycle_runtime.lua"
CASES=((5000,500,100),(25000,1500,100),(40000,2500,1030))
FIELDS=("objects","fonts","changed","rounds","observed_updates","native_updates","new_fonts","visits",
        "cold_type_queries","total_type_queries","get_parent","get_text","get_children","get_regions","is_visible",
        "cold_cpu_ms","dynamic_cpu_ms","peak_round_cpu_ms","cold_heap_kib","retained_heap_kib")
def run(lua,checkout,case):
    p=subprocess.run([lua,str(HARNESS),*map(str,case)],cwd=checkout,capture_output=True,text=True,timeout=180)
    if p.returncode: raise RuntimeError(p.stderr+"\n"+p.stdout)
    lines=[line for line in p.stdout.splitlines() if line.startswith("LIFECYCLE\t")]
    assert len(lines)==1,p.stdout
    values=lines[0].split("\t")[1:]
    assert len(values)==len(FIELDS)
    return dict(zip(FIELDS,map(float,values)))
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--lua",required=True)
    parser.add_argument("--output",required=True,type=Path)
    args=parser.parse_args()
    checks,workloads={},{}
    with tempfile.TemporaryDirectory(prefix="wortfilter-lifecycle-") as tmp:
        old=Path(tmp)/"baseline"
        subprocess.run(["git","worktree","add","--detach",str(old),BASELINE],cwd=ROOT,check=True)
        try:
            path="tests/regression.lua"
            assert (ROOT/path).read_bytes().split(b'\ncase("',1)[0]==(old/path).read_bytes().split(b'\ncase("',1)[0],"fixture drift"
            for case in CASES:
                n,fonts,changed=case
                key="_".join(map(str,case))
                samples={"baseline":[],"candidate":[]}
                for repeat in range(3):
                    for mode in ("baseline","candidate") if repeat%2==0 else ("candidate","baseline"):
                        samples[mode].append(run(args.lua,old if mode=="baseline" else ROOT,case))
                medians={mode:{k:statistics.median(r[k] for r in rows) for k in FIELDS} for mode,rows in samples.items()}
                a,b=medians["baseline"],medians["candidate"]
                checks[key+"/same_coverage_counts"]=all(
                    len({r[k] for rows in samples.values() for r in rows})==1
                    for k in ("visits","observed_updates","native_updates","new_fonts","get_parent","get_text","get_children","get_regions","is_visible"))
                checks[key+"/cold_types"]=all(r["cold_type_queries"]==n for rows in samples.values() for r in rows)
                # Five newly created FontStrings and one detached root only.
                checks[key+"/new_type_queries"]=all(r["total_type_queries"]-r["cold_type_queries"]==6 for r in samples["candidate"])
                for metric in ("cold_cpu_ms","dynamic_cpu_ms","peak_round_cpu_ms"):
                    checks[key+"/"+metric]=not (b[metric]>a[metric]*1.25 and b[metric]-a[metric]>2)
                for metric in ("cold_heap_kib","retained_heap_kib"):
                    checks[key+"/"+metric]=b[metric]-a[metric]<=64
                workloads[key]={"samples":samples,"medians":medians}
        finally:
            subprocess.run(["git","worktree","remove","--force",str(old)],cwd=ROOT,check=True)
    report={"schema_version":1,"comparison":"inventory_lifecycle_runtime","baseline_commit":BASELINE,
            "candidate_commit":subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip(),
            "lua":args.lua,"checks":{"output_parity":True,**checks},"workloads":workloads,
            "limits":{"cpu_ratio":1.25,"cpu_margin_ms":2,"heap_margin_kib":64,"user_approved":False},
            "limitations":["Cold scan includes initial classification; fixture construction excluded equally.",
                           "Dynamic CPU includes setters, native-like writes, moves, new objects, and complete current traversal. Detached roots explicitly passed, not assumed discovered globally.",
                           "Known-only scheduler is deliberately not substituted for complete discovery.",
                           "Simulated access and visibility; no real client frame-time, secure renderer or universal coverage proof."]}
    args.output.write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(report,indent=2))
    if not all(report["checks"].values()): raise SystemExit("inventory lifecycle regression")
if __name__=="__main__": main()
