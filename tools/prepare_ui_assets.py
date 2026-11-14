"""Slice imagegen UI atlases. Crop and resize only; retain generated alpha."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1] / "assets" / "ui"
JOBS = [
    ("emblems", 3, 2, 256, ["beaver", "spacex", "redneck", "portrait", "launcher", "reinforcement"]),
    ("items", 2, 2, 128, ["medkit", "tonic", "tools", "backpack"]),
]
for source, cols, rows, size, names in JOBS:
    atlas = Image.open(ROOT / "source" / f"{source}.png").convert("RGBA")
    assert atlas.getchannel("A").getextrema()[0] == 0, f"{source}: expected generated transparency"
    for index, name in enumerate(names):
        x, y = index % cols, index // cols
        cell = atlas.crop((x * atlas.width // cols, y * atlas.height // rows,
                           (x + 1) * atlas.width // cols, (y + 1) * atlas.height // rows))
        cell.thumbnail((size, size), Image.Resampling.LANCZOS)
        cell.save(ROOT / f"{name}.png", optimize=True)
        print(name, cell.size)
