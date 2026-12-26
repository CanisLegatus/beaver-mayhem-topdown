#!/usr/bin/env python3
"""Read the same project identity seen by the Godot menu and APK exporter."""

import argparse
import configparser
import json
from pathlib import Path
import re


def read_config(path: Path) -> configparser.ConfigParser:
    values = configparser.ConfigParser(interpolation=None)
    values.read_string("[preamble]\n" + path.read_text(encoding="utf-8"))
    return values


def read_identity(root: Path, commit: str) -> dict:
    project = read_config(root / "project.godot")
    presets = read_config(root / "export_presets.cfg")
    version = json.loads(project["application"]["config/version"])
    title = json.loads(project["beaver_release"]["title"])
    if not isinstance(version, str) or not re.fullmatch(r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)", version):
        raise ValueError("application/config/version must be a stable X.Y.Z release version")
    if not isinstance(title, str) or not title or title != title.strip() or len(title) > 48 or not title.isprintable():
        raise ValueError("beaver_release/title must be a visible single-line edition title (1–48 characters)")
    if not re.fullmatch(r"[0-9a-f]{40}", commit):
        raise ValueError("release identity must refer to the full source commit SHA")
    [preset] = [section for section in presets.sections()
                if re.fullmatch(r"preset\.\d+", section)
                and presets[section].get("name") == '"Android Metropolis V4"']
    opts = presets[preset + ".options"]
    if json.loads(opts.get("version/name", '""')) != "":
        raise ValueError("Metropolis version/name must inherit application/config/version")
    android_code = opts.getint("version/code")
    if not 0 < android_code <= 2100000000:
        raise ValueError("invalid Android version/code")
    changelog = (root / "CHANGELOG.md").read_text(encoding="utf-8")
    heading = re.search(r"^## " + re.escape(version) + r" · " + re.escape(title) + r"\s*$", changelog, re.M)
    if heading is None:
        raise ValueError("Changelog must describe the exact current release identity")
    notes = re.split(r"^## ", changelog[heading.end():], maxsplit=1, flags=re.M)[0].strip()
    if not notes:
        raise ValueError("Changelog release notes must not be empty")
    return {"notes": notes, "version": version, "tag": "v" + version, "edition": title,
            "release_title": f"Beaver Mayhem {version}: {title}",
            "android_code": android_code, "commit": commit}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", required=True, type=Path)
    parser.add_argument("--commit", required=True)
    args = parser.parse_args()
    try:
        identity = read_identity(args.root, args.commit)
    except (OSError, ValueError, KeyError, configparser.Error) as exc:
        parser.exit(1, f"Release identity: {exc}\n")
    print(json.dumps(identity, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
