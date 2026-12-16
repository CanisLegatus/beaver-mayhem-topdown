"""Private, lazy development tools. Python >= 3.11, no pip or global installation."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tarfile
import tempfile
import urllib.request
import zipfile

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1]
LOCK = json.loads((HERE / "toolchain.lock.json").read_text())
TOOLS = ("sculta", "hullyeah", "bonedry", "jolteon", "rootcause", "clipen", "caulker")
HOST = {"Darwin": "macos"}.get(platform.system(), platform.system().lower())
ARCH = {"aarch64": "arm64", "amd64": "x86_64"}.get(platform.machine().lower(),
                                                     platform.machine().lower())
TARGET = f"{HOST}-{ARCH}"
EXE = ".exe" if HOST == "windows" else ""
CACHE = Path(os.environ.get("BEAVER_CONTENT_HOME", Path.home() / ".cache/beaver-content")).resolve()


def checksum(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def fetch(url, expected, out):
    with urllib.request.urlopen(url, timeout=90) as stream, out.open("xb") as f:
        if not stream.url.startswith("https://"):
            raise ValueError("insecure download")
        while block := stream.read(1024 * 512):
            f.write(block)
            if f.tell() > 64 * 1024 * 1024:
                raise ValueError("oversized download")
    if checksum(out) != expected:
        raise ValueError(f"SHA256 mismatch: {url}; review upstream; do not bypass the lock")


def native(archive, name, dest):
    # Extract exactly one matching regular file; never unpack archive paths.
    if zipfile.is_zipfile(archive):
        with zipfile.ZipFile(archive) as z:
            item, = [i for i in z.infolist() if Path(i.filename).name == name and not i.is_dir()]
            if item.file_size > 32 << 20:
                raise ValueError("oversized executable")
            dest.write_bytes(z.read(item))
    else:
        with tarfile.open(archive, "r:gz") as t:
            item, = [i for i in t if i.isfile() and Path(i.name).name == name]
            if item.size > 32 << 20:
                raise ValueError("oversized executable")
            dest.write_bytes(t.extractfile(item).read())
    dest.chmod(0o700)


def compile_cli(archive, tmp, name, revision, dest):
    if not shutil.which("cargo") or not shutil.which("rustc"):
        raise ValueError("install Rust + Cargo + system linker first (see README)")
    root = tmp / f"{name}-{revision}"
    with tarfile.open(archive, "r:gz") as t:
        for i in t:
            if i.isdir():
                continue
            path = (tmp / i.name).resolve()
            if not i.isfile() or not path.is_relative_to(root):
                raise ValueError(f"unexpected source entry: {i.name}")
            path.parent.mkdir(parents=True, exist_ok=True)
            with path.open("xb") as f:
                shutil.copyfileobj(t.extractfile(i), f)
    env = dict(os.environ, CARGO_HOME=str(CACHE / "cargo"), CARGO_TARGET_DIR=str(tmp / "target"),
               CARGO_BUILD_JOBS="2", CARGO_PROFILE_RELEASE_LTO="off",
               CARGO_PROFILE_RELEASE_CODEGEN_UNITS="16", CARGO_PROFILE_RELEASE_OPT_LEVEL="2")
    subprocess.run(["cargo", "build", "--release", "--locked", "-p", name + "-cli",
                    "--bin", name], cwd=root, env=env, check=True, timeout=1200)
    shutil.copy2(tmp / "target/release" / dest.name, dest)


def paths(name):
    t = LOCK[name]
    key = hashlib.sha256(json.dumps(t, sort_keys=True).encode()).hexdigest()[:20]
    folder = CACHE / TARGET / (name + "-" + key)
    return folder / "SKILL.md", folder / (name + EXE), folder / "binary.sha256"


def ready(name):
    skill, binary, receipt = paths(name)
    if not skill.is_file() or checksum(skill) != LOCK[name]["skill_sha256"]:
        return False
    return name == "skills" or (binary.is_file() and os.access(binary, os.X_OK)
                                and receipt.is_file() and checksum(binary) == receipt.read_text())


def install(name, offline=False):
    if ready(name):
        return
    if offline:
        raise ValueError("not verified in local cache; rerun online")
    t = LOCK[name]
    rev = t["revision"]
    skill, binary, receipt = paths(name)
    skill.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    with tempfile.TemporaryDirectory(dir=skill.parent) as temp:
        tmp = Path(temp)
        fetch(f"https://raw.githubusercontent.com/wrong-nebula/{name}/{rev}/{t['skill']}",
              t["skill_sha256"], tmp / skill.name)
        if name != "skills":
            archive = tmp / "archive"
            if "source_sha256" in t:
                fetch(f"https://codeload.github.com/wrong-nebula/{name}/tar.gz/{rev}",
                      t["source_sha256"], archive)
                compile_cli(archive, tmp, name, rev, tmp / binary.name)
            else:
                asset = t["archives"].get(TARGET)
                if not asset:
                    raise ValueError(f"no pinned release for {TARGET}")
                fetch(f"https://github.com/wrong-nebula/{name}/releases/download/"
                      f"v{t['version']}/{asset['file']}", asset["sha256"], archive)
                native(archive, binary.name, tmp / binary.name)
            (tmp / receipt.name).write_text(checksum(tmp / binary.name))
            (tmp / binary.name).replace(binary)
            (tmp / receipt.name).replace(receipt)
        (tmp / skill.name).replace(skill)
    if not ready(name):
        raise ValueError("verification failed after installation")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", action="store_true", help="use only previously verified tools")
    parser.add_argument("command", choices=["doctor", "ensure", "run", "smoke", "godot"])
    parser.add_argument("args", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    if CACHE.is_relative_to(PROJECT):
        parser.error("BEAVER_CONTENT_HOME must be outside the project")
    if args.command == "run":
        if not args.args or args.args[0] not in TOOLS:
            parser.error("run needs one available tool followed by its CLI arguments")
        name, *rest = args.args
        install(name, args.offline)
        return subprocess.run([paths(name)[1], *rest]).returncode
    if args.command == "godot" and args.args:
        parser.error("godot checks the complete sample, no additional arguments")
    names = args.args or [*TOOLS, "skills", "flareup"]
    failed = False
    for name in dict.fromkeys(names):
        if name not in (*TOOLS, "skills", "flareup"):
            parser.error(f"unknown tool {name}; use: {', '.join(TOOLS)}, skills, flareup")
        if name == "flareup":
            print("UNAVAILABLE:", LOCK[name]["unavailable"])
            failed |= name in args.args
            continue
        try:
            if args.command != "doctor":
                install(name, args.offline)
            skill, binary, _ = paths(name)
            if not ready(name):
                print("MISSING or changed:", name)
                failed = True
                continue
            print("READY:", name, LOCK[name].get("version", ""), skill,
                  binary if name != "skills" else "", flush=True)
            if args.command == "smoke" and name != "skills":
                from probe import smoke
                smoke(name, binary)
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError,
                tarfile.TarError, zipfile.BadZipFile) as exc:
            print("FAIL:", name, exc, file=sys.stderr)
            failed = True
    if not failed and args.command == "godot":
        from probe import godot
        godot({n: paths(n)[1] for n in TOOLS})
    return int(failed)


if __name__ == "__main__":
    sys.dont_write_bytecode = True
    try:
        sys.exit(main())
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError,
            tarfile.TarError, zipfile.BadZipFile) as error:
        sys.exit(f"FAIL: {error}")
