"""Small non-game fixtures; in the Godot pass one model feeds both 3D and 2D."""
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
import xml.etree.ElementTree as ET

DOOR = """p = assembly()
  | part_box("post", size=(0.1,0.1,2), at=(0,0,1))
  | part_box("panel", size=(1,0.1,2), at=(0.56,0,1))
rig = p
  | rig_from_parts(root="post", name="hinge")
  | joint("door", parent="post", child="panel", type="hinge", anchor=(0.05,0,0), axis=(0,0,1))
clip = rig
  | animate(name="swing", duration=1, fps=12, loop=true)
  | ik_track("panel", tip=(0.45,0,0), path=[(1,0,1), (0.72,0.7,1), (1,0,1)])
"""
BOOTH = """a = room(5,5,3)
spawn("start", at=(-1,0,0.2), team=1, angle=0)
goal("end", at=(1,0,0.2))
assert leaks == 0
assert reachable("start", "end")
"""
STUDIO = """orb = sphere(0.5)
rig = env("studio_3point")
cam = camera(fov=40) | frame(fill=0.70, az=22, el=20)
render(engine="fast", res=(128,128), strict=true)
"""


def check(value, problem):
    if not value:
        raise RuntimeError(problem)


def invoke(folder, cmd, stdin=""):
    r = subprocess.run(cmd, input=stdin, cwd=folder, capture_output=True, text=True, timeout=180)
    log = r.stdout + r.stderr
    check(r.returncode == 0 and "ERROR:" not in log, f"{cmd[0]}: {log[-1500:]}")
    return log


def glb(path):
    data = path.read_bytes()
    check(len(data) > 20 and struct.unpack_from("<4sII", data) == (b"glTF", 2, len(data)),
          f"Invalid GLB: {path.name}")
    size, kind = struct.unpack_from("<I4s", data, 12)
    model = json.loads(data[20:20+size])
    check(kind == b"JSON" and model.get("meshes") and model.get("nodes"), "Missing geometry")
    return model


def generate(name, tool, folder):
    def run(*flags, stdin=""):
        return invoke(folder, [tool, *flags], stdin)
    if name == "sculta":
        run("eval", "--strict", "--scene", "--out", "kiosk.glb",
            stdin="kiosk = box(1, 0.6, 1.4) | bevel(all, 0.05)\n")
        glb(folder / "kiosk.glb")
    elif name == "hullyeah":
        source = (["--in", "kiosk.glb", "-e", ""] if (folder / "kiosk.glb").exists() else
                  ["-e", 'part = scan_fixture("crate", subdiv=2, noise=0, holes=0, floaters=0, flip=0)'])
        source[-1] += " | weld() | lod(0.5) | decompose(max_hulls=4)"
        run("eval", *source, "--out", "opt.glb", "--tscn", "hull.tscn")
        model = glb(folder / "opt.glb")
        counts = {m["name"]: model["accessors"][m["primitives"][0]["indices"]]["count"]
                  for m in model["meshes"]}
        base = "kiosk" if "kiosk" in counts else "part"
        check(0 < counts.get(base + "_LOD1", 0) < counts.get(base, 0), "LOD1 not reduced")
        check("ConvexPolygonShape3D" in (folder / "hull.tscn").read_text(), "Missing hull")
    elif name == "bonedry":
        (folder / "hinge.bd").write_text(DOOR)
        run("eval", "--strict", "--out", "hinge.glb", "hinge.bd")
        model = glb(folder / "hinge.glb")
        check(any(a["name"] == "swing" and a["channels"] for a in model.get("animations", [])),
              "Missing animation")
    elif name == "jolteon":
        if (folder / "opt.glb").exists():
            args = ["render", "opt.glb", "--mode", "fast", "--res", "128x128", "--transparent"]
        else:
            (folder / "orb.jolt").write_text(STUDIO)
            args = ["eval", "orb.jolt"]
        log = run(*args, "--backend", "cpu", "--strict", "--out", "sprite.png")
        data = (folder / "sprite.png").read_bytes()
        check("strict=PASS" in log and data.startswith(b"\x89PNG\r\n\x1a\n") and
              struct.unpack_from(">II", data, 16) == (128, 128), "Render failed")
    elif name == "rootcause":
        run("eval", "-e", 'seed(23); target("godot4"); pine = tree(species="scots_pine", '
            'age=0.25, height=2.5)', "--out", "glb", "--out-dir", ".")
        check(glb(folder / "pine.glb").get("skins"), "No pine rig")
    elif name == "clipen":
        run("eval", "--strict", "--out", "svg", "--out-dir", ".",
            stdin='artboard(w=64, h=64, units="mm"); tile = rect(40,40,at=(12,12)) | fill("#21ba88")\n')
        check(ET.parse(folder / "output.svg").find(".//{*}path") is not None, "No vector path")
    elif name == "caulker":
        (folder / "booth.caulk").write_text(BOOTH)
        run("eval", "--strict", "--tscn", "room.tscn", "--glb", "room.glb", "booth.caulk")
        glb(folder / "room.glb")
        check("CollisionShape3D" in (folder / "room.tscn").read_text(), "Missing room collision")
    else:
        raise ValueError(f"No probe for {name}")
    print("PASS:", name, flush=True)


def smoke(name, tool):
    with tempfile.TemporaryDirectory() as d:
        generate(name, tool, Path(d))


def godot(tools):
    exe = os.environ.get("GODOT") or shutil.which("godot4") or shutil.which("godot")
    check(exe, "Set GODOT to a Godot 4 executable path")
    with tempfile.TemporaryDirectory() as d:
        folder = Path(d)
        check(invoke(folder, [exe, "--version"]).strip().startswith("4."), "Godot 4 required")
        for name, tool in tools.items():
            generate(name, tool, folder)
        (folder / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="BeaverContentProbe"\n'
            '[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
        shutil.copyfile(Path(__file__).with_name("probe.gd"), folder / "probe.gd")
        invoke(folder, [exe, "--headless", "--import"])
        out = invoke(folder, [exe, "--headless", "--script", "probe.gd"])
        check("BEAVER_IMPORT_OK" in out, "Godot did not confirm load")
        print("PASS: Godot 4 standalone import and instantiation")
