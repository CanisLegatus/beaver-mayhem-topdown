"""Executed by the keeper dressing builder using its established Godot-space metre helpers."""
wall_ink=mat('R14 faded keeper wall print',(1,1,1),.85,tex=root/'.r14-interior-work/keeper-wall-atlas-r14.png')
wall_board=mat('R14 old painted timber backing',(.105,.205,.172),.79,tex=root/'assets/jobs/guard/supply/oak-r11-recess.png')
coat_col=mat('R14 washed slate twill',(.105,.135,.138),.84,tex=root/'.r14-interior-work/keeper-coat-twill-r14.png')
coat_norm=coat_col.node_tree.nodes.new('ShaderNodeTexImage');coat_norm.image=bpy.data.images.load(str(root/'.r14-interior-work/keeper-coat-normal-r14.png'),check_existing=True);coat_norm.image.colorspace_settings.name='Non-Color'
coat_bump=coat_col.node_tree.nodes.new('ShaderNodeNormalMap');coat_bump.inputs['Strength'].default_value=.32
coat_col.node_tree.links.new(coat_norm.outputs['Color'],coat_bump.inputs['Color']);coat_col.node_tree.links.new(coat_bump.outputs['Normal'],coat_col.node_tree.nodes.get('Principled BSDF').inputs['Normal'])
coat_cuff=mat('R14 coat edging',(.065,.083,.086),.87)
switch_bakelite=mat('R14 cream Bakelite',(.68,.57,.40),.50)
switch_back=mat('R14 brown old electrical Bakelite',(.11,.076,.056),.50)
switch_steel=mat('R14 nickel screw heads',(.56,.53,.45),.40,.64)

# Surface-mounted electrical switch; the wall's inner face is x ~= -2.652.
# Static plate and body do not rotate with the separately mounted live lever.
sx,sy,sz=-2.65,1.103,-2.66
box('Switch ebonite wall mounting plate',(sx+.008,sy,sz),(.020,.135,.107),switch_back,.008)
box('Switch ceramic housing',(sx+.037,sy,sz),(.044,.109,.089),switch_bakelite,.009)
# Rounded bezel and dark recess exactly around the mechanical pivot at x=-2.576.
box('Switch bevel face plate',(sx+.065,sy,sz),(.020,.100,.081),switch_bakelite,.008)
box('Switch lever recessed socket',(sx+.075,sy,sz),(.004,.043,.031),switch_back,.003)
for y in [sy-.038,sy+.038]:
    cyl('Switch slotted mounting screw',(sx+.076,y,sz),.006,.004,switch_steel,'x',16)
    box('Switch screw slot',(sx+.078,y,sz),(.0007,.0014,.008),switch_back,.0003)
# Contained, wall-following vintage cable channel, no dangling wire into aisle.
tube('Insulated switch supply conduit',[(sx+.012,sy+.069,sz),(sx+.012,1.29,sz),(sx+.012,1.322,sz+.020),(sx+.012,1.322,sz+.19),(sx+.031,1.322,sz+.255),(sx+.055,1.322,sz+.285)],.0065,dark)
for y in [1.195,1.26]:
    box('Conduit fixing clip',(sx+.012,y,sz),(.014,.012,.020),steel,.002)
box('Conduit horizontal fixing clip',(sx+.012,1.322,sz+.11),(.014,.020,.012),steel,.002)

# Rear wall at z=-.94, front face of trim towards room is negative Z.
# A restrained positive-x calendar beside the dog station; left of the door
# (in world coordinates negative x) the practical poster and a single coat.
# All new props remain above low seats and outside rear jamb clearance +/- .52.
def rear_print(name,x,y,z,width,height,uvbox):
    xx,yy,ww,hh=uvbox;u0=(xx+.5)/1024;u1=(xx+ww-.5)/1024;v0=1-(yy+hh-.5)/1024;v1=1-(yy+.5)/1024
    verts=[(x+width/2,y-height/2,z),(x-width/2,y-height/2,z),(x-width/2,y+height/2,z),(x+width/2,y+height/2,z)]
    me=bpy.data.meshes.new(name);me.from_pydata([B(p) for p in verts],[],[(0,1,2,3)]);me.update();uv=me.uv_layers.new()
    for li,t in zip(me.polygons[0].loop_indices,[(u0,v0),(u1,v0),(u1,v1),(u0,v1)]):uv.data[li].uv=t
    o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);o.data.materials.append(wall_ink)
    return o

