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

# Versioned replacement: preserve the original rocket shield and its source.
mark = Image.open(ROOT / "source" / "spacex-x-v2.png").convert("RGBA")
assert mark.getchannel("A").getextrema()[0] == 0, "SpaceX X requires alpha"
mark = mark.crop(mark.getchannel("A").getbbox())
mark.thumbnail((256, 256), Image.Resampling.LANCZOS)
canvas = Image.new("RGBA", (256, 256))
canvas.alpha_composite(mark, ((256 - mark.width) // 2, (256 - mark.height) // 2))
canvas.save(ROOT / "spacex-x-v2.png", optimize=True)
print("spacex-x-v2", canvas.size)

# Uniform faction shield and faction-specific troop transport pictograms.
shield = Image.open(ROOT / "source" / "spacex-shield-v3.png").convert("RGBA")
assert shield.getchannel("A").getextrema()[0] == 0, "SpaceX shield requires alpha"
shield.thumbnail((256, 256), Image.Resampling.LANCZOS)
shield.save(ROOT / "spacex-shield-v3.png", optimize=True)
atlas = Image.open(ROOT / "source" / "reinforcement-factions-v2.png").convert("RGBA")
assert atlas.getchannel("A").getextrema()[0] == 0, "Faction transport icons require alpha"
for index, faction in enumerate(["beaver", "spacex", "redneck"]):
    cell = atlas.crop((index * atlas.width // 3, 0, (index + 1) * atlas.width // 3, atlas.height))
    cell = cell.crop(cell.getchannel("A").getbbox())
    cell.thumbnail((128, 96), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (128, 96))
    canvas.alpha_composite(cell, ((128 - cell.width) // 2, (96 - cell.height) // 2))
    canvas.save(ROOT / f"reinforcement-{faction}-v2.png", optimize=True)
    print("reinforcement-" + faction + "-v2", canvas.size)
