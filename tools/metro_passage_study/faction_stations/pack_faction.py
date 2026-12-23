"""One reproducible Sculta/Hullyeah packing path for any faction; shared procedural surface recipes, shape TRS retained."""
import sys,os,math,io,importlib.util
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont
P=Path(__file__).parent;R=P.parent/'neutral_ruins';STYLE=sys.argv[1]
spec=importlib.util.spec_from_file_location('ruinpack',R/'finish.py');f=importlib.util.module_from_spec(spec);spec.loader.exec_module(f)
pal={
 'beaver':['725038','bb8e58','3f3930','648352','ffc16c','9e7644','392f24','8f6c3e','607e55','b79e75','a3b8a2','dbc8a7'],
 'redneck':['8c4d39','d1af82','424749','52746a','ffd593','ad9060','38322c','855634','69594c','a34b42','95b7b2','e9dcb7'],
 'spacex':['a5b3bb','d9e3df','454e54','657b86','a4e7e1','b89a6b','282f35','78756a','658976','57727a','678995','c9dfdd'],
 'outcast':['49464a','898282','382c31','84383e','f7aa6c','a08b61','282529','5b463c','6f6b51','693843','6c4854','a79a79'],
 'neutral':['787a68','a8ad97','454a42','658072','c6d9bb','a58c64','383b34','84795f','627057','a7977e','577e72','a4a287']}[STYLE]
names=['body','face','iron','accent','glow','brass','dark','wood','moss','cloth','glass','sign'];col={n:np.array([int(h[i:i+2],16) for i in [0,2,4]]) for n,h in zip(names,pal)}
def paint(n):
 N=384;rg=np.random.default_rng(sum(ord(v) for v in STYLE+n));x,z=np.meshgrid(np.arange(N)*2*np.pi/N,np.arange(N)*2*np.pi/N)
 c=col[n][None,None,:].astype(float); b=f.noise(rg,18,N);g=f.noise(rg,85,N);gr=rg.normal(0,1,(N,N));y=f.noise(rg,5,N);signal=.022*gr+.032*b+.024*g+.02*y
 if n=='wood' or n in ('body','face','brass') and STYLE=='beaver':
  phase=26*z+.99*np.sin(x)+.65*np.sin(2*x+2*z)+.58*np.cos(4*x-1*z)
  signal+=.058*np.cos(phase)+.028*np.cos(phase*3)+.038*np.maximum(np.cos(phase*.54+1.6*y)-.48,0)**3
  knot=np.sqrt((np.sin(x*.50-.55)*1.8)**2+(np.sin(z*.5-1.11)*4.7)**2);signal+=.03*np.cos(96*knot)*np.exp(-7*knot*knot)
 elif n=='body' and STYLE=='redneck':
  xx=np.arange(N)[None,:];zz=np.arange(N)[:,None]; row=zz//24;v=(zz%24<1.6)|((xx+row%2*35)%68<2.2);signal+=np.where(v,.24,-.03)
 elif n=='cloth' and STYLE=='redneck':signal-=.40*((np.sin(10*x)>.19)|(np.cos(8*z)>.26))+.08*(np.cos(29*x)>.68)
 elif n=='face' and STYLE=='spacex':
  xx=np.arange(N)[None,:];zz=np.arange(N)[:,None];v=(zz%128<1.1)|((xx+zz//128*38)%192<1.7);signal=np.where(v,-.23,signal*.23)
 elif n in ('glass','glow'):signal*=.18
 elif n in ('iron','brass') and STYLE=='spacex':signal=.018*np.cos(147*z)+.014*gr+.025*b
 elif STYLE=='outcast':signal+=.055*np.cos(3*x+6*z+b*.66)*np.maximum(0,(y+.35))+.025*np.cos(19*x-53*z+.48*y)
 rgb=np.clip(c*(1+signal[:,:,None]),0,255).astype('uint8');im=Image.fromarray(rgb)
 buff=io.BytesIO();im.save(buff,format='JPEG',quality=78,optimize=True);return buff.getvalue()
f.texcache={n:paint(n) for n in names}
# Critical silhouette and all room enclosure share the original topology on every tier.
f.hull.PROTECT+=('structural_deck','walking_plank','dressed_flag','ribbed_station_bent','hewn_log_wall','brick_and_plaster','curved_pressure_skin','ossuary_masonry','sloping_ceiling','shaft_lining','real_waterway','willow_river_bank','physical_door_','door_reveal','room_','facility_','cubicle_partition')
# Preserve the planar glass/stone inlays. Unconstrained decimation collapses thin coplanar prisms into dark wedges.
f.hull.PROTECT+=('pilgrims_walk_stone','cut_lozenge_marquetry','diamond_cant','boarding_flow_inlay','gathering_lane_marker')
rem={STYLE+'_'+n:n for n in names};rem.update(light='glow',concrete='body',floor='dark',tile='face',debris='wood',metal='brass',paint='accent',wet='glass')
for path in sorted(f.S.glob('*_batches.txt')):
 stem=path.stem.removesuffix('_batches');key=stem.removeprefix(STYLE+'_')
 if not os.getenv('PACK_KEY') or key==os.getenv('PACK_KEY'):f.model(key,path.read_text().splitlines(),False,rem)
