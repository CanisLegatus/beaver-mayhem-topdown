#!/usr/bin/env python3
"""Check exact packaged production corpus, placements, and authored books."""
import argparse
import hashlib
import re
from pathlib import Path
from zipfile import ZipFile

p = argparse.ArgumentParser()
p.add_argument("archive", type=Path)
p.add_argument("manifest", type=Path, help="sha256sum output with the eight approved res-relative paths")
p.add_argument("--compiled-placement", help="independently verified compiled script SHA256; required when the production preset exports bytecode")
a = p.parse_args()
placement = "scripts/social_dialogue/placements.gd"
rows = dict()
for line in a.manifest.read_text().splitlines():
    digest, filename = line.split(maxsplit=1)
    if filename in rows or not (filename.startswith("assets/") or filename == placement) or ".." in Path(filename).parts:
        p.error(f"not an exact unique project resource: {filename}")
    rows[filename] = digest
if len(rows) != 8 or placement not in rows or sum(name.endswith(".json") for name in rows) != 1 or sum(name.endswith(".txt") for name in rows) != 6:
    p.error("expected exact approved corpus + placements + six books")
with ZipFile(a.archive) as z:
    names = z.namelist()
    roots = [r for r in ("", "assets/") if names.count(r + "project.binary") == 1]
    if len(roots) != 1:
        p.error("ambiguous or missing Godot content root")
    root = roots[0]
    for name, digest in rows.items():
        key = root + name
        if name == placement and key not in names:
            remap = key + ".remap"
            if names.count(remap) != 1 or not a.compiled_placement:
                p.error("placement source missing and no independently pinned compiled placement")
            target = re.search(rb'^path="res://([^"\n]+[.]gdc)"$', z.read(remap), re.M)
            if not target:
                p.error("invalid placement remap")
            relative = target.group(1).decode("utf-8")
            if relative.startswith("/") or ".." in Path(relative).parts:
                p.error("invalid placement bytecode path")
            key, digest = root + relative, a.compiled_placement
        if names.count(key) != 1 or hashlib.sha256(z.read(key)).hexdigest() != digest:
            p.error(f"missing, duplicate or wrong packaged bytes: {key}")
    rejected = [n for n in names if n.startswith(root) and (
        n[len(root):].startswith(("tools/", "tests/", "docs/")) or
        n.lower().endswith((".bundle", ".zip", ".tar.gz", ".blend")) or
        "dialogue-writer" in n.lower() or "corpus-compiler" in n.lower())]
    if rejected:
        p.error(f"non-production authoring or QA entries leaked: {rejected[:8]}")
print("DIALOGUE_EXPORT_OK exact corpus=1 placements=1 books=6 no authoring/QA files")
