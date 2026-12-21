#!/usr/bin/env python3
"""Build a disposable authoring result from the authorized external Blender G3 master."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import pathlib
import shutil
import subprocess
import sys

SOURCE = pathlib.Path(__file__).resolve().parent
MASTER_SHA = "2fd8d48552da9517c9b357ee0b867b83fccd67ce2d05abc75415d61e782a8b63"
EXPECTED = {
    "zhuchka-rigged.glb": ("detail", 512, "2885d5c0aa1dd0bcf280f9d0a86860dac88a82535b06dcc233b3d9fabc7a9c25"),
    "zhuchka-rigged-low.glb": ("mobile", 320, "f11c9a4118240cab76e437231f9761b0a9217d891a7225fb1ca7519fefb52246"),
}
STAGES = (
    "extract_and_lod.py", "historical_unskinned.py", "retarget_landmarks.py",
    "bind_zhuchka.py", "coat_material_from_v4.py", "settle_hidden_seam.py",
)

def digest(path: pathlib.Path) -> str:
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()

def cli(value: str) -> pathlib.Path:
    executable = shutil.which(os.path.expanduser(value))
    if not executable:
        raise SystemExit(f"Executable not found: {value}")
    return pathlib.Path(executable).resolve()

def checked(tool: pathlib.Path, pin: str) -> str:
    data = subprocess.run([str(tool), "--version"], check=True, text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT).stdout
    version = data.splitlines()[0]
    if version != pin:
        raise SystemExit(f"Version mismatch: expected {pin!r}, got {version!r}")
    return version

def safe_output(work: pathlib.Path) -> None:
    if work.exists():
        raise SystemExit(f"Refusing to overwrite an existing workspace: {work}")
    if any((parent / "project.godot").is_file() or (parent / ".git").exists()
           for parent in (work, *work.parents)):
        raise SystemExit("Author into a new workspace outside project/Git; runtime must stay untouched.")

def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--master", required=True, type=pathlib.Path, help="Local, approved zhuchka-g3-stand-neck.blend")
    p.add_argument("--work", required=True, type=pathlib.Path, help="New directory for all generated products (outside any repo)")
    p.add_argument("--blender", default="blender", help="Blender 4.3.2 executable or executable name")
    p.add_argument("--bonedry", default="bonedry", help="BoneDry 0.2.0 executable or executable name")
    p.add_argument("--comparison-witness", action="store_true", help="Also generate the full historical reference GLB outside runtime")
    p.add_argument("--verify-bytes", action="store_true", help="Fail if rebuilt packaged GLB bytes differ from the accepted Linux reference")
    a = p.parse_args()
    master, work = a.master.expanduser().resolve(), a.work.expanduser().resolve()
    if not master.is_file() or digest(master) != MASTER_SHA:
        raise SystemExit(f"Missing/unapproved master. Expected SHA-256: {MASTER_SHA}")
    safe_output(work)
    blender, bone = cli(a.blender), cli(a.bonedry)
    versions = {"blender": checked(blender, "Blender 4.3.2"), "bonedry": checked(bone, "bonedry 0.2.0"),
                "python": sys.version.split()[0]}
    import numpy as np
    versions["numpy"] = np.__version__
    out, runtime = work / "out", work / "runtime"
    work.mkdir(parents=True, exist_ok=False)
    out.mkdir()
    runtime.mkdir()
    shutil.copytree(SOURCE / "src", work / "src")
    copy = work / "src" / "G3-APPROVED-BODY.blend"
    shutil.copyfile(master, copy)
    assert digest(copy) == MASTER_SHA
    copy.chmod(0o444)
    for name in STAGES:
        shutil.copyfile(SOURCE / name, work / name)

    def run(label: str, *argv: str | pathlib.Path) -> None:
        log = work / (label + ".log")
        print(label + " …", flush=True)
        with log.open("wb") as fd:
            subprocess.run([str(x) for x in argv], cwd=work, stdout=fd,
                           stderr=subprocess.STDOUT, check=True)

    def blender_stage(label: str, script: str, *args: str | pathlib.Path, project: pathlib.Path | None = None) -> None:
        run(label, blender, "-b", *([] if project is None else [project]),
            "-t", "2", "--python-exit-code", "12", "-P", work / script, "--", *args)

    blender_stage("01-extract-technical-lods", "extract_and_lod.py", work, project=copy)
    if a.comparison_witness:
        blender_stage("02-historic-reference", "historical_unskinned.py", work, project=copy)
        assert (out / "historic-original.glb").is_file()
    run("03-armature-landmarks", sys.executable, work / "retarget_landmarks.py")
    assert (work / "zhuchka.bd").is_file()

    sys.path.insert(0, str(work))
    from bind_zhuchka import glb_read, glb_write
    master_bare = out / "G3-exact-body-master.glb"
    for _, (tier, texture_size, _) in EXPECTED.items():
        bare, baked = (out / (tier + extension) for extension in (".glb", "-baked.glb"))
        bound = out / (tier + "-game.glb")
        blender_stage("04-bake-" + tier, "coat_material_from_v4.py",
                      bare, master_bare, baked, str(texture_size), "standing")
        assert baked.is_file()
        # The inherited binder accepts a shell-style command string and safely splits it.
        import shlex
        run("05-bind-" + tier, sys.executable, work / "bind_zhuchka.py", baked, bound,
            "--bonedry", shlex.quote(str(bone)))
        d, raw = glb_read(bound)
        assert len(d["skins"][0]["joints"]) == 38
        assert len(d["meshes"][0]["primitives"]) == 1
        for mat in d["materials"]:
            mat["name"] = "zhuchka_blender_g3_direct_coat"
        d["asset"]["generator"] = "Approved G3 Blender master + game coat UV bake + BoneDry 0.2.0 weights"
        glb_write(bound, d, raw)
    run("06-seal-hidden-neck", sys.executable, work / "settle_hidden_seam.py")
    results = {}
    for filename, (tier, _, expected) in EXPECTED.items():
        final = runtime / filename
        candidate = out / (tier + "-sealed.glb")
        shutil.copyfile(candidate, final)
        actual = digest(final)
        results[filename] = {"sha256": actual, "reference_sha256": expected,
                             "matches_reference_bytes": actual == expected,
                             "bytes": final.stat().st_size}
        print(f"{actual}  runtime/{filename} ({'matches' if actual == expected else 'differs from'} reference)")
    (work / "build-report.json").write_text(json.dumps(
        {"input_master_sha256": MASTER_SHA, "tool_versions": versions, "results": results}, indent=2) + "\n")
    if a.verify_bytes and not all(item["matches_reference_bytes"] for item in results.values()):
        raise SystemExit("Byte verification failed; generated files remain in the isolated work directory.")

if __name__ == "__main__":
    main()
