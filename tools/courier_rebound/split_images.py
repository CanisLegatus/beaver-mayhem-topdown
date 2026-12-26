"""Losslessly place authored embedded PNGs outside a GLB container.
Usage: python split_images.py <courier_rebound.glb>
Preserves every accessor's bytes, materials, mesh indices, skin and image data.
"""
import json
import struct
import sys
from pathlib import Path
from hashlib import sha256

p = Path(sys.argv[1])
raw = p.read_bytes()
magic, ver, length = struct.unpack_from('<4sII', raw)
assert magic == b'glTF' and ver == 2 and length == len(raw)
size, kind = struct.unpack_from('<II', raw, 12)
assert kind == 0x4E4F534A
doc = json.loads(raw[20:20+size])
bsize, kind = struct.unpack_from('<II', raw, 20+size)
assert kind == 0x004E4942
bin0 = raw[28+size:28+size+bsize]
views = doc['bufferViews']
assert set(doc) <= {'asset','scene','scenes','nodes','materials','meshes','textures','images','skins','accessors','bufferViews','samplers','buffers'}
assert len(doc['buffers']) == 1
folder = p.parent / 'courier_rebound_textures'
folder.mkdir(exist_ok=True)
image_views = set()
for img in doc['images']:
    i = img.pop('bufferView')
    assert img.pop('mimeType') == 'image/png'
    image_views.add(i)
    v = views[i]; start = v.get('byteOffset', 0)
    data = bin0[start:start+v['byteLength']]
    assert data.startswith(b'\x89PNG\r\n\x1a\n')
    filename = img['name'] + '.png'
    assert Path(filename).name == filename
    (folder / filename).write_bytes(data)
    img['uri'] = folder.name + '/' + filename
    print(filename, len(data), sha256(data).hexdigest())
# Keep all other buffer views byte-for-byte, in original order.
new_bin = bytearray()
new_views = []
remap = {}
for i, v in enumerate(views):
    if i in image_views:
        continue
    start = v.get('byteOffset', 0)
    payload = bin0[start:start+v['byteLength']]
    remap[i] = len(new_views)
    v = dict(v); v['byteOffset'] = len(new_bin)
    new_bin += payload
    new_bin += b'\x00' * (-len(new_bin) % 4)
    new_views.append(v)
for a in doc['accessors']:
    assert 'sparse' not in a
    if 'bufferView' in a:
        a['bufferView'] = remap[a['bufferView']]
doc['bufferViews'] = new_views
doc['buffers'][0]['byteLength'] = len(new_bin)
js = json.dumps(doc, separators=(',', ':'), ensure_ascii=False).encode()
js += b' ' * (-len(js) % 4)
out = struct.pack('<4sII', b'glTF', 2, 28+len(js)+len(new_bin)) + struct.pack('<II',len(js),0x4E4F534A) + js + struct.pack('<II',len(new_bin),0x004E4942) + new_bin
p.write_bytes(out)
print('Lossless GLB:', len(out), 'bytes')
