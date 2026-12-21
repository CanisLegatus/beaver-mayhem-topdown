#!/usr/bin/env python3
"""Regression fixtures for the guard export gate; no game/Godot/network required."""
import contextlib
import hashlib
import io
import json
import runpy
import tempfile
import unittest
import warnings
from pathlib import Path
from zipfile import ZipFile

gate = runpy.run_path(str(Path(__file__).with_name("check-guard-recordings.py")))
GUARD, CREDITS, THIEF, cache, verify, SHORT, BEDS = (gate[k] for k in
    ("GUARD", "CREDITS", "THIEF", "cache_for", "verify", "SHORT", "BEDS"))


class ExportGate(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.stage = Path(tmp.name)
        self.files = {}
        names = sorted(SHORT | BEDS)
        src = dict(author="iainmccurdy", recording="https://freesound.org/people/iainmccurdy/sounds/642326/",
                   preview="https://cdn.freesound.org/previews/642/642326_3655844-hq.mp3",
                   sha256="d" * 64, license="CC-BY-4.0")
        licence = gate["LICENSES"]["CC-BY-4.0"]
        summaries = [f"`{n}.ogg` " + ("1–2 and 3–4" if n in BEDS else "1–2") for n in names]
        credits = ("| " + " | ".join([src["author"], src["recording"], src["preview"], src["sha256"],
                                      licence, "; ".join(summaries)]) + " |" +
                   "\nDog Sleeping, Breathing | iainmccurdy | " + src["recording"] + " | " +
                   licence + " | Changed: trimmed, zhuchka_sigh.ogg\n").encode()
        self.put(CREDITS, credits)
        self.files[CREDITS] = credits
        self.manifest = {"sources":{"642326":src},
                         "edits":[[name, 642326, 1, 2, 40, 1000, 0.8] for name in sorted(SHORT)],
                         "ambiences": {name: {"length": 96, "seam": 2, "layers":
                             [[642326, 1, 2, 3, 40, 3000, -18, 0.1],
                              [642326, 3, 4, 20, 40, 3000, -21, 0.1]]} for name in sorted(BEDS)}}
        self.put(GUARD+"RECORDINGS.json", json.dumps(self.manifest).encode())
        for path, ext, type_name in ([(GUARD+n+".ogg", "oggvorbisstr", "AudioStreamOggVorbis") for n in names]
                                     + [(THIEF, "scn", "PackedScene")]):
            target = cache(path, ext)
            self.files[path+".import"] = f'[remap]\ntype="{type_name}"\npath="res://{target}"\n\x00'.encode()
            self.files[target] = b"RSRC" + path.encode()
            self.put(target, self.files[target])
            self.put(path, path.encode())
            md5 = hashlib.md5(path.encode(), usedforsecurity=False).hexdigest()
            self.put(str(Path(target).with_suffix(".md5")), f'source_md5="{md5}"\n'.encode())

    def put(self, rel, data):
        p = self.stage / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(data)

    def check(self, files=None, prefix="", duplicate=None):
        path = self.stage / ("demo.apk" if prefix else "demo.zip")
        entries = self.files if files is None else files
        with ZipFile(path, "w") as z, warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            for name, blob in entries.items():
                z.writestr(prefix+name, blob)
            if duplicate:
                z.writestr(prefix+duplicate, entries[duplicate])
        with contextlib.redirect_stdout(io.StringIO()):
            verify(self.stage, path)

    def test_both_layouts(self):
        for prefix in ("", "assets/"):
            with self.subTest(prefix=prefix):
                self.check(prefix=prefix)

    def test_reject_packaging_regressions(self):
        source = GUARD+"warning.ogg"
        canonical = cache(source, "oggvorbisstr")
        decoy = cache("assets/audio/other/warning.ogg", "oggvorbisstr")
        scenarios = {
            "missing only the correct warning": {canonical: None, decoy:self.files[canonical]},
            "remap points into a different job": {source+".import":self.files[source+".import"].replace(canonical.encode(), decoy.encode()), decoy:self.files[canonical]},
            "right name, wrong recording": {canonical: b"RSRColder audio"},
            "missing attribution file": {CREDITS:None},
            "trimmed archive attribution": {CREDITS:b"no credit"},
            "old raw yard": {GUARD+"yard.ogg":b"OggS"},
            "old yard remap": {GUARD+"yard.ogg.import":b"old"},
            "old orphaned yard cache": {cache(GUARD+"yard.ogg", "oggvorbisstr"):b"RSRCold"},
            "wrong GLB same filename": {cache(THIEF,"scn"):None, cache("assets/station/yard-raincoat.glb","scn"):b"RSRCscene"},
        }
        for desc, changes in scenarios.items():
            with self.subTest(desc=desc):
                data = self.files | changes
                with self.assertRaises((ValueError, KeyError)):
                    self.check({k:v for k,v in data.items() if v is not None})
        with self.assertRaises(ValueError):
            self.check(duplicate=canonical)

    def test_stale_stage_and_credits(self):
        self.put(GUARD+"warning.ogg", b"changed after import")
        with self.assertRaisesRegex(ValueError, "stale stage"):
            self.check()
        bad = self.files[CREDITS].replace(b"Dog Sleeping, Breathing",b"unknown")
        self.put(CREDITS,bad)
        with self.assertRaisesRegex(ValueError,"CC BY attribution"):
            self.check(self.files | {CREDITS:bad})

    def test_composite_provenance(self):
        spec = self.manifest["ambiences"]["night"]
        missing = dict(self.manifest)
        missing["ambiences"] = dict(missing["ambiences"])
        del missing["ambiences"]["evening"]
        self.put(GUARD+"RECORDINGS.json", json.dumps(missing).encode())
        with self.assertRaisesRegex(ValueError, "three guard ambience"):
            self.check()
        spec["layers"][1][0] = 123456
        self.put(GUARD+"RECORDINGS.json", json.dumps(self.manifest).encode())
        with self.assertRaisesRegex(ValueError, "unknown recording"):
            self.check()
        spec["layers"][1][0] = 642326
        spec["layers"][1][3] = 98
        self.put(GUARD+"RECORDINGS.json", json.dumps(self.manifest).encode())
        with self.assertRaisesRegex(ValueError, "layer outside loop"):
            self.check()
        spec["layers"][1][3] = 20
        self.put(GUARD+"RECORDINGS.json", json.dumps(self.manifest).encode())
        bad = self.files[CREDITS].replace("`night.ogg` 1–2 and 3–4".encode(), "`night.ogg` 1–2".encode())
        self.put(CREDITS,bad)
        with self.assertRaisesRegex(ValueError, "credited filenames/source ranges"):
            self.check(self.files | {CREDITS:bad})


if __name__ == "__main__":
    unittest.main()
