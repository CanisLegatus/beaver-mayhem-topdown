#!/usr/bin/env python3
"""Copy original ImageGen outputs and build alpha-cropped mobile vehicle textures."""
import hashlib
import json
import shutil
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'assets/source/v080'

def prepare():
    manifest = json.loads((SOURCE / 'imagegen.json').read_text())
    for item in manifest:
        source = Path(item['generated_path'])
        original = SOURCE / (item['key'] + '.png')
        if not original.exists():
            shutil.copy2(source, original)
        image = Image.open(original).convert('RGBA')
        if image.getextrema()[3][0] == 255:
            raise ValueError(f"{original}: ImageGen output lacks transparency")
        image = image.crop(image.getchannel('A').getbbox())
        image.thumbnail((160, 384), Image.Resampling.LANCZOS)
        # Narrow transparent padding preserves alpha at rotated edges.
        canvas = Image.new('RGBA', (image.width+4, image.height+4))
        canvas.paste(image, (2, 2))
        output = ROOT / 'assets' / ('vehicle_' + item['key'] + '.png')
        canvas.save(output, optimize=True)
        item['output'] = str(output.relative_to(ROOT))
        item['size'] = list(canvas.size)
        item['sha256'] = hashlib.sha256(output.read_bytes()).hexdigest()
    (SOURCE / 'imagegen.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2)+'\n')

if __name__ == '__main__':
    prepare()
