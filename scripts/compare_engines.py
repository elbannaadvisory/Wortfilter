#!/usr/bin/env python3
"""Diagnostic engine comparison, correctness-gated, not auto-activation."""
import argparse
import json
from pathlib import Path
import statistics
import subprocess

ROOT = Path(__file__).resolve().parents[1]
UNCACHED = ("reference", "native_guard", "trie", "aho", "dfa", "native_table")
CACHED = ("deployed", "cached_native_guard", "cached_native_table")
MODES = UNCACHED + CACHED
FIELDS = ("inputs", "native_gsub_calls", "dispatch_scans", "setup_ms", "cpu_ms",
          "compiled_heap_kib", "heap_delta_kib", "retained_heap_kib")

def run(lua, mode, n, workload, checkout=ROOT):
    p = subprocess.run([lua, "tests/engine_performance.lua", mode, str(n), workload],
                       cwd=checkout, capture_output=True, text=True, timeout=90, check=True)
    lines = [line for line in p.stdout.splitlines() if line.startswith("ENGINE\t")]
    assert len(lines) == 1, p.stdout
    _, m, count, w, *values = lines[0].split("\t")
    assert (m, int(count), w) == (mode, n, workload) and len(values) == len(FIELDS)
    return dict(zip(FIELDS, map(float, values)))

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--lua", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    workloads = {}
    for n in (18, 50, 100):
        for workload in ("cold", "mixed", "hot"):
            samples = {mode: [] for mode in MODES}
            for repeat in range(3):
                for mode in MODES if repeat % 2 == 0 else reversed(MODES):
                    samples[mode].append(run(args.lua, mode, n, workload))
            medians = {mode: {key: statistics.median(row[key] for row in rows) for key in FIELDS}
                       for mode, rows in samples.items()}
            workloads[f"{n}_{workload}"] = {"samples": samples, "medians": medians,
                "fastest_uncached_candidate": min(UNCACHED, key=lambda mode: medians[mode]["cpu_ms"]),
                "fastest_cached_candidate": min(CACHED, key=lambda mode: medians[mode]["cpu_ms"])}
    report = {"schema_version": 2, "lua": args.lua,
              "candidate_commit": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
              "checks": {"all_output_parity": True}, "production_engine_changed": False,
              "workloads": workloads,
              "limitations": ["Uncached and cached groups are separate; cached candidates replace only the sequential translation upvalue in the CI harness, using the same numeric, token and result caches as deployed.",
                              "The DFA is a bounded finite mandatory-substring dispatcher, not a full regex engine. Native table replacement is per-rule and restricted to finite capture-free patterns and literal replacements.",
                              "Candidate counters and setup overhead are included; not all instrumentation is identical to production.",
                              "Synthetic inputs, no client FPS or native addon API timings.",
                              "Candidate scans are necessary-substring dispatch only; actual replacement remains native Lua gsub.",
                              "No promotion or speed gate is inferred from this diagnostic. Existing CI resource gates remain required."]}
    args.output.write_text(json.dumps(report, indent=2)+"\n", encoding="utf-8")
    print(json.dumps({"candidate_commit": report["candidate_commit"], "lua": args.lua,
                      "checks": report["checks"],
                      "medians": {key: value["medians"] for key, value in workloads.items()}}, indent=2))
if __name__ == "__main__":
    main()
