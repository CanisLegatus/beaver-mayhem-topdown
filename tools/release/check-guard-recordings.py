#!/usr/bin/env python3
"""Check the exact guard recording remaps and credits in Godot content.zip or flat-asset Android APK."""
import argparse
import configparser
import hashlib
import json
import math
import re
from collections import Counter, defaultdict
from pathlib import Path, PurePosixPath
from zipfile import BadZipFile, ZipFile

GUARD = "assets/audio/jobs/guard/"
CREDITS = "assets/audio/CREDITS.md"
THIEF = "assets/jobs/guard/yard-raincoat.glb"
LICENSES = {"CC0-1.0": "https://creativecommons.org/publicdomain/zero/1.0/",
            "CC-BY-4.0": "https://creativecommons.org/licenses/by/4.0/"}


BEDS = {"evening", "night", "dawn"}
SHORT = set("""card_slap_1 card_slap_2 card_slap_3 kettle_boiling kettle_boiling_2
kettle_pour kettle_pour_2 cup_sip cup_sip_2 cup_sip_3 dog_bark_1 dog_bark_2 dogs zhuchka_bark
dog_content_1 dog_content_2 dog_guard_1 dog_guard_2 zhuchka_sigh road_car_1 road_car_2
warning grab loss bang morning""".split())
RANGE = r"(?<![\d.])(\d+(?:\.\d+)?)\s*[–-]\s*(\d+(?:\.\d+)?)(?![\d.])"


def need(condition, message):
    if not condition:
        raise ValueError(message)


def remap(text):
    cfg = configparser.ConfigParser(interpolation=None, strict=True)
    # Godot trims exported .import files to [remap] and may append one NUL.
    cfg.read_string(text.decode("utf-8").rstrip("\0"))
    return cfg["remap"]


def cache_for(path, ext):
    # Godot 4.7 uses the MD5 of the virtual source path as its cache identifier.
    key = hashlib.md5(("res://" + path).encode(), usedforsecurity=False).hexdigest()
    return f".godot/imported/{PurePosixPath(path).name}-{key}.{ext}"


def has_numbers(items):
    return all(type(v) in (int, float) and math.isfinite(v) for v in items)


def segments(manifest):
    """Check editor inputs and map each clip/excerpt back to its credited source."""
    cuts, beds = manifest["edits"], manifest["ambiences"]
    names = [e[0] for e in cuts]
    need(len(names) == len(SHORT) and set(names) == SHORT and set(beds) == BEDS,
         "expected the 26 one-shots/loops and three guard ambience beds")
    references = defaultdict(lambda: defaultdict(set))

    def credit(name, sid, lo, hi, start, end):
        need(type(sid) is int and str(sid) in manifest["sources"], f"{name}: unknown recording {sid}")
        need(has_numbers((lo, hi, start, end)) and 0 < lo < hi < 12_000 and 0 <= start < end,
             f"{name}: invalid source range or sample filter")
        known = references[str(sid)][name]
        need((start, end) not in known, f"{name}: repeated source excerpt")
        known.add((start, end))

    for cut in cuts:
        need(len(cut) in (7, 8), "invalid short edit")
        name, sid, start, end, lo, hi, peak, *mode = cut
        credit(name, sid, lo, hi, start, end)
        need(has_numbers((peak,)) and 0 < peak <= 1 and
             (not mode or mode[0] in ("one", "loop", "road", "road_pad")), f"{name}: invalid gain or edit mode")
    for name, spec in beds.items():
        seconds, seam, layers = spec["length"], spec["seam"], spec["layers"]
        need(has_numbers((seconds, seam)) and 0 < seam < seconds and len(layers) > 1,
             f"{name}: missing layers or invalid loop")
        for layer in layers:
            need(len(layer) == 8, f"{name}: invalid layer")
            sid, start, end, pos, lo, hi, db, fade = layer
            credit(name, sid, lo, hi, start, end)
            span = end - start
            need(has_numbers((pos, db, fade)) and 0 <= pos < seconds and pos + span <= seconds + seam + 1e-8
                 and -120 <= db <= 0 and 0 <= fade <= span / 2, f"{name}: layer outside loop or invalid mix")
    return references


