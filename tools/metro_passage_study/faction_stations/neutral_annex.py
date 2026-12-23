"""New optional neutral annex. This does not rebuild or recolor the approved volume, platforms or routes."""
from pathlib import Path
import importlib.util,sys
import facilities as f
P=Path(__file__).parent;R=P.parent/'neutral_ruins'
spec=importlib.util.spec_from_file_location('rust',R/'author_ruins.py');k=importlib.util.module_from_spec(spec);spec.loader.exec_module(k);k.STYLE='neutral'
mm={'wood':'debris','face':'tile','brass':'metal','body':'concrete','glow':'light','dark':'iron','accent':'paint','cloth':'sludge','moss':'sludge'};emit=k.emit
def remap(n,expr,m):emit(n,expr,mm.get(m,m))
k.emit=remap;exec((R/'landmarks.py').read_text(),k.__dict__)
k.begin('facilities');f.build(k)
def trolley(x,z):
 # One wheel folded sideways after the axle broke; upper and lower open baskets contain soggy bundles.
 for dx,dz in [(-.39,-.27),(.40,-.22),(.40,.23),(-.39,.18)]:
  k.rod('buckled_shopping_trolley_leg',[(x+dx,.61,z+dz),(x+dx-.034,.19,z+dz+.033),(x+dx-.016,.093,z+dz+.03)],'metal',.014)
  k.rod('perished_caster',[(x+dx-.01,.095,z+dz-.01),(x+dx+.046,.091,z+dz+.061)],'iron',.074)
 for h,ra in [(.22,.75),(.45,.87),(.58,.93),(.68,1.)]:
  k.rod('bent_wire_cage',[(x+ra*dx,h+q,z+ra*dz) for dx,dz,q in [(-.47,-.29,0),(.49,-.29,-.035),(.49,.29,-.093),(-.47,.29,0),(-.47,-.29,0)]],'metal',.010)
 for i in range(9):
  dx=-.40+.098*i;k.rod('wire_hamper',[(x+dx,.667,z-.29),(x+dx*.74,.22,z-.19),(x+dx*.74,.22,z+.19),(x+dx,.64,z+.29)],'iron',.008)
 k.bag(x-.16,.23,z,.51,98);k.bag(x+.19,.23,z+.02,.47,97)
trolley(7.21,3.35);k.bag(6.56,.002,3.34,.74,92);k.bag(6.08,.002,3.43,.45,91);k.junk(6.82,.006,3.21,19,44,(.91,.36))
k.collector(7.50,.004,-1.23,1);k.leak(7.43,0,-1.24,1,.75,382)
k.poster('worn_shift_warning',9.76,1.69,-1.243,.80,.62,1,'notice')
k.letterbox(9.74,.65,-1.12,1);k.stains(6.25,0,-6.45,451,1.38);k.junk(6.04,.008,-6.55,14,374,(.53,.39));k.bag(7.71,0,-7.15,.62,32)
for i in range(3):k.rod('burst_water_riser',[(9.54+i*.12,.02,3.79),(9.54+i*.12,1.55,3.75),(9.60+i*.12,2.38,3.65),(9.71+i*.12,2.64,3.72)],'metal',.026)
k.breach(8.99,1.82,-1.22,.55,.42,1,358)
for label,w,h in [('public',1.18,2.2),('cubicle',.85,1.87),('janitor',.86,2.07)]:
 k.begin('leaf'+label);f.leaf(k,label,w,h)
k.finish()