# Framed worn placard mounted directly onto timber.
x,y=-1.05,1.69
box('Safety notice pine backing',(x,y,-.951),(.415,.607,.018),wood,.008)
rear_print('Safety notice printed face',x,y,-.9615,.386,.582,(4,4,504,760))
for xx in [x-.201,x+.201]:
    box('Safety notice frame upright',(xx,y,-.971),(.020,.59,.021),dark,.004)
for yy in [y-.299,y+.299]:
    box('Safety notice frame edge',(x,yy,-.971),(.415,.020,.021),dark,.004)
for xx in [x-.18,x+.18]:
    for yy in [y-.27,y+.27]:
        cyl('Safety notice retaining pin',(xx,yy,-.965),.0035,.005,bronze,'z',12)

# A genuinely layered flip calendar, binding and old pencil loop.
x,y=1.09,1.69
box('Calendar oak hanging back',(x,y,-.952),(.418,.616,.020),wood,.005)
box('Calendar page block',(x,y,-.969),(.377,.567,.016),paper,.003)
rear_print('Calendar December printed face',x,y,-.978,.373,.566,(516,4,504,760))
for xx in [x-.12,x-.04,x+.04,x+.12]:
    tube('Calendar brass spring ring',[(xx,y+.289+.010*math.sin(math.tau*i/20),-.974+.015*math.cos(math.tau*i/20)) for i in range(21)],.0018,bronze)
tube('Calendar hanging wire',[(x-.13,y+.304,-.95),(x,y+.354,-.952),(x+.13,y+.304,-.95)],.0024,dark)
cyl('Calendar wall hook',(x,y+.354,-.956),.006,.014,bronze,'z',12)
# Compact half-open wall filing rack, depth only 13cm. Mounted beyond door
# swing and not low enough to obstruct dog or player route.
x,y=1.90,1.45
box('File rack oiled backing',(x,y,-.955),(.68,.43,.021),wood,.007)
for xx in [x-.33,x+.33]:
    box('File rack sides',(xx,y,-1.03),(.028,.43,.143),wood,.005)
box('File rack shelf',(x,y-.207,-1.03),(.68,.033,.145),wood,.006)
box('File rack retaining rail',(x,y-.145,-1.10),(.68,.035,.023),dark,.004)
for i in range(5):
    xx=x-.222+i*.111
    h=.276+(.018 if i%2 else 0)
    color=[blue,olive,canvas,blue,olive][i]
    box('Indexed file rigid spine',(xx,y-.166+h/2,-1.067),(.10,h,.041),color,.003)
    box('Indexed file visible page block',(xx,y-.166+h/2,-1.024),(.085,h-.014,.045),paper,.002)
    box('Indexed file ivory index tab',(xx,y+.013,-1.089),(.056,.026,.004),paper,.001)
    for yy in [y+.065,y-.09]:
        cyl('Indexed file brass rivet',(xx,yy,-1.091),.004,.003,bronze,'z',12)
for xx in [x-.23,x+.23]:
    box('File rack wall fitting',(xx,y-.211,-.956),(.04,.088,.021),steel,.003)

# One realistically hanging work coat. Hooks are fixed to rail; cloth is
# a draped solid mesh with folds, lapels, sleeve volumes, seam/hem piping,
# brass buttons and varied thickness. No floor clutter or giant flat decal.
cx=-1.91;rail_y=1.99
box('Coat peg rail timber',(cx,rail_y,-.955),(.67,.095,.023),wood,.009)
for xx in [cx-.23,cx,cx+.23]:
    cyl('Coat hook mounting screw',(xx,rail_y,-.970),.005,.004,bronze,'z',12)
    tube('Coat hook blackened brass',[(xx,rail_y,-.969),(xx,rail_y-.005,-1.028),(xx,rail_y+.033,-1.039)],.006,bronze)
