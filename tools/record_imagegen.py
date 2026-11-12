"""Record one built-in generated asset without changing its pixels."""
from pathlib import Path
import argparse
import fcntl
import json
import shutil

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / 'assets/source/art-refresh'
parser = argparse.ArgumentParser()
parser.add_argument('name')
parser.add_argument('source')
parser.add_argument('prompt')
args = parser.parse_args()
shutil.copyfile(args.source, SRC / (args.name + '.png'))
path = SRC / 'manifest.json'
with path.open('r+') as handle:
    fcntl.flock(handle, fcntl.LOCK_EX)
    manifest = json.load(handle)
    manifest['records'] = [r for r in manifest['records'] if r['name'] != args.name]
    manifest['records'].append(dict(name=args.name, prompt=args.prompt,
        source=args.name + '.png', status='generated', tool='built-in image_gen.imagegen'))
    handle.seek(0)
    json.dump(manifest, handle, indent=2)
    handle.write('\n')
    handle.truncate()
