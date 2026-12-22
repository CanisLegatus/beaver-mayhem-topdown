"""Pack only existing game art for batching; original proportions are retained by data."""
from pathlib import Path
from PIL import Image
ROOT = Path(__file__).resolve().parents[2]
ART = [
 "civilian_beaver", "district_frontier/beaver_resident", "civilian_cook",
 "civilian_redneck", "civilian_worker", "civilian_spacex",
 "district_hamlet/stepan", "district_hamlet/agafya",
 "district_outcast/resident", "district_outcast/resident_seer",
]
atlas = Image.new("RGBA", (1024, 768))
for i, key in enumerate(ART):
    with Image.open(ROOT / "assets" / (key + ".png")) as src:
        tile = src.convert("RGBA").resize((252,252), Image.Resampling.LANCZOS)
        atlas.paste(tile, ((i % 4) * 256 + 2, (i // 4) * 256 + 2))
atlas.save(ROOT / "assets/metro/crowd/civilian_atlas.png",optimize=True)
