#!/usr/bin/env python3
"""Compare the same simulated workloads against the pinned 0.7.0 baseline."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BASELINE = "b29d7639d426d9712be16f042b80f3f7c1f80aaa"
FIELDS = ["gsub_calls", "plate_lookups", "tooltip_reads", "cvar_reads",
          "plate_lists", "font_reads", "timer_callbacks", "cpu_ms",
          "heap_delta_kib", "retained_delta_kib"]
WORKLOADS = {"numeric", "cache_churn", "cache_working_set", "text_reuse", "casts_and_cvars", "fallback_queue"}

def run(lua, checkout):
    result = subprocess.run(
        [lua, str(ROOT / "tests/performance.lua"), str(ROOT / "tests/regression.lua")],
        cwd=checkout, capture_output=True, text=True, timeout=90, check=True,
    )
    rows = {}
    version = None
    for line in result.stdout.splitlines():
        if not line.startswith("METRIC\t"):
            continue
        _, name, version, *values = line.split("\t")
        assert name not in rows and len(values) == len(FIELDS), line
        rows[name] = {field: (int(value) if i < 7 else float(value))
                      for i, (field, value) in enumerate(zip(FIELDS, values))}
    assert set(rows) == WORKLOADS, result.stdout
    return {"version": version, "workloads": rows}

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--lua", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="wortfilter-baseline-") as tmp:
        checkout = Path(tmp) / "baseline"
        subprocess.run(["git", "worktree", "add", "--detach", str(checkout), BASELINE],
                       cwd=ROOT, check=True)
        try:
            baseline = run(args.lua, checkout)
            candidate = run(args.lua, ROOT)
        finally:
            subprocess.run(["git", "worktree", "remove", "--force", str(checkout)], cwd=ROOT, check=True)
    old, new = baseline["workloads"], candidate["workloads"]
    assert baseline["version"] == "0.7.0"
    checks = {
        "numeric_fewer_gsub_calls": new["numeric"]["gsub_calls"] < old["numeric"]["gsub_calls"],
        "cache_churn_fewer_gsub_calls": new["cache_churn"]["gsub_calls"] < old["cache_churn"]["gsub_calls"],
        "cache_working_set_fewer_gsub_calls": new["cache_working_set"]["gsub_calls"] < old["cache_working_set"]["gsub_calls"],
        "fallback_no_more_gsub_calls": new["fallback_queue"]["gsub_calls"] <= old["fallback_queue"]["gsub_calls"],
        "text_reuse_no_more_gsub_calls": new["text_reuse"]["gsub_calls"] <= old["text_reuse"]["gsub_calls"],
        "casts_fewer_plate_lookups": new["casts_and_cvars"]["plate_lookups"] < old["casts_and_cvars"]["plate_lookups"],
        "casts_fewer_cvar_reads": new["casts_and_cvars"]["cvar_reads"] < old["casts_and_cvars"]["cvar_reads"],
        "casts_fewer_plate_lists": new["casts_and_cvars"]["plate_lists"] < old["casts_and_cvars"]["plate_lists"],
        "casts_no_more_tooltip_reads": new["casts_and_cvars"]["tooltip_reads"] <= old["casts_and_cvars"]["tooltip_reads"],
        "casts_no_more_gsub_calls": new["casts_and_cvars"]["gsub_calls"] <= old["casts_and_cvars"]["gsub_calls"],
    }
    report = {
        "schema_version": 1, "baseline_commit": BASELINE,
        "candidate_commit": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
        "lua": args.lua, "baseline": baseline, "candidate": candidate,
        "deterministic_checks": checks,
        "limitations": [
            "Both versions use the identical candidate mock harness and workload assertions.",
            "CPU ms and Lua heap deltas include workload/mock overhead, are observational and not CI thresholds.",
            "Heap deltas are not total allocations; retained delta is after garbage collection.",
            "Global string.gsub counts include compiler and harness calls, not just substitutions.",
            "No real client rendering, FPS, GPU or protected API behavior is measured.",
            "Fallback callback counts may increase because overflow administration shares the work budget.",
        ],
    }
    args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    if not all(checks.values()):
        raise SystemExit("Deterministic performance regression: " + ", ".join(k for k,v in checks.items() if not v))

if __name__ == "__main__":
    main()
