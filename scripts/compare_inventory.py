#!/usr/bin/env python3
"""Diagnostic inventory benchmark; output parity mandatory, no auto-promotion."""
import argparse
import json
from pathlib import Path
import statistics
import subprocess

ROOT = Path(__file__).resolve().parents[1]
MODES = ("traversal", "compact", "graph")
CASES = ((5000, 500, 100), (25000, 1500, 100), (40000, 2500, 1030))
FIELDS = ("objects", "fonts", "changed", "rounds", "visits", "get_children", "get_regions",
          "get_type", "get_parent", "get_text", "is_visible", "build_ms", "scan_cpu_ms",
          "peak_scan_cpu_ms", "index_heap_kib", "retained_delta_kib")

def run(lua, mode, workload):
    proc = subprocess.run([lua, "tests/inventory_performance.lua", mode, *map(str, workload)],
                          cwd=ROOT, capture_output=True, text=True, timeout=180)
    if proc.returncode:
        raise RuntimeError(proc.stderr+"\n"+proc.stdout)
    lines = [line for line in proc.stdout.splitlines() if line.startswith("INVENTORY\t")]
    assert len(lines) == 1, proc.stdout
    _, actual, *values = lines[0].split("\t")
    assert actual == mode and len(values) == len(FIELDS)
    return dict(zip(FIELDS, map(float, values)))

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--lua", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    workloads, checks = {}, {}
    for case in CASES:
        key = "_".join(map(str, case))
        samples = {mode: [] for mode in MODES}
        for repeat in range(3):
            for mode in MODES if repeat % 2 == 0 else reversed(MODES):
                samples[mode].append(run(args.lua, mode, case))
        medians = {mode: {field: statistics.median(row[field] for row in rows) for field in FIELDS}
                   for mode, rows in samples.items()}
        for mode, rows in samples.items():
            n, fonts, changed = case
            checks[key+"/"+mode+"/scope_counts"] = all(
                (r["objects"], r["fonts"], r["changed"], r["rounds"]) == (n, fonts, changed, 5)
                and r["visits"] == (n if mode=="traversal" else fonts)*5 for r in rows)
            if mode != "traversal":
                checks[key+"/"+mode+"/no_tree_enumeration"] = all(
                    r["get_children"]==0 and r["get_regions"]==0 and r["get_type"]==0 for r in rows)
        workloads[key] = {"samples": samples, "medians": medians}
    report = {"schema_version":1,"comparison":"inventory_prototype","lua":args.lua,
              "candidate_commit":subprocess.check_output(["git","rev-parse","HEAD"], cwd=ROOT,text=True).strip(),
              "checks":{"output_parity":True,**checks},"workloads":workloads,
              "production_inventory_enabled":False,
              "limitations":["Ordinary reachable mock parent-linked tree, not global client UI inventory.",
                             "Each mode first performs the same production warm-up scan; build_ms is additional inventory setup. Five scan rounds include actual production text inspection and current access checks.",
                             "Known-index scans read every indexed text; no assumption that all native writes trigger events.",
                             "Graph edges are weak observations, not access permission; membership is checked from current parents.",
                             "No new/hidden/reparented object may be assumed covered by a known-only scan; discovery and lifecycle tests separate. No runtime or FPS gain claimed.",
                             "CPU/heap diagnostic only; prototype is not automatically selected. Existing runtime performance gates remain mandatory."]}
    args.output.write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print(json.dumps({"candidate_commit":report["candidate_commit"],"lua":args.lua,"comparison":report["comparison"],
                      "checks":report["checks"],"medians":{k:v["medians"] for k,v in workloads.items()}},indent=2))
    if not all(report["checks"].values()):
        raise SystemExit("inventory count/parity failure")
if __name__=="__main__":
    main()
