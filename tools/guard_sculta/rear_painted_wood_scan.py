"""Reproduce the two in-game scanned finishes from official CC0 maps.
Poly Haven: Oak Veneer 01, Jenelle van Heerden, 1.83 m × 1.83 m.
https://polyhaven.com/a/oak_veneer_01
https://polyhaven.com/license
Verified 1k JPG MD5 values from https://api.polyhaven.com/files/oak_veneer_01.
"""
from pathlib import Path
from hashlib import md5
import numpy as np
from PIL import Image
src=Path('tools/guard_sculta/rear_yard_source/cc0')
dest=Path('assets/jobs/guard/supply')
hashes={'diff':'39a99df4e328d62d74f3122722a64a95','nor_gl':'d05406f5fdaf51f0d7b115b35d9af1b7','rough':'a19b44176a078b9ae93314133848c9aa'}
for key,expected in hashes.items():
 p=src/('oak_'+key+'.jpg')
 assert md5(p.read_bytes()).hexdigest()==expected,(p,'source hash mismatch')
color=np.asarray(Image.open(src/'oak_diff.jpg').convert('RGB')).astype(np.float32)
normal=Image.open(src/'oak_nor_gl.jpg').convert('RGB')
rough=Image.open(src/'oak_rough.jpg').convert('L')
# Keep actual fine oak grain and normal/rough maps;
# small color grading alone harmonizes the two surfaces to the guard palette.
for name,tint in [('rear_door_paint',(.87,.86,.92)),('rear_cabinet_paint',(1.07,1.10,1.16))]:
 Image.fromarray(np.uint8(np.clip(color*np.array(tint,dtype=np.float32),0,255)),'RGB').save(dest/(name+'_color.png'),optimize=True)
normal.save(dest/'rear_door_paint_normal.png',optimize=True)
Image.fromarray(np.uint8(np.clip(np.asarray(rough).astype(np.float32)*.36+72,0,255)),'L').save(dest/'rear_door_paint_rough.png',optimize=True)
# Both finishes share physically identical scan relief; avoid duplicate textures.
for suffix in ['normal','rough']:
 (dest/('rear_cabinet_paint_'+suffix+'.png')).unlink(missing_ok=True)
