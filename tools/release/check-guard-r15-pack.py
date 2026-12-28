#!/usr/bin/env python3
"""Verify the new guard assets in a clean Godot export, independently of Android signing."""
import argparse
import hashlib
import importlib.util
import json
import re
import struct
from pathlib import Path
from zipfile import ZipFile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("archive", type=Path)
parser.add_argument("--root", type=Path, required=True)
args = parser.parse_args()
root = args.root
spec = importlib.util.spec_from_file_location("metropolis_checker", root / "tools/release/check-metropolis-contents.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)

# Independent source-meter bounds: a correct mesh import alone cannot
# establish that the camera isn't inside a one-metre breaker toggle.
board = (root / "assets/jobs/guard/keeper-outdoor-breakers-r15.glb").read_bytes()
assert board[:4] == b"glTF"
length, chunk = struct.unpack_from("<I4s", board, 12)
assert chunk == b"JSON"
glb = json.loads(board[20:20+length])
def extent(node):
    bounds = [glb["accessors"][p["attributes"]["POSITION"]]
              for p in glb["meshes"][node["mesh"]]["primitives"]]
    return [max(b["max"][i] for b in bounds)-min(b["min"][i] for b in bounds) for i in range(3)]
shell = next(n for n in glb["nodes"] if n.get("name") == "AuthoredOutdoorElectricalEnclosure")
assert all(lo <= val <= hi for val,lo,hi in zip(extent(shell), (.65,.65,.1), (.80,.90,.25))), "Switchboard dimensions exceed real metre envelope"
levers = [n for n in glb["nodes"] if n.get("name","").startswith("Lever_")]
assert len(levers) == 9
assert all(max(extent(n)) < .07 and min(extent(n)) > .01 for n in levers), "Breaker toggles are not handheld-scale"

with ZipFile(args.archive) as z:
    entries = z.namelist()

    def find(path):
        return [n for n in entries if n == path or n.endswith("/" + path)]

    def check_import(path, suffix):
        assert len(find(path + ".import")) == 1, f"Missing export remap {path}"
        meta = root / (path + ".import")
        assert meta.is_file(), f"Fresh Godot import missing {path}"
        targets = set(re.findall(r'"res://([.]godot/imported/[^"]+)"', meta.read_text(encoding="utf-8")))
        selected = [target for target in targets if target.endswith(suffix)]
        assert selected, f"No compiled {suffix} for {path}"
        for target in selected:
            packed = find(target)
            assert len(packed) == 1, f"Missing compiled asset {target}"
            with z.open(packed[0]) as actual, (root / target).open("rb") as baked:
                assert mod.digest(actual) == mod.digest(baked), f"Asset differs from exact stage {target}"

    for path in ("assets/jobs/guard/keeper-shell-r11.glb", "assets/jobs/guard/keeper-outdoor-breakers-r15.glb"):
        check_import(path, ".scn")
    for path in ("scripts/jobs/freecell_bank_r15.gd", "scripts/jobs/guard_breaker_bank.gd", "scripts/jobs/guard_power_grid.gd", "scripts/jobs/guard_room_isolation.gd"):
        assert len(find(path + ".remap")) == 1, f"Missing runtime {path}"
    foley = sorted((root / "assets/audio/jobs/guard/foley").glob("*.ogg"))
    assert len(foley) == 43
    for p in foley:
        check_import(p.relative_to(root).as_posix(), ".oggvorbisstr")

    # Denied resources must be absent even if retired generated GLB imports
    # never existed on this fresh runner. Do not depend on editor cache state.
    for path in mod.RETIRED_RESOURCES:
        for suffix in ("", ".import", ".remap", "c" if path.endswith(".gd") else ".import"):
            assert not find(path + suffix), f"Retired source leaked: {path}"
        hash_ = hashlib.md5(("res://" + path).encode()).hexdigest()
        prefix = Path(path).name + "-" + hash_ + "."
        assert not any("/.godot/imported/" in "/" + n and Path(n).name.startswith(prefix) for n in entries), f"Retired compiled asset leaked: {path}"
    assert not any("/tests/" in "/" + n or "/tools/" in "/" + n for n in entries), "QA-only files leaked"
    print(f"GUARD_R15_CLEAN_PACK_OK models=2 scripts=4 recordings={len(foley)} retired={len(mod.RETIRED_RESOURCES)}")
