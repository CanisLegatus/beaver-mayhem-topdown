"""Original 3D construction cabin, tools and shovel for Digger 2000.
Blender background authoring; only existing project brick/concrete maps.
Coordinates supplied y-up, exported native metre-scale glTF.
"""
from pathlib import Path
existing=Path("tools/guard_sculta/rear_yard_extensions.py").read_text()
prefix=existing[:existing.index("# Keep new site outside")]
prefix=prefix.replace("SOURCE/(maps+'_'+suffix+'.png')","A/('rear_yard_extensions_'+maps+'_'+suffix+'.png')")
exec(compile(prefix,"mining-material-and-construction.py","exec"))
OUT=Path('assets/jobs/mining').resolve()
materials.update({
 'ply':mat('Honey plywood and construction liner',(.55,.41,.26),.8),
 'yellow':mat('Safety ochre hard hat polymer',(.96,.72,.09),.39),
 'yellowpaint':mat('Worn construction ochre enamel',(.64,.42,.09),.69,.13),
 'bluepaint':mat('Worn petroleum blue equipment enamel',(.19,.35,.40),.61,.12),
 'ivory':mat('Aged CRT ABS ivory',(.72,.67,.53),.72),
 'keys':mat('Ivory keycaps',(.73,.71,.64),.8),
 'grays':mat('CRT recess dark gray',(.27,.29,.26),.78),
 'screen':mat('Dark phosphor screen',(.06,.13,.09),.32,.03),
 'glassgreen':mat('Dark green smoked glass',(.085,.15,.11),.33),
 'red':mat('Toolbox vermillion paint',(.58,.14,.12),.51,.10),
 'rubber':mat('Grained black rubber',(.09,.10,.10),.94),
 'shovel_steel':mat('Scraped tempered steel',(.35,.38,.38),.46,.65),
 'shovel_edge':mat('Polished edge from use',(.58,.60,.59),.31,.72),
 'handlewood':mat('Oiled ash shaft',(.48,.33,.16),.69),
 'paper':mat('Site paperwork paper',(.72,.67,.52),.92),
 'strap':mat('Dark worn webbing',(.20,.20,.16),.92),
 'plaster':mat('Dusty painted board',(.65,.59,.43),.91),
})
# Reuse the same genuine CC0 Poly Haven oak scan already approved for the
# guard cabin: albedo, OpenGL normal and roughness. The construction hut
# uses raw, matte boards rather than rust-covered doors.
materials['earth']=mat('Textured distant quarry loam',(.34,.32,.24),.98,maps='rear_concrete')
oak=Path("tools/guard_sculta/rear_yard_source/cc0").resolve()
def oak_finish(m,strength=.38):
 n=m.node_tree.nodes;links=m.node_tree.links;bs=n.get('Principled BSDF')
 for file,channel in [('oak_diff.jpg','Base Color'),('oak_rough.jpg','Roughness'),('oak_nor_gl.jpg','Normal')]:
  tex=n.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(oak/file),check_existing=True)
  if channel!='Base Color':tex.image.colorspace_settings.name='Non-Color'
  if channel=='Normal':
   normal=n.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=strength;links.new(tex.outputs['Color'],normal.inputs['Color']);links.new(normal.outputs['Normal'],bs.inputs['Normal'])
  else:links.new(tex.outputs['Color'],bs.inputs[channel])
for k in ['ply','wood','handlewood']:oak_finish(materials[k],.38 if k!='handlewood' else .17)
# Textural roughness and normal variation for painted metal/ABS; retain each
# material's true color and avoid featureless uniform specular plastic.
for k in ['bluepaint','yellowpaint','red','ivory','yellow','roofedge']:
 m=materials[k];n=m.node_tree.nodes;links=m.node_tree.links;bs=n.get('Principled BSDF')
 tex=n.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(A/'rear_yard_extensions_rear_concrete_normal.png'),check_existing=True);tex.image.colorspace_settings.name='Non-Color'
 normal=n.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=.16 if k in ['ivory','yellow'] else .27
 links.new(tex.outputs['Color'],normal.inputs['Color']);links.new(normal.outputs['Normal'],bs.inputs['Normal'])
