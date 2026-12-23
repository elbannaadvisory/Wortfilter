#!/usr/bin/env python3
"""Measure dynamic identity inventory cost, not just static known reads."""
import argparse
import json
from pathlib import Path
import statistics
import subprocess
ROOT=Path(__file__).resolve().parents[1]
MODES=("traversal","identity")
CASES=((5000,500,100),(25000,1500,100),(40000,2500,1030))
FIELDS=("objects","fonts","changed","rounds","observed_updates","unknown_updates","build_visits",
        "known_visits","reconcile_visits","build_ms","total_cpu_ms","peak_round_cpu_ms","index_heap_kib","retained_delta_kib")
def run(lua,mode,case):
    p=subprocess.run([lua,"tests/inventory_dynamic_performance.lua",mode,*map(str,case)],cwd=ROOT,
                     capture_output=True,text=True,timeout=180)
    if p.returncode: raise RuntimeError(p.stderr+"\n"+p.stdout)
    lines=[line for line in p.stdout.splitlines() if line.startswith("DYNAMIC\t")]
    assert len(lines)==1,p.stdout
    _,actual,*values=lines[0].split("\t")
    assert actual==mode and len(values)==len(FIELDS)
    return dict(zip(FIELDS,map(float,values)))
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--lua",required=True)
    parser.add_argument("--output",required=True,type=Path)
    args=parser.parse_args()
    workloads,checks={},{}
    for case in CASES:
        key="_".join(map(str,case)); n,fonts,changed=case
        samples={mode:[] for mode in MODES}
        for repeat in range(3):
            for mode in MODES if repeat%2==0 else reversed(MODES):
                samples[mode].append(run(args.lua,mode,case))
        for mode,rows in samples.items():
            checks[key+"/"+mode+"/observed_and_unknown"]=all(
                r["observed_updates"]==changed*5 and r["unknown_updates"]==min(changed,fonts-changed)*5 for r in rows)
            checks[key+"/"+mode+"/discovery_counts"]=all(
                r["build_visits"]==(n if mode=="identity" else 0)
                and r["known_visits"]==(fonts*4 if mode=="identity" else 0)
                and r["reconcile_visits"]==(n+1 if mode=="identity" else 5*n+1) for r in rows)
        medians={mode:{field:statistics.median(r[field] for r in rows) for field in FIELDS} for mode,rows in samples.items()}
        workloads[key]={"samples":samples,"medians":medians}
    report={"schema_version":1,"comparison":"inventory_dynamic","lua":args.lua,
            "candidate_commit":subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip(),
            "checks":{"output_parity":True,**checks},"workloads":workloads,"production_inventory_enabled":False,
            "limitations":["Synthetic event model; production setters already filter synchronously in both paths.",
                           "Unknown native writes to known fonts checked every round; new unknown font appears on the final authoritative pass. No earlier-discovery guarantee inferred.",
                           "Discovery has a 64-object step cap in the prototype, not a measured frame-time bound. Benchmark drains all steps in one round; peak round includes total drain.",
                           "Initial inventory build, observed registry maintenance, relocation, known scans and one full reconciliation charged. No actual client frame timing.",
                           "No production hook integration, adaptive scheduler or automatic promotion. Existing performance gates unchanged."]}
    args.output.write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print(json.dumps({**{k:v for k,v in report.items() if k!="workloads"},"medians":{k:v["medians"] for k,v in workloads.items()}},indent=2))
    if not all(report["checks"].values()): raise SystemExit("dynamic inventory parity/count failure")
if __name__=="__main__": main()
