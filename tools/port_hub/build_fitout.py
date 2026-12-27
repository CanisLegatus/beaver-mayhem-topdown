"""Interior fit-out geometry designed against the accepted main terminal concept."""
import sys
from pathlib import Path
src=Path(__file__).with_name('build_models.py').read_text()
exec(src.split('# Structural geometry')[0])
import random, numpy as np
rng=random.Random(1674)
# Locally authored non-photographic UV materials embedded in glTF.
# Compact grayscale bump is paired with colored longitudinal grain.
def texture(n,base,kind):
 size=128;y,x=np.mgrid[0:size,0:size]
 rg=np.random.default_rng(len(n)*31)
 noise=rg.random((size,size))
 if kind=='wood':
  band=.56*np.sin(.22*y+.94*np.sin(.04*x)+.67*np.cos(y*.11+x*.033))+.27*np.sin(.62*y+.21*np.sin(.04*x))+.20*noise
 elif kind=='vein':
  band=.20*np.sin((x+y)*.12)+.54*np.exp(-7.*abs(np.sin(.066*x+.060*y+.55*np.sin(.07*y))))+.10*noise
 else:band=.19*np.sin(.17*x+.3*np.sin(.10*y))+.31*noise+.21*(noise>.92)
 r=np.empty((size,size,4),dtype='float32')
 r[:,:,:3]=np.clip(np.asarray(base).reshape(1,1,3)*(1+band[:,:,None]*.43),0.,1.);r[:,:,3]=1
 im=bpy.data.images.new(n,width=size,height=size,alpha=False);im.pixels.foreach_set(r.ravel());im.pack()
 return im