def save(name):
 # Keep mesh UVs and authored material names; runtime binds the *same*
 # common texture maps once instead of embedding duplicate full images in
 # each GLB and each material. Blender source still previews with maps
 # before export, but optimized packed GLBs carry material factors only.
 for m in materials.values():
  bs=m.node_tree.nodes.get('Principled BSDF')
  for channel in ['Base Color','Normal','Roughness']:
   for link in list(bs.inputs[channel].links):m.node_tree.links.remove(link)
 for ob in list(bpy.data.objects):bpy.data.objects.remove(ob,do_unlink=True)
 for (site,k),(v,f) in batches.items():
  if not f:continue
  mesh=bpy.data.meshes.new(site+' '+k);mesh.from_pydata([(x,-z,y) for x,y,z in v],[],f);mesh.update()
  ob=bpy.data.objects.new(site+' · '+k,mesh);bpy.context.collection.objects.link(ob);mesh.materials.append(materials[k])
  if site.startswith('Pressed concave') or k=='yellow' or (site.startswith('Ash shovel') and k in ['handlewood','bluepaint','rubber']) or (site.startswith('Peripheral') and k in ['earth','leaves','leaf2','leaf3']):
   for poly in mesh.polygons:poly.use_smooth=True
  uv=mesh.uv_layers.new(name='Metre UV')
  for poly in mesh.polygons:
   axis=max(range(3),key=lambda j:abs(poly.normal[j]))
   for li in poly.loop_indices:
    p=mesh.vertices[mesh.loops[li].vertex_index].co;a,b=(p.y,p.z)if axis==0 else (p.x,p.z)if axis==1 else (p.x,p.y)
    uv.data[li].uv=(a/1.5,b/1.5)
  bpy.context.view_layer.objects.active=ob;ob.select_set(True)
  bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT');ob.select_set(False)
 bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',export_apply=True,export_yup=True)
 print('MODELED',name,'mesh batches',len(batches),'vertices',sum(len(b[0]) for b in batches.values()))
 batches.clear()
# Hut set: 4.2 × 4 m. Proper doorway and side window openings, distinct
# plywood inner lining, weatherproof corrugated metal roofing, framing.
zone='Foundation and floorboards'
box('darkcon',0,-.045,2.1,4.35,.13,4.19,.025)
for i in range(22):
 x=-2.08+(i+.5)*.19
 box('wood' if i%4==0 else 'ply',x,.031,2.10,.184,.078,4.05,.006)
 for z in [.21,3.98]:
  bar('steel',(x,.070,z),(x,.078,z),.009,6)
box('concrete',0,.015,-.14,1.08,.07,.45,.012)
for z in [.35,3.82]:
 box('wood',0,.087,z,4.12,.08,.063,.009)
zone='Front door framing and corrugation'
# Build actual opaque wall sections with face and corrugation (not a solid
# blocking wall with a fake door texture).
def front_panel(x,w,y,h):
 box('ply',x,y,.04,w,h,.10,.012)
 box('bluepaint',x,y,-.031,w,h,.025,.004)
 for j in range(max(1,int(w/.11))):
  xx=x-w/2+.055+j*.11
  box('roofedge',xx,y,-.05,.032,h,.028,.004)
for x,w in [(-1.32,1.54),(1.32,1.54)]:
 front_panel(x,w,1.28,2.56)
front_panel(0,1.06,2.34,.44)
for x in [-.53,.53]:
 box('wood',x,1.10,.073,.105,2.18,.15,.010)
box('wood',0,2.16,.077,1.17,.145,.16,.012)
zone='Side walls with actual casement aperture'
def side_panel(s,z,d,y,h):
 x=s*2.08
 box('ply',x,y,z,.105,h,d,.01);box('bluepaint',x+s*.067,y,z,.028,h,d,.005)
 for j in range(max(1,int(d/.12))):
  zz=z-d/2+.06+j*.12;box('roofedge',x+s*.089,y,zz,.032,h,.035,.005)
side_panel(1,2.1,4.15,1.28,2.56)
# West side window: z interval 1.24..2.56, y=1.03..1.94.
for z,d in [(.65,1.30),(3.36,1.54)]:
 side_panel(-1,z,d,1.28,2.56)
side_panel(-1,1.91,1.33,.49,.98);side_panel(-1,1.91,1.33,2.27,.60)
for z in [1.24,2.57]:
 box('wood',-2.08,1.50,z,.16,1.01,.078,.01)
for y in [1.02,1.96]:
 box('wood',-2.08,y,1.91,.16,.085,1.40,.01)
