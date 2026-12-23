#!/usr/bin/env python3
"""Paired same-host comparison against the last successful engine version."""
import argparse
import json
from pathlib import Path
import statistics
import subprocess
import tempfile
import compare_performance as performance
import compare_async as async_compare
import compare_engines as engines
from recent_count_contract import operation_checks

ROOT = Path(__file__).resolve().parents[1]
BASELINES = {"0.7.17": "1305ce63ec843a7684eb757093c1ba218673fc96",
             "0.7.18": "a156b368624756d1a9a93cf37dc771abe084694e"}
# Additional provisional tripwires; the original 0.7.0 and async gates remain.
CPU_RATIO, CPU_MARGIN_MS, HEAP_MARGIN_KIB = 1.25, 2.0, 64.0

def harness_equal(old):
    for name in ("tests/engine_candidates.lua", "tests/engine_performance.lua", "tests/async_performance.lua"):
        assert (ROOT/name).read_bytes() == (old/name).read_bytes(), "harness drift: "+name
    name = "tests/regression.lua"
    assert (ROOT/name).read_bytes().split(b'\ncase("',1)[0] == (old/name).read_bytes().split(b'\ncase("',1)[0], "fixture drift"

def collect(lua, checkout):
    result = {}
    base = performance.run(lua, checkout)["workloads"]
    for name, row in base.items():
        result["core/"+name] = {"cpu_ms": row["cpu_ms"], "retained_kib": row["retained_delta_kib"],
                                "counts": {key: row[key] for key in performance.FIELDS[:7]}}
    for count in (18, 50, 100):
        for workload in ("cold", "mixed", "hot"):
            row = engines.run(lua, "deployed", count, workload, checkout)
            result[f"engine/{count}_{workload}"] = {"cpu_ms": row["cpu_ms"], "retained_kib": row["retained_heap_kib"],
                    "counts": {key: row[key] for key in ("inputs","native_gsub_calls")}}
    for scenario in ("normal","combat","normal_refresh","combat_refresh"):
        for mode in ("sync","async"):
            row = async_compare.run(lua, mode, scenario, checkout)
            result[f"title/{scenario}_{mode}"] = {"cpu_ms": row["total_cpu_ms"], "peak_cpu_ms": row["peak_batch_cpu_ms"],
                    "retained_kib": row["retained_heap_kib"], "callback_ticks": row["max_hidden_callback_ticks"],
                    "counts": {key: row[key] for key in ("titles","shown_initially","raw_publications","plate_lookups",
                        "tooltip_reads","empty_initially","show_calls","hide_calls","text_writes","empty_writes")}}
    return result

def median(rows):
    out = {}
    for key in rows[0]:
        samples = [r[key] for r in rows]
        counts = samples[0]["counts"]
        assert all(r["counts"] == counts for r in samples), "nondeterministic counts: "+key
        out[key] = {"counts": counts, **{k: statistics.median(r[k] for r in samples)
                    for k in samples[0] if k != "counts"}}
    return out

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--lua", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--baseline", choices=tuple(BASELINES), default="0.7.17")
    args = parser.parse_args()
    baseline = BASELINES[args.baseline]
    samples = {"baseline": [], "candidate": []}
    with tempfile.TemporaryDirectory(prefix="wortfilter-recent-") as tmp:
        old = Path(tmp)/"baseline"
        subprocess.run(["git","worktree","add","--detach",str(old),baseline], cwd=ROOT, check=True)
        try:
            harness_equal(old)
            for i in range(3):
                for name in (("baseline","candidate") if i%2==0 else ("candidate","baseline")):
                    samples[name].append(collect(args.lua, old if name=="baseline" else ROOT))
        finally:
            subprocess.run(["git","worktree","remove","--force",str(old)], cwd=ROOT, check=True)
    medians = {k: median(v) for k,v in samples.items()}
    checks = {}
    for key, before in medians["baseline"].items():
        after = medians["candidate"][key]
        checks.update(operation_checks(key, args.baseline, before["counts"], after["counts"]))
        for metric in ("cpu_ms","peak_cpu_ms"):
            if metric in before:
                checks[key+"/"+metric] = not (after[metric] > before[metric]*CPU_RATIO
                                               and after[metric]-before[metric] > CPU_MARGIN_MS)
        checks[key+"/heap"] = after["retained_kib"]-before["retained_kib"] <= HEAP_MARGIN_KIB
    report = {"schema_version":2,"comparison":"recent_release","baseline_commit":baseline,"baseline_version":args.baseline,
              "candidate_commit":subprocess.check_output(["git","rev-parse","HEAD"], cwd=ROOT,text=True).strip(),
              "lua":args.lua,"checks":checks,"medians":medians,"samples":samples,
              "count_contract":{"workload":"core/casts_and_cvars","baseline_cvar_reads":6,
                                "candidate_cvar_reads":8,"phase":"startup only",
                                "new_options":["nameplateMaxDistance","nameplatePlayerMaxDistance"],
                                "steady_state_additional_reads":0,
                                "verification":"required named Lua lifecycle regressions plus exact count contract self-test",
                                "scope":"only pinned 0.7.17 and 0.7.18, fixture has neither range option"},
              "limits":{"samples":3,"cpu_ratio":CPU_RATIO,"cpu_absolute_margin_ms":CPU_MARGIN_MS,
                        "heap_delta_kib":HEAP_MARGIN_KIB,"user_approved":False},
              "limitations":["Identical mock fixtures and workload harnesses, not actual client FPS.",
                             "Sub-margin regressions are reported but do not fail this noisy timing gate.",
                             "Callback ticks are logical steps; existing async bounds remain mandatory.",
                             "The historical casts fixture includes startup. Exactly two new CVar probes are required, not a general operation-count tolerance. All other counters remain equal; independent lifecycle tests distinguish startup and steady state."]}
    args.output.write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(report,indent=2))
    if not all(checks.values()):
        raise SystemExit("Recent-version regression: "+", ".join(k for k,v in checks.items() if not v))
if __name__=="__main__":
    main()
