"""Recolour the existing CC0 oak scan for the R11 wood material; no new external assets."""
from PIL import Image, ImageEnhance
from pathlib import Path
art=Path('assets/jobs/guard/supply')
im=ImageEnhance.Contrast(Image.open(art/'rear_cabinet_paint_color.png').convert('RGB')).enhance(1.09)
for name,factors in [('oak-r11-color',(.70,.56,.43)),('oak-r11-recess',(.53,.40,.30))]:
 out=Image.merge('RGB',tuple(c.point(lambda n,f=f:int(n*f)) for c,f in zip(im.split(),factors)))
 out.save(art/(name+'.png'),optimize=True)