box('wood',-2.006,1.02,1.91,.32,.052,1.50,.008)
bar('steel',(-2.10,1.05,1.91),(-2.10,1.91,1.91),.018,8)
# Back wall/ceiling, timber studs and internal cabling.
zone='Rear wall and roof'
box('ply',0,1.28,4.13,4.23,2.56,.112,.011)
box('bluepaint',0,1.28,4.20,4.23,2.56,.033,.004)
for j in range(37):box('roofedge',-2.09+j*.116,1.28,4.228,.035,2.56,.029,.004)
for x in [-1.97,-1.,0.,1.,1.97]:
 box('wood',x,1.29,4.027,.073,2.49,.082,.008)
for s in [-1,1]:
 for z in [.18,1.02,2.79,4.00]:
  box('wood',s*1.995,1.28,z,.085,2.50,.077,.009)
 for z in [.15,1.24,2.35,3.45,4.10]:
  bar('wood',(0,2.79,z),(s*2.19,2.56,z),.061,8)
  # Roof skins and standing corrugation seams.
 x0=0.;x1=s*2.36;z0=-.27;z1=4.47
 top=[(x0,2.83,z0),(x1,2.57,z0),(x1,2.57,z1),(x0,2.83,z1)]
 direct('roof',top+[(x,y-.08,z)for x,y,z in top],[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)])
 for j in range(43):
  z=z0+.11*j
  bar('roofedge',(0,2.843,z),(s*2.36,2.583,z),.015,6)
 bar('steel',(s*2.38,2.51,-.25),(s*2.38,2.51,4.45),.072,10)
 bar('steel',(s*2.38,2.51,4.20),(s*2.38,.26,4.20),.052,9)
 # Gabled triangles close both ends above header.
 for z in [0.03,4.12]:
  direct('ply',[(0,2.80,z),(s*2.1,2.57,z),(0,2.56,z)],[(0,1,2),(2,1,0)])
# A real utilitarian ceiling tube lamp and wire; no text label.
zone='Electrical details'
box('ivory',0,2.50,2.25,1.12,.067,.20,.019)
for x in [-.55,.55]:box('grays',x,2.49,2.25,.075,.10,.24,.009)
bar('ivory',(-.47,2.445,2.25),(.47,2.445,2.25),.044,10)
for z in [2.26,3.96]:bar('steel',(0,2.53,z),(0,2.53,z+.02),.023)
bar('rubber',(0,2.52,2.31),(0,2.52,4.0),.014,7)
bar('rubber',(0,2.52,4.0),(0,1.36,4.0),.014,7)
box('grays',0,1.54,4.014,.29,.41,.15,.018)
box('ivory',0,1.54,3.927,.26,.38,.042,.008)
for x in [-.09,.09]:box('rubber',x,1.55,3.90,.039,.08,.022,.005)
# Practical bench with detailed bracing, rounded desktop and CRT computer.
zone='Office desk and CRT workstation'
box('wood',-1.10,.81,3.55,1.53,.09,.93,.018)
for x in [-1.76,-.44]:
 for z in [3.16,3.91]:
  box('steel',x,.42,z,.067,.77,.067,.007)
 for y in [.16,.70]:box('steel',x,y,3.54,.065,.044,.78,.005)
box('steel',-1.10,.22,3.94,1.34,.057,.048,.005)
# Cathode-ray monitor housing and tapered rear, actual stand and inset screen.
cx=-1.05;cy=1.18;cz=3.48
box('ivory',cx,.898,cz,.41,.092,.34,.024)
box('grays',cx,.966,cz,.24,.10,.24,.02)
# Flared monitor with rounded bevelled edges, rear ventilation and seam.
box('ivory',cx,cy,cz,.62,.47,.47,.033)
box('ivory',cx,cy,cz+.20,.49,.38,.27,.030)
box('grays',cx,cy,cz-.249,.54,.39,.042,.018)
box('glassgreen',cx,cy+.015,cz-.278,.47,.305,.027,.014)
for i in range(10):
 box('grays',cx-.227+i*.050,cy+.233,cz+.04,.014,.010,.20,.003)
for y in [1.075,1.115,1.155,1.195,1.235,1.275]:
 box('grays',cx+.312,y,cz+.03,.013,.012,.16,.003)