def verify(stage, archive):
    stage, archive = Path(stage), Path(archive)
    m = json.loads((stage / GUARD / "RECORDINGS.json").read_bytes())
    sources = m["sources"]
    cuts = segments(m)
    names = sorted(SHORT | BEDS)
    need(set(cuts) == set(sources), "edits/layers and credited sources disagree")
    need(sources.get("642326", {}).get("license") == "CC-BY-4.0", "CC BY source 642326 missing/relabelled")
    credits = (stage / CREDITS).read_bytes()
    ct = credits.decode("utf-8")
    for sid, source in sources.items():
        lic = source["license"]
        need(lic in LICENSES and re.fullmatch(r"[a-f0-9]{64}", source["sha256"]), f"license/digest for {sid}")
        terms = [source["author"], source["recording"], source["preview"], source["sha256"], LICENSES[lic]]
        rows = [line for line in ct.splitlines() if line.startswith("| ") and all(t in line for t in terms)]
        need(len(rows) == 1, f"credit row incomplete for {sid}")
        # The last column credits each exact range to its specific output file.
        pairs = re.findall(r"`([a-z0-9_]+)\.ogg`([^;`|]*)", rows[0])
        printed = {clip: {tuple(map(float, r)) for r in re.findall(RANGE, detail)} for clip, detail in pairs}
        need(len(pairs) == len(printed) and printed == cuts[sid], f"credited filenames/source ranges differ for {sid}")
    required = ("Dog Sleeping, Breathing", "iainmccurdy", sources["642326"]["recording"],
                LICENSES["CC-BY-4.0"], "Changed:", "zhuchka_sigh.ogg")
    need(any(all(t in line for t in required) for line in ct.splitlines()), "missing full CC BY attribution/changes")
    with ZipFile(archive) as z:
        counts = Counter(z.namelist())
        # Godot export ZIP is rooted at res://; in APK it sits below assets/.
        roots = [p for p in ("", "assets/") if counts[p + CREDITS]]
        need(len(roots) == 1, "missing or ambiguous Godot project root (audio credits)")
        root = roots[0]

        def one(path):
            name = root + path
            need(counts[name] == 1, f"expected one {name}; found {counts[name]}")
            return z.read(name)

        need(one(CREDITS) == credits, "packaged credits differ from staged credits")
        for denied in (GUARD + "yard.ogg", GUARD + "yard.ogg.import", cache_for(GUARD + "yard.ogg", "oggvorbisstr")):
            need(not counts[root + denied], "retired guard clip still exported: " + denied)
        for path, ext, type_name in ([(GUARD + n + ".ogg", "oggvorbisstr", "AudioStreamOggVorbis") for n in names]
                                     + [(THIEF, "scn", "PackedScene")]):
            cache = cache_for(path, ext)
            info = remap(one(path + ".import"))
            need(info.get("type") == json.dumps(type_name) and info.get("path") == json.dumps("res://" + cache),
                 f"{path}: wrong resource type or cache in exported remap")
            blob = one(cache)
            need(blob[:4] in (b"RSRC", b"RSCC"), f"{path}: not a Godot resource")
            if ext == "oggvorbisstr":
                # A path hash alone does not distinguish an old clip from its replacement.
                need(blob == (stage / cache).read_bytes(), f"{path}: archive differs from staged import")
                md5_note = (stage / PurePosixPath(cache).with_suffix(".md5")).read_text()
                source_digest = hashlib.md5((stage / path).read_bytes(), usedforsecurity=False).hexdigest()
                need(f'source_md5="{source_digest}"' in md5_note.splitlines(), f"{path}: stale stage import")
    print(f"GUARD_RECORDINGS_OK clips={len(names)} ambiences={len(BEDS)} sources={len(sources)} credits=present thief=present retired_yard=absent")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage", type=Path, help="already imported Godot project")
    parser.add_argument("archive", type=Path, help="Godot export ZIP or signed Android APK")
    argv = parser.parse_args()
    try:
        verify(argv.stage, argv.archive)
    except (OSError, ValueError, KeyError, TypeError, BadZipFile, configparser.Error) as error:
        parser.exit(1, f"GUARD_RECORDINGS_FAILED: {error}\n")
