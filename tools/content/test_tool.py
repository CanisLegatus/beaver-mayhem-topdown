"""Offline regression checks; run with python3 -B tools/content/test_tool.py."""
import hashlib
import io
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import tool


class TestTool(unittest.TestCase):
    def setUp(self):
        cache = tempfile.TemporaryDirectory()
        self.addCleanup(cache.cleanup)
        self.root = Path(cache.name)
        replacement = patch.object(tool, "CACHE", self.root)
        replacement.start()
        self.addCleanup(replacement.stop)

    def test_digest_rejection(self):
        data = io.BytesIO(b"substituted")
        data.url = "https://example.invalid"
        with patch.object(tool.urllib.request, "urlopen", return_value=data):
            with self.assertRaisesRegex(ValueError, "SHA256 mismatch"):
                tool.fetch(data.url, "0" * 64, self.root / "archive")

    def test_cold_offline_and_unknown(self):
        with patch.object(tool, "fetch", side_effect=AssertionError):
            with self.assertRaisesRegex(ValueError, "rerun online"):
                tool.install("clipen", offline=True)
            with patch("sys.argv", ["tool", "ensure", "flareup"]):
                self.assertEqual(tool.main(), 1)
            with patch("sys.argv", ["tool", "run", "../bypass"]), self.assertRaises(SystemExit):
                tool.main()

    def test_no_project_cache(self):
        with patch.object(tool, "CACHE", tool.PROJECT / "assets" / "bin"), \
                patch("sys.argv", ["tool", "ensure"]), self.assertRaises(SystemExit):
            tool.main()

    def test_isolated_native_install_and_corruption(self):
        archive = self.root / "sample.zip"
        with zipfile.ZipFile(archive, "w") as z:
            z.writestr("build/clipen" + tool.EXE, b"fake, never executed")
            z.writestr("../escaped", b"do not unpack")
        entry = dict(tool.LOCK["clipen"])
        entry.update(skill_sha256=hashlib.sha256(b"skill").hexdigest(),
                     archives={tool.TARGET: {"file": "test.zip", "sha256": tool.checksum(archive)}})

        def fetch(url, digest, output):
            output.write_bytes(b"skill" if url.endswith("/SKILL.md") else archive.read_bytes())
            self.assertEqual(digest, tool.checksum(output))

        with patch.dict(tool.LOCK, clipen=entry), patch.object(tool, "fetch", side_effect=fetch) as f:
            tool.install("clipen")
            tool.install("clipen", offline=True)
            self.assertEqual(f.call_count, 2)
            self.assertFalse(list(self.root.rglob("escaped")))
            skill, binary, _ = tool.paths("clipen")
            skill.write_bytes(b"changed")
            self.assertFalse(tool.ready("clipen"))
            tool.install("clipen")
            binary.write_bytes(b"changed")
            self.assertFalse(tool.ready("clipen"))
            with self.assertRaisesRegex(ValueError, "rerun online"):
                tool.install("clipen", offline=True)

    def test_all_pins(self):
        for name in (*tool.TOOLS, "skills"):
            info = tool.LOCK[name]
            self.assertRegex(info["revision"], r"^[0-9a-f]{40}$")
            self.assertRegex(info["skill_sha256"], r"^[0-9a-f]{64}$")
            if name == "skills":
                continue
            if "archives" in info:
                for asset in info["archives"].values():
                    self.assertRegex(asset["sha256"], r"^[0-9a-f]{64}$")
                    self.assertEqual(Path(asset["file"]).name, asset["file"])
            else:
                self.assertRegex(info["source_sha256"], r"^[0-9a-f]{64}$")


if __name__ == "__main__":
    unittest.main()
