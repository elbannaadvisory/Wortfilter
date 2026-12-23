#!/usr/bin/env python3
"""Paired Show burst comparison against successful 0.7.24."""
import argparse
import json
from pathlib import Path
import statistics
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
BASELINE="b7d213e1e8e83f6cea7a8f0a82e8981a9675ca53"
FIELDS=("events","text_reads","font_parent_reads","gsub_calls","cpu_ms","peak_batch_ms","heap_delta_kib","retained_heap_kib")
def run(lua,checkout,mode):
    p=subprocess.run([lua,str(ROOT/"tests/show_hotpath_performance.lua"),mode],cwd=checkout,
                     capture_output=True,text=True,timeout=90)
    if p.returncode: raise RuntimeError(p.stderr+"\n"+p.stdout)
    rows=[line.split("\t") for line in p.stdout.splitlines() if line.startswith("SHOW\t")]
    assert len(rows)==1 and rows[0][1]==mode and len(rows[0][2:])==len(FIELDS),p.stdout
    return dict(zip(FIELDS,map(float,rows[0][2:])))
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--lua",required=True)
    parser.add_argument("--output",required=True,type=Path)
    args=parser.parse_args()
    checks,workloads={},{}
    with tempfile.TemporaryDirectory(prefix="wortfilter-show-") as tmp:
        old=Path(tmp)/"baseline"
        subprocess.run(["git","worktree","add","--detach",str(old),BASELINE],cwd=ROOT,check=True)
        try:
            path="tests/regression.lua"
            assert (ROOT/path).read_bytes().split(b'\ncase("',1)[0]==(old/path).read_bytes().split(b'\ncase("',1)[0],"fixture drift"
            for mode in ("font","mixed"):
                samples={"baseline":[],"candidate":[]}
                for repeat in range(3):
                    for name in ("baseline","candidate") if repeat%2==0 else ("candidate","baseline"):
                        samples[name].append(run(args.lua,old if name=="baseline" else ROOT,mode))
                medians={k:{field:statistics.median(r[field] for r in rows) for field in FIELDS} for k,rows in samples.items()}
                a,b=medians["baseline"],medians["candidate"]
                checks[mode+"/counts_equal"]=all(len({r[field] for rows in samples.values() for r in rows})==1 for field in FIELDS[:4])
                for metric in ("cpu_ms","peak_batch_ms"):
                    checks[mode+"/"+metric]=not (b[metric]>a[metric]*1.25 and b[metric]-a[metric]>2)
                checks[mode+"/heap"]=b["retained_heap_kib"]-a["retained_heap_kib"]<=64
                workloads[mode]={"samples":samples,"medians":medians}
        finally:
            subprocess.run(["git","worktree","remove","--force",str(old)],cwd=ROOT,check=True)
    report={"schema_version":1,"comparison":"show_hotpath","baseline_commit":BASELINE,
            "candidate_commit":subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip(),
            "lua":args.lua,"checks":{"output_parity":True,**checks},"workloads":workloads,
            "limits":{"cpu_ratio":1.25,"cpu_margin_ms":2,"heap_margin_kib":64,"user_approved":False},
            "limitations":["Mock Show callbacks and direct native-like writes; no actual client FPS.",
                           "Peak is a 1000-event batch, not a frame. All text read/parent and pattern counts must remain equal.",
                           "No existing gate removed. Additional checks are provisional noise-tolerant tripwires."]}
    args.output.write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(report,indent=2))
    if not all(report["checks"].values()): raise SystemExit("Show hot-path regression")
if __name__=="__main__": main()
