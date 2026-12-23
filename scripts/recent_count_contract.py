"""Exact count contracts for the pinned pre-range references.

The casts fixture has two unsupported distance options and includes startup.
A separate Lua lifecycle regression proves the per-option startup counts and
zero additional reads in the ensuing 1000 cast/CVar cycles.
"""

PRE_RANGE_BASELINES = {"0.7.17", "0.7.18"}
CORE_COUNTS = {"gsub_calls", "plate_lookups", "tooltip_reads", "cvar_reads",
               "plate_lists", "font_reads", "timer_callbacks"}


def operation_checks(workload, baseline_version, before, after):
    if workload != "core/casts_and_cvars" or baseline_version not in PRE_RANGE_BASELINES:
        return {workload + "/counts_equal": before == after}
    # Do not silently subtract arbitrary overhead or allow a tolerance.
    # Only the two new startup probes of the unsupported range CVars are
    # expected in this particular historical fixture; all other counts
    # remain strictly equal. Both raw counts remain visible in the report.
    return {
        workload + "/counts_equal_except_startup_cvar": (
            before.keys() == after.keys() == CORE_COUNTS
            and all(before[k] == after[k] for k in CORE_COUNTS - {"cvar_reads"})),
        workload + "/startup_cvar_reads_exact": (
            before.get("cvar_reads") == 6 and after.get("cvar_reads") == 8),
    }


def self_test():
    key = "core/casts_and_cvars"
    before = dict.fromkeys(CORE_COUNTS, 0)
    before.update(cvar_reads=6, gsub_calls=3, tooltip_reads=1, plate_lists=1)
    after = {**before, "cvar_reads": 8}
    for baseline in sorted(PRE_RANGE_BASELINES):
        assert all(operation_checks(key, baseline, before, after).values())
        for count in (6, 7, 9, 10, 1008):
            assert not all(operation_checks(key, baseline, before, {**after, "cvar_reads": count}).values())
        for field in CORE_COUNTS - {"cvar_reads"}:
            assert not all(operation_checks(key, baseline, before, {**after, field: after[field] + 1}).values())
        assert not all(operation_checks(key, baseline, {**before, "cvar_reads": 7}, after).values())
        assert not all(operation_checks(key, baseline, before, {**after, "unexpected": 1}).values())
        assert not all(operation_checks(key, baseline, before, {k: v for k, v in after.items() if k != "font_reads"}).values())
    assert not all(operation_checks("core/text_reuse", "0.7.17", before, after).values())
    assert not all(operation_checks(key, "unknown", before, after).values())
    print("Exact count contract self-test passed (including negative cases)")


if __name__ == "__main__":
    self_test()
