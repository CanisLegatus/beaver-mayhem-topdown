#!/usr/bin/env python3
"""Unit fixtures for the accepted Zhuchka export gate; no asset or Android requirement."""
import contextlib
import hashlib
import io
import json
import runpy
import struct
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

module = runpy.run_path(str(Path(__file__).with_name("check-guard-body-art.py")))
ROLES, verify, cache, md5 = (module[k] for k in ("ROLES", "verify", "scene_path", "md5"))


def glb(tag):
    data = json.dumps({"asset": {"version": "2.0", "generator": tag}}).encode()
    data += b" " * (-len(data) % 4)
    return b"glTF" + struct.pack("<III", 2, 20 + len(data), len(data)) + b"JSON" + data


class BodyArtGate(unittest.TestCase):
    def setUp(self):
        own = tempfile.TemporaryDirectory()
        self.addCleanup(own.cleanup)
        self.stage = Path(own.name)
        self.entries = {"project.binary": b"ECFG"}
        self.hashes = {}
        for role, source in ROLES.items():
            raw, imported = glb(role), b"RSRC" + role.encode()
            self.hashes[role] = hashlib.sha256(raw).hexdigest()
            target = cache(source)
            remap = f'[remap]\nimporter="scene"\ntype="PackedScene"\npath="res://{target}"\n'
            deps = f'[deps]\nsource_file="res://{source}"\ndest_files=["res://{target}"]\n'
            self.write(source, raw)
            self.write(source + ".import", (remap + deps).encode())
            self.write(target, imported)
            self.write(str(Path(target).with_suffix(".md5")),
                       f'source_md5="{md5(raw)}"\ndest_md5="{md5(imported)}"\n'.encode())
            self.entries[source + ".import"] = remap.encode() + b"\0"
            self.entries[target] = imported
        self.manifest = self.stage / "acceptance.json"
        self.signoff(self.hashes)
        # Synthetic face cannot equal the owner's authentic asset; the gate's check is still exercised.
        replacement = patch.dict(verify.__globals__, {"FACE": self.hashes["face"]})
        replacement.start()
        self.addCleanup(replacement.stop)

    def signoff(self, hashes):
        self.manifest.write_text(json.dumps({"schema": 1, "blender_master_sha256": module["MASTER"],
                                              "accepted_glb_sha256": hashes}))

    def write(self, name, data):
        file = self.stage / name
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(data)

    def archive(self, prefix="", changes=None):
        target = self.stage / ("demo.apk" if prefix else "demo.zip")
        entries = self.entries | (changes or {})
        with ZipFile(target, "w") as z:
            for name, blob in entries.items():
                if blob is not None:
                    z.writestr(prefix + name, blob)
        with contextlib.redirect_stdout(io.StringIO()):
            verify(self.stage, target, self.manifest)

    def test_exact_zip_and_apk_layout(self):
        self.archive()
        self.archive("assets/", {
            "assets/jobs/guard/yard-raincoat_raincoat-atlas.png.import": b"canonical atlas remap",
            ".godot/imported/yard-raincoat_raincoat-atlas.png-0123.ctex": b"canonical atlas",
        })

    def test_owner_lock_fails_closed(self):
        self.signoff(self.hashes | {"close": None})
        with self.assertRaisesRegex(ValueError, "owner-approved digest required"):
            self.archive()
        self.signoff(self.hashes | {"thief_far": None})
        with self.assertRaisesRegex(ValueError, "thief_far: owner-approved digest required"):
            self.archive()
        self.signoff(self.hashes | {"face": "a"*64})
        with self.assertRaisesRegex(ValueError, "changes the approved face"):
            self.archive()

    def test_replaced_raw_glb(self):
        self.write(ROLES["low"], glb("unapproved-replacement"))
        with self.assertRaisesRegex(ValueError, "low: staged GLB differs"):
            self.archive()

    def test_stale_origin_and_cache(self):
        target = cache(ROLES["close"])
        note = str(Path(target).with_suffix(".md5"))
        self.write(note, f'source_md5="{md5(glb("old"))}"\ndest_md5="{md5(self.entries[target])}"\n'.encode())
        with self.assertRaisesRegex(ValueError, "stale stage GLB import"):
            self.archive()
        self.write(note, f'source_md5="{md5(glb("close"))}"\ndest_md5="{md5(b"old cache")}"\n'.encode())
        with self.assertRaisesRegex(ValueError, "stale or damaged stage scene cache"):
            self.archive()

    def test_wrong_package_members(self):
        scene = cache(ROLES["close"])
        for changes in ({scene: b"RSRCwrong-old-body"}, {scene: None},
                        {ROLES["close"] + ".import": self.entries[ROLES["low"] + ".import"]}):
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                self.archive("assets/", changes)

    def test_previous_thief_even_if_valid_and_reimported(self):
        path = ROLES["thief_far"]
        target = cache(path)
        # A previous GLB is structurally valid, its remap points to the right file,
        # and both cache fingerprints and APK bytes agree with the new import.
        raw = glb("previous-far-candidate")
        old_scene = b"RSRCold-far-thief"
        old_remap = self.entries[path + ".import"].rstrip(b"\0") + b'uid="uid://reimport"\n'
        deps = f'[deps]\nsource_file="res://{path}"\ndest_files=["res://{target}"]\n'.encode()
        with self.assertRaisesRegex(ValueError, "thief_far: wrong import remap"):
            self.archive("assets/", {path + ".import": old_remap, target: old_scene})
        self.write(path, raw)
        self.write(path + ".import", old_remap + deps)
        self.write(target, old_scene)
        self.write(str(Path(target).with_suffix(".md5")),
                   f'source_md5="{md5(raw)}"\ndest_md5="{md5(old_scene)}"\n'.encode())
        with self.assertRaisesRegex(ValueError, "thief_far: staged GLB differs from accepted SHA-256"):
            self.archive("assets/", {path + ".import": old_remap, target: old_scene})

    def test_parallel_thieves_cannot_ship(self):
        for name in ("assets/jobs/guard/yard-raincoat-preview.glb",
                     "assets/jobs/guard/yard-raincoat-high.scn",
                     "assets/jobs/guard/yard-raincoat_mid.scn",
                     "assets/jobs/guard/yard-thief-mid.scn",
                     "assets/experiments/high_thief.tscn.remap",
                     ".godot/imported/yard-raincoat-test.glb-0123.scn",
                     ".godot/imported/yard-raincoat.glb-0000.scn"):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "unapproved parallel thief"):
                self.archive("assets/", {name: b"another thief"})

    def test_authoring_and_retired_art_cannot_ship(self):
        for name in ("assets/jobs/guard/art-source/zhuchka-g3-original-high.sculta",
                     "assets/jobs/guard/yard-raincoat_WaxAndCord.png.import",
                     ".godot/imported/yard-raincoat_WaxAndCord.png-0123.ctex",
                     "assets/jobs/guard/G3-APPROVED-BODY.blend",
                     "assets/jobs/guard/G3-exact-body-master.glb",
                     "assets/jobs/guard/old-revision.tar.gz",
                     "tools/release/guard-body-art-accepted.json"):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "retired guard asset"):
                self.archive("assets/", {name: b"should not ship"})


if __name__ == "__main__":
    unittest.main()
