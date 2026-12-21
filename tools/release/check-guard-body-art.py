#!/usr/bin/env python3
"""Check approved Zhuchka and far thief GLBs, exact Godot scene imports, and authoring exclusions."""
import argparse
import configparser
import hashlib
import json
import re
import struct
from collections import Counter
from pathlib import Path, PurePosixPath
from zipfile import BadZipFile, ZipFile

ROLES = {
    "close": "assets/jobs/guard/zhuchka-rigged.glb",
    "low": "assets/jobs/guard/zhuchka-rigged-low.glb",
    "face": "assets/jobs/guard/zhuchka-release-face.glb",
    "thief_far": "assets/jobs/guard/yard-raincoat.glb",
    "thief_ground_sack": "assets/jobs/guard/yard-ground-sack.glb",
}
MASTER = "2fd8d48552da9517c9b357ee0b867b83fccd67ce2d05abc75415d61e782a8b63"
FACE = "75879ae1a9831dc08ba00670bd5bf6e8beddd72ca03b507699948fca130f647b"
RETIRED_TEXTURE = "yard-raincoat_waxandcord.png"


def need(condition, message):
    if not condition:
        raise ValueError(message)


def md5(data):
    # Godot's own path/cache fingerprints; author approval is always SHA-256.
    return hashlib.md5(data, usedforsecurity=False).hexdigest()


def scene_path(source):
    return f".godot/imported/{PurePosixPath(source).name}-{md5(('res://' + source).encode())}.scn"


def fields(text, section):
    cfg = configparser.ConfigParser(interpolation=None, strict=True)
    cfg.read_string(text.decode("utf-8").rstrip("\0"))
    return dict(cfg[section])


def approved(manifest):
    data = json.loads(Path(manifest).read_bytes())
    need(data["schema"] == 1 and data["blender_master_sha256"] == MASTER, "wrong or missing Blender master identity")
    hashes = data["accepted_glb_sha256"]
    need(set(hashes) == set(ROLES), "expected exactly close, low, face, thief_far and thief_ground_sack roles")
    for role, digest in hashes.items():
        need(isinstance(digest, str) and re.fullmatch(r"[a-f0-9]{64}", digest),
             f"{role}: owner-approved digest required; do not generate approval from the staging directory")
    need(hashes["face"] == FACE, "manifest changes the approved face")
    need(len(set(hashes.values())) == len(ROLES), "all five accepted GLB sources must be distinct")
    return hashes


def authoring_only(name):
    parts = PurePosixPath(name.lower()).parts
    if not parts:
        return False
    file = parts[-1]
    return (file.startswith((RETIRED_TEXTURE, "g3-approved-body", "g3-exact-body-master", "zhuchka-g3-original",
                             "guard-body-art-accepted.json"))
            or re.search(r"\.(?:blend\d*|sculta)(?:[.-]|$)", file)
            or any(p in {"art-source", ".git", "history"} for p in parts)
            or file.endswith((".zip", ".7z", ".rar", ".blend", ".tar", ".tar.gz", ".tgz",
                              ".tar.xz", ".tar.bz2", ".tbz2", ".bundle")))


def alternate_thief_asset(name):
    """Reject project and imported scene variants but leave the real atlas/ctex alone."""
    rel = name.lower()
    file = PurePosixPath(rel).name
    if file.startswith(("yard-raincoat-", "yard_raincoat-")):
        return True
    thief = ROLES["thief_far"]
    if file.startswith(("yard-raincoat", "yard_raincoat")) and re.search(r"\.(?:glb|gltf|scn|tscn)(?:[.-]|$)", file):
        return rel not in {thief, thief + ".import", scene_path(thief)}
    return (rel.startswith("assets/") and re.search(r"\.(?:scn|tscn)(?:\.remap)?$", file)
            and "thief" in file and bool({"high", "mid"} & set(re.split(r"[^a-z0-9]+", file))))


def verify(stage, archive, manifest):
    hashes = approved(manifest)
    stage, archive = Path(stage), Path(archive)
    with ZipFile(archive) as zip_file:
        entries = Counter(zip_file.namelist())
        # Godot 4.7 content.zip is at res://; in Android APK it is under assets/.
        roots = [p for p in ("", "assets/") if entries[p + "project.binary"]]
        need(len(roots) == 1 and entries[roots[0] + "project.binary"] == 1, "missing or ambiguous Godot project root")
        root = roots[0]

        def member(path):
            name = root + path
            need(entries[name] == 1, f"expected one {name}; found {entries[name]}")
            return zip_file.read(name)

        rejected = [name for name in entries if name.startswith(root) and authoring_only(name[len(root):])]
        need(not rejected, f"authoring or retired guard asset leaked into export: {rejected}")
        variants = [name for name in entries if name.startswith(root) and alternate_thief_asset(name[len(root):])]
        need(not variants, f"unapproved parallel thief asset in export: {variants}")
        for role, path in ROLES.items():
            raw = (stage / path).read_bytes()
            need(len(raw) >= 12 and raw[:4] == b"glTF" and struct.unpack("<II", raw[4:12]) == (2, len(raw)),
                 f"{role}: staged source is not a complete GLB 2")
            need(hashlib.sha256(raw).hexdigest() == hashes[role], f"{role}: staged GLB differs from accepted SHA-256")

            remap_path = path + ".import"
            source_info = (stage / remap_path).read_bytes()
            stage_remap = fields(source_info, "remap")
            archive_remap = fields(member(remap_path), "remap")
            cache = scene_path(path)
            canonical = json.dumps("res://" + cache)
            need(stage_remap == archive_remap and stage_remap.get("path") == canonical
                 and stage_remap.get("type") == '"PackedScene"' and stage_remap.get("importer") == '"scene"',
                 f"{role}: wrong import remap or cache path")
            deps = fields(source_info, "deps")
            need(deps.get("source_file") == json.dumps("res://" + path)
                 and json.loads(deps.get("dest_files", "[]")) == ["res://" + cache],
                 f"{role}: stage remap is not backed by its exact GLB and scene cache")

            imported = (stage / cache).read_bytes()
            check = (stage / PurePosixPath(cache).with_suffix(".md5")).read_bytes()
            digests = fields(b"[import]\n" + check, "import")
            need(digests.get("source_md5") == json.dumps(md5(raw)), f"{role}: stale stage GLB import")
            need(digests.get("dest_md5") == json.dumps(md5(imported)), f"{role}: stale or damaged stage scene cache")
            need(imported[:4] in (b"RSRC", b"RSCC") and member(cache) == imported,
                 f"{role}: exported scene differs from the current stage import")
            need(not entries[root + path], f"{role}: bundle contains unnecessary raw GLB")
    print("GUARD_BODY_ART_OK scenes=5 exact_imports=5 approved_face=unchanged approved_far_thief=present retired_art=absent")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage", type=Path, help="already imported Godot project")
    parser.add_argument("archive", type=Path, help="Godot export ZIP or flat-assets Android APK (use apksigner separately)")
    parser.add_argument("manifest", type=Path, help="owner-filled repository GLB SHA-256 manifest")
    args = parser.parse_args()
    try:
        verify(args.stage, args.archive, args.manifest)
    except (OSError, ValueError, KeyError, TypeError, BadZipFile, configparser.Error) as error:
        parser.exit(1, f"GUARD_BODY_ART_FAILED: {error}\n")