box('grays',cx+.198,cy-.185,cz-.276,.063,.034,.018,.006)
bar('yellow',(cx+.238,cy-.184,cz-.289),(cx+.238,cy-.184,cz-.299),.009,8)
# Tower PC with floppy bay, power button and intake louvers.
box('ivory',-1.72,.35,3.68,.37,.57,.60,.024)
box('grays',-1.72,.53,3.36,.27,.14,.023,.007)
for y in [.49,.56]:
 box('ivory',-1.72,y,3.335,.25,.043,.018,.004);box('rubber',-1.72,y,3.32,.205,.010,.010,.003)
for j in range(8):box('grays',-1.72,.19+j*.027,3.335,.29,.009,.010,.003)
box('ivory',-1.60,.39,3.322,.055,.048,.022,.008)
bar('rubber',(-1.60,.58,3.96),(-1.20,.77,4.00),.015,8);bar('rubber',(-1.20,.77,4.00),(-1.05,1.10,3.84),.015,8)
# Keyboard with actual distinct raised keycaps, spacebar, oblique deck and cable.
box('grays',-1.05,.873,3.00,.58,.051,.23,.015)
for j in range(5):
 for i in range(14):
  if j==4 and 4<=i<=9:continue
  box('keys',-1.05-.257+i*.038,.901,2.906+j*.043,.033,.023,.032,.004)
box('keys',-1.05,.901,3.078,.221,.023,.032,.005)
bar('rubber',(-1.05,.892,3.12),(-1.13,.895,3.21),.012,8)
box('paper',-.54,.866,3.50,.24,.007,.32,.003)
for i in range(7):box('grays',-.54,.871,3.39+i*.030,.185,.002,.006,.001)
bar('steel',(-.67,.88,3.44),(-.49,.88,3.54),.008,8)
# Proper workman's stool with apron, seat and cross braces.
zone='Stool and shelves'
for x in [-1.32,-.86]:
 for z in [2.38,2.82]:bar('steel',(x,.08,z),(x,.57,z),.026,9)
box('ply',-1.09,.61,2.60,.52,.085,.51,.025)
for z in [2.39,2.81]:bar('steel',(-1.30,.26,z),(-.88,.26,z),.020,8)
# Equipment shelving against east wall with separated objects.
for z in [2.52,3.85]:
 for x in [1.45,1.98]:box('steel',x,.81,z,.055,1.61,.055,.008)
for y in [.17,.62,1.08,1.55]:
 box('ply',1.72,y,3.18,.59,.060,1.47,.012)
 for z in [2.55,3.82]:box('steel',1.72,y-.055,z,.58,.045,.065,.008)
def helmet(x,y,z):
 # Molded asymmetrical helmet shell with curved brim and reinforcing crests,
 # underside lip and separate webbing; not a yellow sphere.
 N=28;verts=[]
 for rX,rZ,yy in [(.155,.180,0.),(.154,.173,.027),(.132,.157,.108),(.076,.097,.154),(.026,.034,.171)]:
  for i in range(N):
   a=i*math.tau/N;verts.append((x+math.cos(a)*rX,y+yy,z+math.sin(a)*rZ))
 faces=[]
 for ring in range(4):
  for i in range(N):faces.append((ring*N+i,ring*N+(i+1)%N,(ring+1)*N+(i+1)%N,(ring+1)*N+i))
 faces.append(tuple(range(4*N,5*N)));direct('yellow',verts,faces)
 v=[]
 for rr in [(.154,.180),(.188,.217)]:
  for i in range(N):
   a=i*math.tau/N;v.append((x+math.cos(a)*rr[0],y-.008+max(0.,-math.sin(a))*.008,z+math.sin(a)*rr[1]))
 direct('yellow',v,[(i,(i+1)%N,N+(i+1)%N,N+i)for i in range(N)])
 for xx in [-.035,0,.035]:
  bar('yellowpaint',(x+xx,y+.075,z-.12),(x+xx,y+.166,z-.045),.009,7)
  bar('yellow',(x+xx,y+.166,z-.045),(x+xx,y+.163,z+.055),.009,7)
 for s in [-1,1]:bar('strap',(x+s*.135,y-.005,z-.065),(x+s*.103,y-.036,z+.10),.010,6)
