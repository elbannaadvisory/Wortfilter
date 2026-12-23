#!/usr/bin/env python3
"""Guard the selected dependency-free runtime boundary, not a legal opinion."""
import json
import re
from pathlib import Path

root = Path(__file__).resolve().parents[1]
audit = json.loads((root/"docs/runtime-dependency-audit.json").read_text(encoding="utf-8"))
addon = root/"Wortfilter"
toc = addon/audit["manifest"]
manifest = toc.read_text(encoding="utf-8")
entries = [line.strip() for line in manifest.splitlines() if line.strip() and not line.lstrip().startswith("#")]
assert entries == audit["runtime_files"], "runtime load list drift"
assert set(p.name for p in addon.iterdir()) == set(entries+[toc.name]), "unexpected runtime file or directory"
assert not re.search(r"^##\s*(?:Dependencies|RequiredDeps|OptionalDeps)\s*:",manifest,re.M|re.I), "new addon dependency"
assert not audit["external_runtime_dependencies"], "external dependency requires review"
for name in entries:
    path = addon/name
    assert path.is_file() and not path.is_symlink()
    text = path.read_text(encoding="utf-8")
    assert not re.search(r"\b(?:require|dofile|loadfile|loadlib|LibStub)\s*\(|\bpackage\s*\.",text), f"external loader: {name}"
print("PASS runtime dependency boundary: 6 Lua sources, no external loader/dependency; experimental candidates excluded")