def mtex(n,base,kind,rough):
 m=mat(n,base,rough)
 t=m.node_tree.nodes.new('ShaderNodeTexImage');t.image=texture(n+' UV color',base,kind)
 m.node_tree.links.new(t.outputs['Color'],m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
 return m
stone=mtex('Pier ashlar honed limestone',(.42,.34,.239),'stone',.72)
river=mtex('Brackish green inlaid marble',(.13,.21,.17),'vein',.47)
timber=mtex('Dark close-grained walnut',(.20,.101,.052),'wood',.59)
terrazzo=mtex('Ivory aggregate terrazzo',(.47,.42,.33),'stone',.54)
basalt=mtex('Brine-cut basalt',(.063,.095,.092),'vein',.88)
basalt2=mtex('Dark basalt slaty edges',(.044,.067,.071),'stone',.86)
bone=mtex('Ancient limewashed stone',(.30,.28,.20),'stone',.81)
leather=mtex('Old cordovan upholstered seats',(.24,.083,.045),'wood',.86)
amber=mat('brass glass amber',(.99,.48,.12),.34,0,.25)
glass=mat('book-window bottle glass',(.047,.16,.18),.2,.23)
riveted=mat('weathered bronze marine hardware',(.17,.13,.084),.36,.71)
reed=mat('green plant foliage',(.17,.25,.082),.92)
black=mat('Deep slate grout',(.051,.06,.060),.92)
def arch(z,r=2.23,y=1.55,h=1.64,th=.105,ma=stone,n=18):
 path=[(r*math.cos(math.pi*i/n),z,y+h*math.sin(math.pi*i/n)) for i in range(n+1)]
 curve('carved arch moulding',path,th,ma)
 for x in [-r,r]:
  box('ashlar arch impost',x,z,y*.52,.24,.46,y,ma,.035)
  box('raised impost double plinth',x,z,.22,.35,.55,.31,river,.036)
def bench(x,z,sign=1):
 box('oak framed bench support',x,z,.19,.56,1.98,.33,timber,.043)
 box('corded leather crease seat',x,z,.41,.62,1.93,.19,leather,.073)
 box('tall quartered walnut back',x+.27*sign,z,.79,.09,1.98,.57,timber,.037)
 for j in [-1,0,1]:
  box('bronze upholstery welt',x+.22*sign,z+j*.56,.75,.04,.05,.40,riveted,.011)
 for j in [-1,1]:
  curve('tubular handrail bench ends',[(x-.24*sign,z+j*.90,.44),(x-.24*sign,z+j*.90,.64),(x+.25*sign,z+j*.90,.65)],.027,riveted)
def plant(x,z):
 cyl('salt ceramic planter',x,z,.16,.23,.32,river)
 cyl('ceramic planter lip',x,z,.29,.26,.12,river)
 for i in range(7):
  a=i*math.tau/7
  curve('curved broad parlor palm stem',[(x,z,.31),(x+.26*math.cos(a),z+.26*math.sin(a),.73),(x+.42*math.cos(a),z+.42*math.sin(a),.62)],.034,reed)
  for j in [-1,1]:
   curve('palm split foliage',[(x+.18*math.cos(a),z+.18*math.sin(a),.65),(x+.32*math.cos(a+j*.32),z+.32*math.sin(a+j*.32),.62),(x+.47*math.cos(a+j*.39),z+.47*math.sin(a+j*.39),.52)],.021,reed)
# A separate structural fitout meshes onto the tested wall/corridor envelope.
for z in [-9.6,-7.2,-4.5,-1.7,1.7,4.5,7.2,9.6]:
 arch(z)
 curve('coffer brass fine-line inner moulding',[(2.15*math.cos(math.pi*i/18),z+.19,1.56+1.53*math.sin(math.pi*i/18)) for i in range(19)],.022,riveted)
for x in [-2.27,2.27]:
 for z in [-9.0,-3.0,3.0,9.0]:
  box('coffered walnut dado panel',x,z,.46,.085,2.65,.91,timber,.022)
  box('veined marble lower panel',x*.964,z,.46,.042,2.51,.71,river,.018)
  for j in [-1,1]:box('vertical brass dado channels',x*.948,z+j*.75,.47,.026,.043,.66,riveted,.006)
  box('limestone blade capital',x,z,2.73,.14,1.30,.16,stone,.022)
  box('white coffer recess upper molding',x,z,3.08,.12,2.49,.16,stone,.019)
  # Authentic unlit mural backing plus a modeled port chart (lines and pins).
  if z in [-9,3]:
   q=x*.973
   box('wood framed harbor routes board',q,z,1.88,.085,1.32,.82,timber,.041)
   box('plan bank cork sheet',q*.976,z,1.89,.032,1.15,.66,label,.008)
   for i in range(4):curve('hand laid enamel fairway path',[(q*.963,z-.49,1.63+i*.13),(q*.963,z+.12,1.72+i*.086),(q*.963,z+.45,1.64+i*.138)],.012,[teal,iron,rust,brass][i])
  if z in [-3,3]:
   bench(x*.836,z,.36 if x>0 else -.36)
   plant(x*.84,z+1.12)
 for rung in [-1,1]:
  for z in [-6.,0.,6.]:
   box('nautical lamp aged bronze backplate',x*.975,z+rung*1.21,2.22,.15,.25,.36,riveted,.034)
   box('fluted warm glass wall sconce',x*.939,z+rung*1.21,2.22,.095,.16,.27,amber,.038)
for i in range(25):
 z=-10.08+i*.84
 for j in range(5):
  x=(j-2)*.84
  box('individually fitted terrazzo floor panel',x,z,.017,.823,.823,.031,terrazzo if (i+j)%3 else stone,.006)
 for x in [-2.23,2.23]:box('veined gangway tiled margin',x,z,.019,.39,.825,.034,river,.005)
for z in [-6.0,0.,6.0]:
 for i in range(8):
  a=math.tau*i/8
  curve('small brass compass mosaic',[(math.cos(a)*.12,z+math.sin(a)*.12,.038),(math.cos(a)*.31,z+math.sin(a)*.31,.038)],.008,brass)
save('lobby-fitout')
# Market physically populated counter: species silhouettes, crushed ice, receipts,
# metal rims, labelled parcel bundles and hanging auction number board.
def fish(x,z,y,length,ma,angle):
 rings=[(-.47,.012),(-.32,.093),(-.1,.127),(.17,.092),(.34,.051),(.48,.015)]
 verts=[]
 for u,r in rings:
  for i in range(10):
   a=math.tau*i/10
   xx=u*length;zz=math.sin(a)*r*length
   verts.append((x+xx*math.cos(angle)-zz*math.sin(angle),-(z+xx*math.sin(angle)+zz*math.cos(angle)),y+math.cos(a)*r*length*.67))
 faces=[]
 for k in range(len(rings)-1):
  for j in range(10):faces.append((k*10+j,(k+1)*10+j,(k+1)*10+(j+1)%10,k*10+(j+1)%10))
 faces.extend([tuple(reversed(range(10))),tuple(range((len(rings)-1)*10,len(rings)*10))])
 a=bpy.data.meshes.new('scaled fish');a.from_pydata(verts,[],faces);a.materials.append(ma)
 o=bpy.data.objects.new('landed whole fish',a);bpy.context.collection.objects.link(o)
 for poly in a.polygons:poly.use_smooth=True
 ix=x-.40*length*math.cos(angle);iz=z-.40*length*math.sin(angle)
 cyl('dark fish eye',ix,iz,y+.017,.013,.012,black,10)
fish_skin=mat('wet blue haddock scales',(.22,.38,.45),.33,.12)
fish_silver=mat('wet silver cod scales',(.38,.47,.45),.26,.14)
ice=mat('icy chilled tray',(.49,.67,.72),.26,.05)
for i in range(3):
 x=(i-1)*.52
 box('market display cold plate',x,.26,1.25,.44,.37,.056,ice,.028)
 for j in range(3):fish(x+(j-1)*.102,.22+j*.065,1.295,.29+j*.025,fish_skin if (j+i)%2 else fish_silver,.06+(j-1)*.2)
box('auction clock packet',.40,2.52,2.50,2.13,.14,.56,timber,.034)
for x in [-.20,.12,.43,.75]:
 box('wood tally card',x,2.43,2.48,.24,.036,.34,label,.012)
for x in [-2.,2.]:
 for h in [.35,.96]:
  box('seafood basket woven wall',x,.57,h,.69,.74,.38,timber,.045)
  for j in range(6):curve('basket wrap bands',[(x-.30,.24,h-.15+j*.05),(x,.215,h-.15+j*.05),(x+.30,.24,h-.15+j*.05)],.015,label)
for x in [-2.28,2.28]:
 box('brick splash lining',x,1.37,.94,.13,2.47,1.89,stone,.025)
 for i in range(6):box('washable tiled edge',x*.985,1.37,.17+i*.27,.045,2.41,.03,river,.006)
save('market-fitout')
# Below grade: lintelled wet ashlar vault, objects in niches instead of empty
# walls, altar anchors, fossil-frieze, ritual clay vessels and a flooded well.
for x in [-2.82,2.82]:
 box('basalt masonry inner skin',x,0,1.47,.11,5.75,2.91,basalt,.042)
 for i in range(7):box('brine crust mortar bed',x*.975,0,.29+i*.395,.047,5.70,.052,basalt2,.008)
 for z in [-2.1,0.,2.1]:
  box('pier for underwater vault',x*.962,z,1.54,.35,.36,3.03,basalt2,.057)
  box('carved pier capital',x*.951,z,2.59,.48,.55,.29,bone,.057)
  for h in [.05,.17]:box('watery stone pier bonnet',x*.966,z,2.78+h,.42,.50,.083,basalt2,.024)
for z in [-2.75,2.75]:
 for x,w in ([(-1.88,1.83),(1.88,1.83)] if z<0 else [(0.,5.66)]):
  box('subterranean ashlar north south stone',x,z,1.42,w,.08,2.85,basalt,.036)
  for i in range(7):box('leftover ancient mortar bed',x,z*.979,.25+i*.392,w-.061,.045,.045,basalt2,.009)
for z in [-2.48,-1.1,.94,2.48]:
 arch(z,2.72,1.42,1.43,.144,basalt2,20)
for x in [-1.4,1.4]:
 for z in [-2.24,2.24]:
  cyl('marine votive stone platform',x,z,.205,.44,.40,basalt2,16)
  cyl('carved amphora foot',x,z,.47,.19,.14,bone,16)
  cyl('sea pottery bowl',x,z,.64,.27,.25,bone,18)
  cyl('rolled amphora throat',x,z,.755,.14,.16,bronze,16)
  for s in [-1,1]:
   curve('pottery handle profile',[(x+s*.15,z,.526),(x+s*.32,z,.61),(x+s*.31,z,.73),(x+s*.11,z,.819)],.038,bone)
for i in range(7):
 x=(i-3)*.65
 box('rockcut pictographic panel',x,2.69,1.89,.55,.132,.91,basalt2,.033)
 for j in range(3):
  st=math.pi*(j+1)*.48+i*.13
  curve('shattered nautical glyph on stone',[(x-.18,2.59,1.68+j*.21),(x+.02,2.585,1.79+j*.17),(x+.17*math.sin(st),2.585,1.67+j*.21)],.024,bone)
for x in [-.82,.82]:
 for z in [-1.42,1.42]:
  box('tenoned wet offering bench',x,z,.254,.75,.42,.49,basalt2,.053)
  for i in range(4):
   cyl('sea glass offering cylinder',x+(i-1.5)*.136,z,.54,.041,.093+i*.01,amber,12)
for i in range(5):
 for j in range(5):
  box('worn fitted B1 flooring slab',(i-2)*1.12,(j-2)*1.09,.025,1.097,1.066,.049,[basalt,basalt2][(i+j)%2],.013)
save('vault-fitout')