helmet(1.70,1.12,2.85);helmet(1.73,1.12,3.48)
# Toolbox real lid, hinges, latches, raised handle.
box('red',1.70,.81,3.40,.45,.29,.61,.030)
box('red',1.70,.973,3.40,.46,.075,.625,.019)
for x in [1.56,1.84]:box('steel',x,.96,3.075,.068,.087,.032,.008)
for z in [3.25,3.55]:bar('steel',(1.70,.999,z),(1.70,1.065,z),.016,8)
bar('rubber',(1.70,1.065,3.25),(1.70,1.065,3.55),.024,9)
# Coiled cable, sample sacks, tins, folded fabric.
for i in range(3):
 rad=.115+i*.019
 pts=[(1.69+math.cos(j*math.tau/24)*rad,.23+i*.026,2.83+math.sin(j*math.tau/24)*rad)for j in range(25)]
 for a,b in zip(pts,pts[1:]):bar('rubber',a,b,.015,8)
for z in [3.22,3.46,3.70]:
 box('wood',1.73,.30,z,.32,.22,.21,.023)
 for y in [.215,.355]:bar('steel',(1.56,y,z-.11),(1.89,y,z-.11),.014,6)
# Detailed construction paperwork, wall-mounted work vest and actual little
# hand tools. These occupy the otherwise blank rear wall, not the walking aisle.
zone='Rear wall field equipment'
box('wood',.51,1.71,4.007,.61,.45,.048,.009)
box('paper',.51,1.71,3.979,.53,.36,.006,.003)
for i in range(7):
 box('grays',.51,1.565+i*.044,3.973,.47,.004,.002,.001)
for i in range(5):box('grays',.31+i*.093,1.71,3.971,.003,.31,.002,.001)
# Draft topographic contour lines on the mounted map.
for i in range(4):
 pts=[(.51+(.035+i*.047)*math.cos(j*math.tau/24),1.71+(.025+i*.028)*math.sin(j*math.tau/24),3.966) for j in range(25)]
 for aa,bb in zip(pts,pts[1:]):bar('bluepaint',aa,bb,.0021,5)
for x in [.255,.765]:
 for y in [1.525,1.895]:bar('steel',(x,y,3.967),(x,y,3.960),.009,7)