# Folded coat torso; its back lies just in front of wall; all rounded cloth
# drapes remain shallower than .19m. Waist and shoulders are profiled.
U,V=24,30;verts=[];faces=[]
for j in range(V+1):
    t=j/V;y=1.934-.79*t
    width=.36+.14*math.sin(math.pi*min(t/.9,1))+.045*t
    if t<.12:width=.12+(width-.12)*min(1.,t/.10)
    for i in range(U+1):
      u=i/U;s=2*u-1
      z=-1.040-.025*(1-s*s)-.019*math.sin(math.tau*(u*4+.26*t))*(.45+.55*t)-.014*math.cos(t*7.)
      verts.append(B((cx+s*width/2,y+.013*math.cos(u*math.pi*2)*t,z)))
for j in range(V):
    for i in range(U):
      a=j*(U+1)+i;faces.append((a,a+1,a+U+2,a+U+1))
me=bpy.data.meshes.new('Draped keeper coat torso');me.from_pydata(verts,[],faces);me.update()
ob=bpy.data.objects.new('Draped keeper coat torso',me);bpy.context.collection.objects.link(ob);ob.data.materials.append(coat_col)
uv=me.uv_layers.new(name='Cloth grain')
for p in me.polygons:
    p.use_smooth=True
    for lp in p.loop_indices:
      ix=me.loops[lp].vertex_index;uv.data[lp].uv=((ix%(U+1))/U*1.35,(ix//(U+1))/V*2.35)
solid=ob.modifiers.new('Wool coat thickness','SOLIDIFY');solid.thickness=.008
# Sleeves shaped as tapered organic sleeves with axial folds.
for side in [-1,1]:
    N,R=20,20;vv=[];ff=[]
    for j in range(R+1):
      t=j/R;mid=Vector((cx+side*(.205+.097*t-.022*math.sin(t*math.pi)),1.815-.56*t,-1.046-.023*math.sin(math.pi*t)))
      radius=.080*(1-.38*t)
      for i in range(N):
        a=math.tau*i/N;r=radius*(1+.11*math.cos(5*a+2*t))
        v=mid+Vector((r*math.cos(a),.018*math.sin(a)*math.sin(t*math.pi),r*.59*math.sin(a)))
        vv.append(B(v))
    for j in range(R):
      for i in range(N):a=j*N+i;b=j*N+(i+1)%N;ff.append((a,b,b+N,a+N))
    ff.extend([tuple(reversed(range(N))),tuple(R*N+i for i in range(N))])
    me=bpy.data.meshes.new('Keeper coat sleeve');me.from_pydata(vv,[],ff);me.update()
    o=bpy.data.objects.new('Keeper coat sleeve',me);bpy.context.collection.objects.link(o);o.data.materials.append(coat_col)
    uv=me.uv_layers.new(name='Sleeve cloth grain')
    for p in me.polygons:
      p.use_smooth=True
      ids=[me.loops[lp].vertex_index%N for lp in p.loop_indices]
      seam=max(ids)-min(ids)>N/2
      for lp in p.loop_indices:
        ix=me.loops[lp].vertex_index;uu=ix%N
        if seam and uu==0:uu=N
        uv.data[lp].uv=(uu/N*1.15,(ix//N)/R*1.6)
    x=cx+side*.302
    tube('Sleeve cuff hem',[(x+.052*math.cos(math.tau*i/32),1.26,-1.046+.030*math.sin(math.tau*i/32)) for i in range(33)],.005,coat_cuff)
for side in [-1,1]:
    tube('Folded coat collar',[(cx+side*.033,1.929,-1.079),(cx+side*.116,1.891,-1.101),(cx+side*.073,1.816,-1.124)],.012,coat_cuff)
    tube('Stitched patch pocket opening',[(cx+side*.075,1.48,-1.102),(cx+side*.19,1.48,-1.09),(cx+side*.181,1.40,-1.094)],.004,coat_cuff)
tube('Central coat placket',[(cx,1.83,-1.112),(cx-.006,1.65,-1.113),(cx+.008,1.42,-1.115),(cx-.004,1.183,-1.109)],.008,coat_cuff)
for yy in [1.73,1.60,1.47,1.34]:
    cyl('Coat burnished buttons',(cx+.019,yy,-1.122),.010,.007,bronze,'z',16)
