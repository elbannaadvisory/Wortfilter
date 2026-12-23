#!/usr/bin/env python3
"""Compare owned-title modes without weakening the existing 0.7.0 gates."""
import argparse
import json
from pathlib import Path
import statistics
import subprocess

ROOT = Path(__file__).resolve().parents[1]
FIELDS = ["titles", "shown_initially", "raw_publications", "callbacks", "plate_lookups",
          "tooltip_reads", "event_cpu_ms", "callback_cpu_ms", "peak_batch_cpu_ms",
          "total_cpu_ms", "mean_hidden_callback_ticks", "max_hidden_callback_ticks", "retained_heap_kib",
          "empty_initially", "show_calls", "hide_calls", "text_writes", "empty_writes"]

def run(lua, mode, scenario, checkout=ROOT):
    result = subprocess.run([lua, "tests/async_performance.lua", mode, scenario],
                            cwd=checkout, capture_output=True, text=True, timeout=90, check=True)
    lines = [line for line in result.stdout.splitlines() if line.startswith("ASYNC\t")]
    assert len(lines) == 1, result.stdout
    _, actual_mode, actual_scenario, *values = lines[0].split("\t")
    assert (actual_mode, actual_scenario) == (mode, scenario) and len(values) == len(FIELDS)
    return dict(zip(FIELDS, map(float, values)))

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--lua", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    reports, checks = {}, {}
    for scenario in ("normal", "combat", "normal_refresh", "combat_refresh"):
        samples = {"sync": [], "async": []}
        for repeat in range(3):
            for mode in (("sync", "async") if repeat % 2 == 0 else ("async", "sync")):
                samples[mode].append(run(args.lua, mode, scenario))
        medians = {mode: {field: statistics.median(row[field] for row in rows) for field in FIELDS}
                   for mode, rows in samples.items()}
        s, a = medians["sync"], medians["async"]
        checks[scenario+"_visibility"] = all(row["raw_publications"] == 0 and row["shown_initially"] == (96 if mode=="sync" else 0)
                                            for mode, rows in samples.items() for row in rows)
        checks[scenario+"_bounded_latency"] = all(0 < row["callbacks"] <= 96 and 0 < row["max_hidden_callback_ticks"] <= 96 for row in samples["async"])
        checks[scenario+"_same_sources"] = all(row["tooltip_reads"] == 96 for rows in samples.values() for row in rows)
        # One authoritative native lookup per deferred publication; initial
        # adds also perform one discovery lookup. Warm refresh reuses discovery.
        checks[scenario+"_bounded_native_lookups"] = all(
            row["plate_lookups"] == ((0 if scenario.endswith("_refresh") else 96) + (96 if mode=="async" else 0))
            for mode, rows in samples.items() for row in rows)
        checks[scenario+"_empty_pending"] = all(row["empty_initially"] == 96 for row in samples["async"])
        checks[scenario+"_no_hide"] = all(row["hide_calls"] == 0 for rows in samples.values() for row in rows)
        checks[scenario+"_show_only_activation"] = all(row["show_calls"] == (0 if scenario.endswith("_refresh") else 96)
                                                       for rows in samples.values() for row in rows)
        checks[scenario+"_bounded_writes"] = all(row["empty_writes"] == (0 if scenario.endswith("_refresh") and mode=="sync" else 96)
                                                and row["text_writes"] == (96 if scenario.endswith("_refresh") and mode=="sync" else 192)
                                                for mode, rows in samples.items() for row in rows)
        checks[scenario+"_cpu"] = not (a["total_cpu_ms"] > s["total_cpu_ms"]*1.5 and a["total_cpu_ms"]-s["total_cpu_ms"] > 10)
        checks[scenario+"_heap"] = a["retained_heap_kib"]-s["retained_heap_kib"] <= 512
        reports[scenario] = {"samples": samples, "medians": medians}
    report = {"schema_version": 2, "lua": args.lua, "candidate_commit": subprocess.check_output(["git","rev-parse","HEAD"], cwd=ROOT, text=True).strip(),
              "workloads": reports, "checks": checks,
              "limits": {"samples": 3, "cpu_ratio": 1.5, "cpu_absolute_margin_ms": 10, "heap_delta_kib": 512, "user_approved": False},
              "limitations": ["One simulated 96-nameplate event burst per workload, including cold activation and warm label refresh; no real client or GPU frame evidence.",
                              "Legacy hidden_callback_ticks fields now describe time to nonempty validated content, not label visibility; logical steps are not milliseconds or physical frames.",
                              "Peak is max(event-burst CPU, individual callback CPU); excludes snapshot checks and host wait time.",
                              "Retained heap includes test fixture and bookkeeping. The existing pinned 0.7.0 comparison remains a separate required gate."]}
    args.output.write_text(json.dumps(report,indent=2)+"\n", encoding="utf-8")
    print(json.dumps(report,indent=2))
    if not all(checks.values()):
        raise SystemExit("Async comparison failed: "+", ".join(k for k,v in checks.items() if not v))
if __name__=="__main__":
    main()