# Hanging high-vis vest (tapered shell, independently modeled strips, seams)
vx=.83;vz=3.925;vy=1.17
shape=[(-.25,.04),(-.21,.36),(-.09,.49),(-.045,.35),(.045,.35),(.09,.49),(.21,.36),(.25,.04),(.21,-.19),(-.21,-.19)]
v=[(vx+x,vy+y,vz+z)for z in [0,.045] for x,y in shape];n=len(shape)
f=[tuple(range(n)),tuple(reversed(range(n,2*n)))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
direct('yellowpaint',v,f)
for xx in [-.11,.11]:
 bar('ivory',(vx+xx,vy+.38,vz-.012),(vx+xx*1.65,vy-.14,vz-.012),.027,6)
for y in [-.10,.08]:box('ivory',vx,vy+y,vz-.017,.40,.043,.012,.004)
bar('steel',(vx,vy+.48,vz+.05),(vx,vy+.61,vz+.05),.015,8)
# Wall-side tape measure, spanner and tightening knobs on the desk.
box('yellowpaint',-.51,.88,3.75,.09,.062,.10,.018)
bar('steel',(-.50,.91,3.75),(-.42,.91,3.82),.009,7)
bar('steel',(-.40,.875,3.3),(-.65,.875,3.36),.017,8)
for x in [-.40,-.65]:bar('steel',(x,.876,3.33),(x,.876,3.37),.023,8)
# Rack, hooks and physical attachment for separate shovel.
zone='Tool rack and wall hardware'
box('wood',1.99,1.58,1.20,.077,.16,.92,.013)
for z in [.84,1.16,1.48]:
 bar('steel',(1.94,1.53,z),(1.83,1.53,z),.023,8)
 bar('steel',(1.83,1.53,z),(1.80,1.63,z),.023,8)
for z in [.84,1.48]:box('yellowpaint',1.96,.28,z,.10,.28,.14,.014)
# Real long-handled pick/rake decoration (not the interactable shovel).
bar('handlewood',(1.79,.16,.83),(1.84,1.42,.84),.026,10)
bar('steel',(1.83,1.43,.57),(1.83,1.43,1.10),.029,9)
bar('steel',(1.83,1.43,.57),(1.83,1.34,.48),.019,8)
bar('steel',(1.83,1.43,1.10),(1.83,1.32,1.17),.019,8)
save('digger-hut')
# Separate physical door on hinge origin; opens toward the outside.
zone='Actual hinged access leaf'
box('wood',.49,1.03,0.,.97,2.06,.105,.014)
for i in range(9):box('bluepaint',.055+i*.109,1.03,-.065,.104,1.98,.026,.004)
for y in [.19,1.82]:
 box('steel',.085,y,.071,.18,.093,.027,.007)
 bar('steel',(0,y-.05,.074),(0,y+.05,.074),.027,10)
for z in [-.082,.082]:
 box('steel',.82,1.01,z,.117,.18,.027,.008)
 bar('steel',(.82,1.01,z),(.70,1.01,z+(.06 if z>0 else -.06)),.028,9)
save('digger-door')
# Real spade: 1.31m ash shaft and rounded D handle; extruded curved blade
# with central pressed ridge, rolled shoulder, sharpened different edge finish.
zone='Ash shovel shaft and D grip'
bar('handlewood',(0,-.37,0),(0,.43,0),.027,16)
for y in [-.36,-.30]:bar('shovel_steel',(0,y-.04,0),(0,y+.04,0),.035,14)
for side in [-1,1]:
 points=[(side*.02,.39,0),(side*.075,.43,0),(side*.097,.50,0),(side*.084,.58,0),(side*.06,.602,0)]
 for a,b in zip(points,points[1:]):bar('bluepaint',a,b,.027,10)
bar('rubber',(-.066,.603,0),(.066,.603,0),.031,14)
# Blade profile shaped based on a conventional utility spade, curved trough
# in cross-section; separate slender sharpened rim and bent step shoulders.
zone='Pressed concave spade blade'
rows=[(-.36,.073),(-.41,.129),(-.49,.155),(-.66,.155),(-.76,.112),(-.81,.045)]
N=11;v=[]
for off in [-.007,.007]:
 for y,w in rows:
  for i in range(N):
   u=-1.+2.*i/(N-1)
   # concavity and slight forward bend of cutting end.
   zz=.052*u*u+.035*((-.36-y)/.45)-.015+off
   v.append((w*u,y,zz))
n=N*len(rows);f=[]
for layer in [0,n]:
 for j in range(len(rows)-1):
  for i in range(N-1):
   q=layer+j*N+i;face=(q,q+1,q+N+1,q+N);f.append(face if layer==n else tuple(reversed(face)))
for j in range(len(rows)-1):
 for i in [0,N-1]:
  q=j*N+i;f.append((q,q+N,q+N+n,q+n))
for start in [0,(len(rows)-1)*N]:
 for i in range(N-1):q=start+i;f.append((q,q+n,q+1+n,q+1))
direct('shovel_steel',v,f)
for i in range(N-1):
 a=v[n+(len(rows)-1)*N+i];b=v[n+(len(rows)-1)*N+i+1]
 bar('shovel_edge',a,b,.006,6)
for s in [-1,1]:
 bar('shovel_edge',(s*.047,-.369,.043),(s*.127,-.413,.059),.015,9)
bar('shovel_steel',(0,-.30,.014),(0,-.51,.011),.043,14)
bar('shovel_steel',(0,-.48,.011),(0,-.64,.019),.025,10)
for y in [-.40,-.48]:bar('shovel_edge',(-.043,y,.016),(.043,y,.016),.010,8)
save('digger-shovel')
# Authored site kit: boundary rails, pallets, wheelbarrow, rock samples and
# signs using geometric forms. Boundary world bounds remain physical.
zone='Site yard infrastructure'
box('concrete',0,-.045,4.67,7.4,.15,1.65,.018)
for side in [-1,1]:
 for i in range(9):
  x=side*16.95;z=-29.+i*3.5
  box('concrete',x,1.0,z,.30,.22,.39,.02)
  bar('yellowpaint',(x,1.13,z),(x,2.30,z),.042,8)
 for y in [1.49,2.18]:
  bar('steel',(side*16.95,y,-29),(side*16.95,y,-1),.027,8)
# Rim north fence, stop beyond playable area.
for i in range(12):
 x=-16.7+i*3.04;z=-30.65
 bar('yellowpaint',(x,.87,z),(x,2.24,z),.045,8)
for y in [1.49,2.19]:bar('steel',(-16.7,y,-30.65),(16.74,y,-30.65),.027,8)
# Wheelbarrow with tapered pressed basin, actual wheel/axle and handles.
x=3.8;z=-.8
v=[(x-.25,.36,z-.38),(x+.25,.36,z-.38),(x+.33,.36,z+.37),(x-.33,.36,z+.37),
   (x-.42,.69,z-.59),(x+.42,.69,z-.59),(x+.46,.69,z+.55),(x-.46,.69,z+.55)]
direct('bluepaint',v,[(0,3,2,1),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
for a,b in zip(v[4:],v[5:]+v[4:5]):bar('steel',a,b,.018,8)
for s in [-1,1]:
 bar('steel',(x+s*.25,.33,z-.50),(x+s*.35,.49,z+1.02),.034,9)
 bar('rubber',(x+s*.35,.49,z+.88),(x+s*.35,.50,z+1.09),.047,12)
 bar('steel',(x+s*.24,.34,z+.23),(x+s*.24,.09,z+.43),.033,9)
bar('rubber',(x-.12,.215,z-.51),(x+.12,.215,z-.51),.21,18)
bar('yellowpaint',(x-.125,.215,z-.51),(x+.125,.215,z-.51),.125,14)
bar('steel',(x-.26,.215,z-.51),(x+.26,.215,z-.51),.035,12)
# Pallets and soil specimen boxes by hut.
for i in range(7):box('wood',-3.85,.09,-.8+i*.19,.98,.08,.16,.009)
for i in [-1,0,1]:box('wood',-3.85+i*.35,.025,-.23,.12,.08,1.32,.011)
for z in [-.55,-.12]:
 box('wood',-3.84,.32,z,.58,.43,.42,.019)
 for y in [.18,.47]:box('steel',-3.84,y,z-.215,.60,.034,.029,.004)
# Exterior yellow site post and cable spool.
bar('yellowpaint',(-3.17,.06,2.20),(-3.17,2.05,2.20),.042,9)
box('yellowpaint',-3.17,1.80,2.20,.55,.42,.050,.014)
for z in [-.15,.15]:
 bar('wood',(3.80,.25,2.30+z),(3.80,.25,2.33+z),.25,20)
bar('rubber',(3.80,.25,2.18),(3.80,.25,2.43),.175,18)
for s in [-1,1]:
 for z in [-28.,-18.,-8.]:
  tree(s*20.8,z,4.7)
# Irregular modeled distant rock ridges and clustered foliage outside
# the excavatable density; varied elevations stop the artificial horizon.
zone='Peripheral rock strata and wooded skyline'
def mound(x,z,rx,rz,h):
 N=18;verts=[]
 for r,y in [(1.,.58),(.82,h*.35),(.52,h*.72),(.18,h)]:
  for i in range(N):
   a=i*math.tau/N;w=1.+R.uniform(-.10,.10)
   verts.append((x+math.cos(a)*rx*r*w,y+R.uniform(-.14,.14),z+math.sin(a)*rz*r*w))
 faces=[]
 for ring in range(3):
  for i in range(N):
   a=ring*N+i;b=ring*N+(i+1)%N;faces.append((a,b,b+N,a+N))
 faces.append(tuple(range(3*N,4*N)));direct('earth',verts,faces)
for x,z,rx,rz,h in [(-27,-27,9,10,5.6),(26,-23,8,11,4.9),(-26,-6,7,9,4.1),(26,-6,8,11,4.2),(-12,-38,12,8,5.2),(8,-40,12,10,6.1),(24,-34,11,9,5.4)]:
 mound(x,z,rx,rz,h)
 for i in range(3):tree(x+R.uniform(-rx*.72,rx*.72),z+R.uniform(-rz*.6,rz*.6),h+R.uniform(2.2,3.5))
# Two construction aggregate stockpiles and stacks of shoring planks near
# the real surface approach, outside the central walking ramp.
zone='Work area spares'
for s in [-1,1]:
 for j in range(4):
  for i in range(5):box('wood',s*6.6,.15+j*.11,-1.50+i*.17,.92,.089,.148,.012)
 for z in [-2.4,-.8]:box('wood',s*6.6,.09,z,1.02,.16,.13,.012)
for x,z in [(-8,-2.5),(8,-2.5)]:
 for i in range(6):
  yy=.12+i*.045
  box('concrete',x+R.uniform(-.6,.6),yy,z+R.uniform(-.45,.45),.38,.22,.33,.045)
# Distant quarry ground beyond the bounded playable cells prevents visible
# strip cut at the horizon; the actual excavatable cells stay separate.
for side in [-1,1]:box('earth',side*25.8,.47,-14.,15.4,.30,48.,.025)
box('earth',0,.47,-39.8,36.,.30,15.4,.025)
box('earth',0,-.15,10.6,36.,.30,13.2,.025)
save('digger-site')
