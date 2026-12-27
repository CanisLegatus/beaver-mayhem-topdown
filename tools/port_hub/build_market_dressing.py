"""Chilled display beds, grading equipment and the open lot room."""
from pathlib import Path
feature_src=Path(__file__).with_name('build_fitout.py').read_text()
exec(feature_src.split('# A separate structural')[0])
i=feature_src.index('def fish(');j=feature_src.index('for i in range(3):',feature_src.index("ice=mat(",i))
exec(feature_src[i:j])
silver=mat('satin brushed stainless counter',(.40,.47,.49),.43,.68)
chalk=mat('rough crushed ice matte',(.58,.68,.67),.36,.06)
smoked=mat('headed red drum fish',(.39,.25,.19),.38,.13)
def bed(x,z):
 w=1.10
 box('market display cold counter',x,z,.56,w,1.39,1.09,silver,.055)
 box('insulated inset ice bin',x,z,1.110,w-.12,1.29,.115,ice,.034)
 for dx in [-.52,.52]:box('rolled stainless display edge long',x+dx,z,1.18,.08,1.42,.09,silver,.019)
 for dz in [-.69,.69]:box('rolled stainless display edge short',x,z+dz,1.18,1.10,.08,.09,silver,.019)
 for i in range(10):
  a=x+rng.uniform(-.45,.45);b=z+rng.uniform(-.56,.53)
  p=box('wet chipped ice chunks',a,b,1.190,rng.uniform(.092,.16),rng.uniform(.09,.17),rng.uniform(.042,.065),chalk,.027);p.rotation_euler.z=rng.uniform(-1.32,1.17)
 for i in range(6):
  row=i//3;col=i%3
  fish(x-.33+col*.32,z-.35+row*.67,1.242,.63+(.08 if i%2 else .0),[fish_silver,fish_skin,smoked][i%3],1.26+rng.uniform(-.25,.25))
 for k in [-1,1]:
  box('tag retainer cold display',x+k*.30,z-.74,1.125,.19,.04,.17,timber,.023)
  box('fitted species tag paper tab',x+k*.30,z-.762,1.13,.14,.012,.12,label,.009)
 reduce=1 if x<0 else -1
 for z0 in [-.43,.43]:
  curve('cold compartment grip',[(x-.32,z+z0, .39),(x-.32,z+z0,.34),(x+.27,z+z0,.34),(x+.27,z+z0,.39)],.038,riveted)
for x,z in [(-1.88,-.11),(1.88,-.11)]:bed(x,z)
# A separate real scale/register/lots board rather than cap-like trays.
box('counter steel sorting tray',-.49,.22,1.095,.96,.58,.051,silver,.038)
fish(-.51,.25,1.153,.80,fish_skin,.13)
box('mechanical scale platform',.69,.29,1.260,.58,.49,.078,silver,.032)
box('mechanical scale body',.70,.29,1.105,.48,.41,.13,teal,.027)
a=box('lit weight readout strip',.70,.018,1.116,.31,.043,.096,amber,.013);a.rotation_euler.x=.21
box('worn brass cash drawer',.94,.55,1.10,.36,.19,.103,riveted,.024)
box('tally board wood shell',0,2.52,2.42,3.54,.115,.89,timber,.038)
box('green auction chalk face',0,2.44,2.42,3.43,.049,.79,glass,.021)
for i in range(6):
 x=(i-2.5)*.51
 box('auction lot label clipped',x,2.405,2.43,.31,.017,.24,label,.007)
 for j in range(3):
  box('ink marking strips',x,2.389,2.48-j*.049,.14+.02*(j%2),.006,.013,riveted,.002)
for x in [-2.30,2.30]:
 for z in [1.32,2.04]:
  box('hoop-bound wet catch crate',x,z,.32,.71,.65,.56,oak,.049)
  for j in [-1,1]:box('catch crate metal tension strap',x+j*.25,z,.61,.082,.64,.041,riveted,.011)
for z in [-2.67,2.66]:
 box('market limestone floor mosaic',0,z,.026,5.32,.37,.043,stone,.007)
for i in range(12):
 for j in range(11):
  box('market small aggregate paving cell',(i-5.5)*.42,(j-5)*.43,.027,.403,.412,.048,terrazzo if (i+j)%3 else river,.006)
save('market-dressing')
