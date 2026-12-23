#!/usr/bin/env python3
"""Check the lightweight Wortfilter roadmap, without external dependencies."""
import json
from pathlib import Path

doc = json.loads(Path("WoW-Filter-next-steps.json").read_text(encoding="utf-8"))
cps = {c["id"]: c for c in doc["checkpoints"]}
findings = {f["id"]: f for f in doc["findings"]}
assert len(cps) == len(doc["checkpoints"]), "duplicate checkpoint ID"
assert set(findings) == {f"PERF-{i:02d}" for i in range(1, 14)}, "missing/extra findings"
assert len(findings) == len(doc["findings"]), "duplicate finding ID"
packages = {p["id"]: p for p in doc["packages"]}
assert len(packages) == len(doc["packages"]), "duplicate package ID"
members = [i for p in packages.values() for i in p["checkpoints"]]
assert sorted(members) == sorted(cps), "package coverage/duplicates"
for key, cp in cps.items():
    assert cp["status"] in doc["workflow"]["status_values"], key
    assert key in packages[cp["package_id"]]["checkpoints"], key
    assert cp["acceptance"] and cp["paths"], key
    assert all(Path(path).is_file() for path in cp["paths"]), key
    assert set(cp["depends_on"]) <= cps.keys() and key not in cp["depends_on"], key
    for finding in cp["findings"]:
        assert key in findings[finding]["checkpoints"], key
for key, finding in findings.items():
    assert finding["checkpoints"], key
    for cp in finding["checkpoints"]:
        assert key in cps[cp]["findings"], key
seen, active = set(), set()
def visit(key):
    assert key not in active, f"cycle: {key}"
    if key in seen:
        return
    active.add(key)
    for dep in cps[key]["depends_on"]:
        visit(dep)
    active.remove(key)
    seen.add(key)
for key in cps:
    visit(key)
progress = doc["progress"]
assert progress["total"] == len(cps)
assert progress["implemented"] == sum(c["status"] in ("implemented", "verified") for c in cps.values())
assert progress["verified"] == sum(c["status"] == "verified" for c in cps.values())
manifest = Path("Wortfilter/Wortfilter_Camelot.toc").read_text(encoding="utf-8")
assert f'## Version: {doc["current_version"]}' in manifest, "roadmap version drift"
pending = doc["release_readiness"]["pending_ci"]
assert len(pending) == len(set(pending)), "Duplicate pending CI checkpoint"
assert set(pending) == {cp["id"] for cp in doc["checkpoints"] if cp["status"] == "implemented"}, "Pending CI list does not match implemented checkpoints"

print(f"Roadmap valid: {len(findings)} findings, {len(cps)} CPs, {len(packages)} packages; acyclic and bidirectional.")
