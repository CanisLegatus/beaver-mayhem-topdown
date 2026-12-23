"""Station structure separate from the signed V6 neutral meshes, optional visitable annex and passenger path.
Physical meeting of the 3.8 m side landing and the lower 2.7 m paid-gallery vault at +20x.
"""
from pathlib import Path
import os,sys,importlib.util
p=Path(__file__).parent.parent/'neutral_ruins'/'author_ruins.py'
s=importlib.util.spec_from_file_location('transom_geometry',p);k=importlib.util.module_from_spec(s);s.loader.exec_module(k)
style=sys.argv[1];k.begin('galleryjoint'); y=-6.4;z=14.62
# No ray-blocker, black card or camera-specific masks: this is an actual closed slab with depth on BOTH faces.
m='debris' if style=='beaver' else 'concrete';trim='metal' if style not in ('beaver','outcast') else ('debris' if style=='beaver' else 'iron')
def section(a,b,back,front):
 return [(a,-back),(a+.055,-back+.025),(b-.055,-back+.025),(b,-back),(b,-front),(b-.042,-front-.018),(a+.042,-front-.018),(a,-front)]
k.emit('structural_deck_splayed_neck','loft('+k.fmt([(y+yy,section(18.54+off,21.54-off,z-rear,z+front)) for yy,off,rear,front in [(2.67,.028,.23,.09),(2.72,.007,.28,.18),(2.87,0,.29,.20),(2.96,0,.29,.13),(3.76,0,.29,.15),(3.90,.024,.20,.10)]])+')',m)
for x0,x1 in [(18.56,18.75),(21.31,21.51)]:
 k.along('structural_deck_reveal_key',x0,x1,[(y+2.65,z-.16),(y+2.67,z+.20),(y+2.89,z+.25),(y+3.09,z+.16),(y+3.85,z+.18)],trim,.057)
k.finish()
