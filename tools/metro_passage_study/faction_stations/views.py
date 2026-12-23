"""One fixed handheld-eye station route plus optional faction focus. No camera-specific model visibility cheats."""
import json,sys,math
from pathlib import Path
src=Path(__file__).parent;style=sys.argv[1]
v=json.loads((src.parent/'neutral_ruins/views.json').read_text())
common={
 'entry':([.52,1.58,-.26],[-3.34,1.49,-2.14],18),
 'descent':([.65,1.61,4.14],[-.17,-4.47,15.08],18),
 'platform':([.1,-4.80,22.94],[-8.26,-4.78,15.94],20),
 'otherplatform':([-.48,-4.80,47.73],[-6.12,-4.83,53.42],22),
 'trackwall':([.22,-4.80,25.79],[-1.95,-4.89,34.35],23),
 'gallery':([22.27,-4.89,10.12],[32.4,-4.97,9.89],18),
 'first_landmark':([25.80,-4.89,10.48],[25.92,-5.03,8.85],18),
 'second_landmark':([29.36,-4.86,9.62],[31.86,-4.98,11.50],22),
 'bridge':([6.46,-4.81,23.36],[10.78,-1.34,23.47],18),
 'wc':([5.48,1.55,-4.25],[8.93,1.05,-5.76],17),
 'cubicle':([8.18,1.54,-5.84],[10.45,.69,-6.17],19),
 'staff':([5.72,1.55,.76],[8.29,1.28,-1.09],19),
 'utility':([8.95,1.51,2.38],[10.44,1.06,3.54],18)}
common['platform_reverse']=([-8.37,-4.82,22.52],[-3.40,-4.98,19.02],21)
common['wideplatform']=([.1,-4.80,22.94],[-8.26,-4.78,15.94],20)
common['staffwide']=([5.58,1.56,1.29],[8.93,1.35,-.73],17)
common['staffwork']=([6.39,1.54,.70],[7.94,1.37,-.98],25)
common['wcoverview']=([5.41,1.53,-3.85],[8.2,1.04,-6.5],18)
# Three registered samples of the *same* live hinge from the same head-height view.
for door_key in ('wc_closed','wc_ajar','wc_open'):
 common[door_key]=([3.62,1.56,-3.47],[6.53,1.14,-4.72],21)
if style in ('beaver','redneck'):
 # U passage is 32.36 m long: first craft bay face starts 0.27 x total at x22.557 facing north.
 common['first_landmark']=([22.52,-4.88,10.65],[22.56,-5.00,8.48],27)
 common['island']=([-.92,-4.81,21.13],[-5.19,-5.22,19.42],25)
 common['second_landmark']=([30.59,-4.90,9.42],[30.64,-5.04,11.44],27)
 common['platform']=([-5.45,-4.82,18.55],[-8.23,-4.94,15.48],20)
common['entry']=([-2.47,1.55,1.58],[-3.45,1.60,-2.16],21)
if style=='spacex':
 common['trackwall']=([-.49,-4.80,25.90],[-3.10,-4.90,34.26],23);common['staff']=([5.71,1.54,.72],[8.15,1.35,-1.07],18)
if style=='outcast': common['platform']=([.1,-4.76,23.4],[-8.32,-4.27,15.6],18)
v['cameras']=common
hues={'beaver':('ffd49b','c1ae84','ffe4b6'),'redneck':('f4d0a6','b8c5a8','ffe0b0'),'spacex':('d7f0f3','a4bdce','a8e7e1'),'outcast':('edb886','a79aa2','ed965e'),'neutral':('c3c4a4','9baa96','bf9d75')}[style]
for i,l in enumerate(v['lights']):
 l[2]=hues[i%3];l[1]=l[1]*(1.36 if style!='outcast' else 1.18)
for pt,e,rad in [([6.7,2.65,-4.92],195,6),([9.15,2.66,-5.91],163,5),([10.12,2.49,-2.83],136,4),([6.81,2.66,.25],177,5.5),([9.33,2.57,2.86],134,4.6)]:
 v['lights'].append([pt,e,hues[0],rad])
for pt in [[-8.38,-3.01,15.82],[-6.40,-3.43,52.74],[1.0,-3.09,45.17]]:
 v['lights'].append([pt,184,hues[2],6])
out=Path(sys.argv[2]);out.write_text(json.dumps(v,indent=2))
