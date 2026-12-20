extends RefCounted
## Platform architecture only. All dimensions are local to the original hall.
## Art has no physics, audio, operator decisions or _process. Five shared draw
## groups, rebuilt only while changing stop; no per-piece nodes or lights.
const Y := -6.4
const THEMES := {
 "beaver": ["2c211e","69402b","ac784b","42674d","e1b172","ffd994"],
 "redneck": ["202b32","663f32","864235","a78761","d3b495","ffca82"],
 "spacex": ["111e31","294155","9badb4","dbe8e4","328f9e","a9fff3"],
 "outcast": ["1f202a","443947","685965","8c5955","cbbda3","ff9a54"],
 "neutral": ["242e32","454a43","778278","8e4633","c3ae80","d2dfac"]}
const FAMILY := {"beaver":"ЗАПРУДА","redneck":"ЛЕСНАЯ ЖЕЛЕЗНАЯ ДОРОГА","spacex":"STARBASE  /  TRANSIT","outcast":"ПОДЗЕМНЫЙ СИНОД","neutral":"ГОРОДСКАЯ ЛИНИЯ"}
const LANDMARKS := {
 "beaver":["КОЛЕСО ВОДОСБРОСА","КОРНИ ХРАНИТЕЛЯ","РЕЧНЫЕ СТУПЕНИ"],
 "redneck":["ЛЕСОПИЛЬНЫЙ ЦЕХ","БАШЕННЫЕ ЧАСЫ","ФЕРМА СТАРОГО МОСТА"],
 "spacex":["ОРБИТАЛЬНЫЙ АТЛАС","СЕКЦИЯ ДВИГАТЕЛЯ","СТЫКОВОЧНЫЙ ШЛЮЗ"],
 "outcast":["РОЗА ПОМЯНУТЫХ","ОРГАН ТЕНЕЙ","ВРАТА СКЛЕПА"],
 "neutral":["ПОМПОВАЯ","ДЕПОВСКАЯ ПОДСТАНЦИЯ","ПАННО СТАРОЙ ЛИНИИ"]}
var holder := Node3D.new()
var batches:Array[MultiMesh] = []
var batch_nodes:Array[MultiMeshInstance3D] = []
var glyphs:Array[Label3D] = []
var pools:Array = [[],[],[],[],[]]
var tags:Dictionary = {}
var family:="neutral"
var swatches:PackedColorArray=PackedColorArray()
var plan:Dictionary={}
var pieces:=0
var last_key:=""
var _face:=1.
var _z:=17.68
var _floor:=Y

func install(parent:Node3D,font:Font,stops:Array)->void:
 holder.name="MetroStationAtelier"
 parent.add_child(holder)
 var ids:PackedStringArray=[]
 for stop in stops:
  if str(stop.get("mode",""))=="metro":ids.append(str(stop.id))
 ids.sort()
 for i in ids.size():tags[ids[i]]=i
 for i in 5:
  var mesh:PrimitiveMesh
  if i==0 or i==3:mesh=BoxMesh.new()
  elif i==1 or i==4:
   var cyl:=CylinderMesh.new()
   cyl.radial_segments=12;cyl.rings=0;cyl.top_radius=.5;cyl.bottom_radius=.5;cyl.height=1.;mesh=cyl
  else:
   var ell:=SphereMesh.new();ell.radial_segments=12;ell.rings=4;ell.radius=.5;ell.height=1.;mesh=ell
  var mat:=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true
  mat.roughness=.76 if i<2 else .48
  if i>=3:mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  var mult:=MultiMesh.new();mult.transform_format=MultiMesh.TRANSFORM_3D;mult.use_colors=true;mult.mesh=mesh
  var node:=MultiMeshInstance3D.new();node.multimesh=mult;node.material_override=mat
  node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  holder.add_child(node);batches.append(mult);batch_nodes.append(node)
 for i in 6:
  var label:=Label3D.new();label.font=font;label.font_size=52;label.outline_size=3;label.outline_modulate=Color("172029");label.shaded=false
  label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;holder.add_child(label);glyphs.append(label)

static func recipe(stop:Dictionary,num:int)->Dictionary:
 var id:=str(stop.get("id",""));var name_seed:=posmod(str(stop.get("name","")).hash(),131)
 # An ordinal in the fixed atlas gives each stop an unambiguous pier rhythm;
 # name and stable ID choose its landmark, roof language and panelling.
 var seed_value:=posmod(id.hash()+name_seed,104729)
 var feature:=seed_value%3
 var pa:=str(stop.get("pa_key",""))
 if pa in ["plotina","depo","kosmo"]:feature=0
 elif pa in ["sosny","delyanka"]:feature=1
 return {"feature":feature,"bay":3+posmod(num,5),"roof":posmod(num/5+seed_value,4),"ledger":num,
  "weave":posmod(num/5,4),"phase":float(posmod(seed_value,11))/10.}

func apply(stop:Dictionary,builder:String,legacy_visuals:=true)->void:
 for node in batch_nodes:node.visible=legacy_visuals
 for i in glyphs.size():glyphs[i].visible=legacy_visuals or i%3==0
 var key:="%s/%s/%s/%s"%[stop.id,stop.name,builder,legacy_visuals]
 if key==last_key:return
 last_key=key
 family=builder if THEMES.has(builder) else "neutral"
 var num:int=tags.get(str(stop.id),posmod(str(stop.id).hash(),99))
 plan=recipe(stop,num)
 swatches.clear()
 for h in THEMES[family]:swatches.append(Color(h))
 for pl in pools:pl.clear()
 pieces=0
 for side in 2:
  _face=1. if side==0 else -1.
  _z=15.77 if side==0 else 52.77
  _floor=Y
  if legacy_visuals:_platform(side,stop)
  else:_label(side*3,str(stop.get("name","")).to_upper(),7.7,1.68 if family=="beaver" else 1.91,.31 if family=="beaver" else 1.0,5.9)
 if legacy_visuals:_entry(stop)
 for i in 5:
  var m:MultiMesh=batches[i];var data:Array=pools[i]
  m.instance_count=data.size()
  for j in data.size():
   m.set_instance_transform(j,data[j][0]);m.set_instance_color(j,data[j][1])
 # A fixed station has no need to retain intermediate transforms.
 for pl in pools:pl.clear()

func _at(x:float,y:float,d:float)->Vector3:return Vector3(_face*x,_floor+y,_z+_face*d)
func _add(k:int,p:Vector3,d:Vector3,c:int,b:=Basis.IDENTITY)->void:
 var xf:=Transform3D(b.scaled_local(d.abs()),p)
 pools[k].append([xf,swatches[c]])
 pieces+=1
func _box(x:float,y:float,d:float,w:float,h:float,deep:float,c:int,glow:=false)->void:
 _add(3 if glow else 0,_at(x,y,d),Vector3(w,h,deep),c)
func _orb(x:float,y:float,d:float,w:float,h:float,deep:float,c:int)->void:
 _add(2,_at(x,y,d),Vector3(w,h,deep),c)
func _beam(a:Vector3,b:Vector3,r:float,c:int,glow:=false,flat:=false)->void:
 var aa:=_at(a.x,a.y,a.z);var bb:=_at(b.x,b.y,b.z);var along:=bb-aa
 if along.length_squared()<.00001:return
 var orient:=Basis(Quaternion(Vector3.UP,along.normalized()))
 _add((3 if glow else 0) if flat else (4 if glow else 1),(aa+bb)*.5,Vector3(r,along.length(),r),c,orient)
func _line(x:float,y:float,xx:float,yy:float,d:float,w:float,c:int,glow:=false,flat:=false)->void:
 _beam(Vector3(x,y,d),Vector3(xx,yy,d),w,c,glow,flat)
func _ring(x:float,y:float,d:float,rx:float,ry:float,w:float,c:int,n:=16,glow:=false,start:=0.,end:=TAU)->void:
 for i in n:
  var a:=lerpf(start,end,float(i)/float(n));var b:=lerpf(start,end,float(i+1)/float(n))
  _line(x+cos(a)*rx,y+sin(a)*ry,x+cos(b)*rx,y+sin(b)*ry,d,w,c,glow)
func _label(idx:int,txt:String,x:float,y:float,d:float,width:float)->void:
 var n:Label3D=glyphs[idx];n.text=txt;n.position=_at(x,y,d);n.rotation.y=0. if _face>0. else PI
 n.pixel_size=minf(.0039,width/maxf(1.,n.font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,52).x))
 n.modulate=swatches[5]

func _platform(side:int,stop:Dictionary)->void:
 var hero:float=-10.0
 # Two architectural wings, no scenery in the concourse mouth, track gap,
 # ramp, map board, narrow interchange or platform warning demarcation.
 for sg:float in [-1.,1.]:
  _box(sg*8.15,1.9,-.30,11.4,3.8,.22,0)
  _box(sg*8.15,.22,-.13,11.45,.34,.34,1)
  _box(sg*8.15,3.6,-.12,11.45,.26,.40,1)
  var bays:int=plan.bay
  for j in bays+1:
   var x:float=sg*(2.68+10.85*float(j)/float(bays))
   _pier(x,j)
  # Transverse ceiling pattern occupies the back of the *usable* platform,
  # never the bridge approach or opening of either escalator.
  for j in 3:
   var xx:float=sg*(3.25+j*3.35+float(plan.phase)*.38)
   _canopy(xx,j)
   _vault(xx,j)
 # Hero exhibits are bas-relief built into platform walls. No protrusion into aisle.
 _box(hero,1.75,.012,4.35,2.52,.11,0)
 _box(hero,.49,.11,4.49,.12,.25,4)
 _box(hero,2.99,.11,4.49,.09,.19,4)
 match family:
  "beaver":_beaver(hero)
  "redneck":_mill(hero)
  "spacex":_space(hero)
  "outcast":_crypt(hero)
  _: _works(hero)
 # Secondary entrance plaque. Its metal/wood/stone cartouche deliberately
 # sits clear of the route map to preserve existing functional signage.
 _box(7.7,1.67,.02,6.45,1.77,.16,0)
 _box(7.7,2.49,.14,6.52,.07,.17,4);_box(7.7,.84,.14,6.52,.06,.17,4)
 _label(side*3,str(stop.get("name","")).to_upper(),7.7,1.91,.145,5.9)
 _label(side*3+1,"%s   /   %02d"%[FAMILY[family],int(plan.ledger)+1],7.7,1.39,.15,5.5)
 _label(side*3+2,LANDMARKS[family][int(plan.feature)],hero,.28,.22,3.7)
 # Each station has its own milled legend: real transom slats rather than
 # a texture, laid out by stop atlas number. Recognisable while passing.
 for k in 6:
  var notch:=1 if (int(plan.ledger)&(1<<k))!=0 else 0
  _box(5.37+k*.91,1.06,.16,.34+notch*.23,.045+notch*.08,.05,4 if notch else 2,notch==1)

func _pier(x:float,j:int)->void:
 match family:
  "beaver":
   _line(x,.08,x+.12*sin(j+.8),3.49,-.09,.27,2)
   _line(x,2.4,x-.48,3.54,-.075,.13,1);_line(x,2.62,x+.65,3.54,-.08,.14,2)
   for k in 3:
    var off:float=.15*k
    _orb(x+.12*sin(j*2.7+k),3.34-off,-.01,.57-off,.30,.22,3)
   _line(x-.25,.16,x+.02,.64,-.02,.12,4)
  "redneck":
   _box(x,1.81,-.12,.14,3.37,.22,1);_box(x,1.82,.006,.22,3.39,.06,2)
   for v in [.58,2.64,3.05]:_orb(x,float(v),.065,.087,.087,.076,4)
   _line(x-.49,3.48,x,2.91,-.01,.12,3,false,true)
  "spacex":
   _line(x,.14,x+.06,1.9,-.08,.12,2,false,true)
   _line(x+.06,1.9,x+.71,3.48,-.08,.19,3,false,true)
   _line(x+.21,2.12,x+.72,3.34,.005,.046,5,true,true)
   _box(x, .18, .008,.44,.12,.17,4)
  "outcast":
   _line(x-.15,.16,x-.15,2.52,-.09,.19,2);_line(x+.14,.16,x+.14,2.54,-.09,.19,1)
   _box(x,.26,-.04,.61,.27,.39,2)
   for sg:float in [-1.,1.]:
    _line(x,2.32,x+sg*.46,3.04,-.04,.19,2);_line(x+sg*.46,3.04,x+sg*1.03,3.52,-.04,.15,2)
   _orb(x,2.61,-.012,.29,.45,.22,3)
  _:
   _box(x,1.8,-.08,.29,3.39,.28,2)
   for k in 3:
    _line(x-.14,.51+k*.22,x+.14,.70+k*.22,.067,.102,3,false,true)
   _box(x,3.03,.095,.34,.12,.1,4)

func _canopy(x:float,j:int)->void:
 var style:int=plan.roof
 var depth:float=1.27+.2*int(plan.weave)
 _beam(Vector3(x,3.58,.04),Vector3(x,3.36,depth+.78),.15,2,false,family!="beaver")
 var shift:float=[-.32,.38,.04,.62][style]*(-1. if j%2==0 else 1.)
 _beam(Vector3(x,3.39,depth+.7),Vector3(x+shift,3.23,depth+.75),.081,4)
 match family:
  "beaver":
   _box(x+shift,3.15,depth+.75,.32,.09,.27,1)
   _orb(x+shift,2.99,depth+.75,.21,.30,.21,4)
   _box(x+shift,3.,depth+.75,.13,.19,.13,5,true)
  "outcast":
   for t:float in [-.25,.25]:
    _line(x+shift,3.08,x+shift+t,3.17,depth+.75,.055,2)
    _line(x+shift+t,3.13,x+shift+t,3.28,depth+.75,.062,4)
    _box(x+shift+t,3.30,depth+.75,.045,.093,.045,5,true)
  "redneck":
   _box(x+shift,3.18,depth+.7,.88,.13,.41,1);_box(x+shift,3.10,depth+.7,.66,.045,.30,5,true)
  "spacex":
   _box(x+shift,3.22,depth+.72,1.83,.08,.23,3);_box(x+shift,3.16,depth+.72,1.57,.026,.13,5,true)
  _:
   _box(x+shift,3.19,depth+.72,.91,.16,.28,0)
   _box(x+shift,3.095,depth+.72,.75,.04,.13,5,true)
   for a:float in [-.28,0.,.28]:_box(x+shift+a,3.10,depth+.72,.045,.07,.29,1)

func _beaver(x:float)->void:
 match int(plan.feature):
  0:
   _ring(x,1.78,.23,.93,.93,.16,2);_ring(x,1.78,.24,.70,.70,.07,4)
   for i in 12:
    var a:=TAU*i/12.;var ax:=x+cos(a)*.95;var ay:=1.78+sin(a)*.95
    _line(x,1.78,ax,ay,.22,.07,4)
    _line(ax-cos(a+1.1)*.14,ay-sin(a+1.1)*.14,ax+cos(a+1.1)*.14,ay+sin(a+1.1)*.14,.28,.13,2,false,true)
   for sg:float in [-1.,1.]:_line(x+sg*.62,.58,x,1.78,.15,.13,1)
   _orb(x,1.78,.32,.30,.30,.14,4)
  1:
   for sg:float in [-1.,1.]:
    _line(x,.77,x+sg*.39,1.91,.22,.24,2);_line(x+sg*.39,1.89,x+sg*1.14,2.58,.2,.17,2)
    for i in 5:
     var xx:=x+sg*(.29+.23*i);var yy:=2.04+sin(i*.79)*.35
     _line(x+sg*.21,1.63,xx,yy,.207,.12-i*.011,2)
     _line(xx,yy,xx+sg*.27,yy+.23,.211,.065,4)
     _orb(xx+sg*.25,yy+.19,.23,.55,.31,.21,3)
     _orb(xx+sg*.42,yy+.11,.23,.34,.23,.18,3)
     _line(x+sg*.13,.91,x+sg*(.42+.18*i),.71+sin(i*.93)*.081,.19,.107-i*.009,2)
     _line(x+sg*(.42+.18*i),.71+sin(i*.93)*.081,x+sg*(.65+.22*i),.64+sin(i*1.41)*.05,.195,.057,4)
   _orb(x,1.22,.25,.34,1.02,.18,2)
   for i in 3:_line(x-.075+i*.075,.91,x-.12+i*.084,1.63,.346,.023,1)
  2:
   for i in 6:
    var xx:=x-1.6+i*.51;var hh:=1.11+i*.21
    _box(xx,.55+hh*.5,.14,.53,hh,.22,1)
    _box(xx,hh+.51,.27,.55,.09,.13,4)
    _line(xx+.18,hh+.50,xx+.18,hh+.17,.30,.055,5,true)
   for i in 7:_orb(x-1.55+i*.5,.66,.25,.47,.12,.16,3)

func _mill(x:float)->void:
 match int(plan.feature):
  0:
   _ring(x,1.78,.24,.81,.81,.31,3,20)
   for i in 20:
    var a:=TAU*i/20.;var b:=a+.16
    _line(x+cos(a)*.76,1.78+sin(a)*.76,x+cos(b)*1.01,1.78+sin(b)*1.01,.25,.12,4,false,true)
   _ring(x,1.78,.32,.22,.22,.13,1)
   for q in 6:
    var a:=TAU*q/6.;_orb(x+cos(a)*.53,1.78+sin(a)*.53,.29,.13,.13,.07,2)
  1:
   _ring(x,1.76,.25,.91,.91,.17,3,20);_ring(x,1.76,.26,.76,.76,.049,4,20)
   for q in 12:
    var a:=TAU*q/12.;_line(x+cos(a)*.62,1.76+sin(a)*.62,x+cos(a)*.77,1.76+sin(a)*.77,.27,.047,4)
   _line(x,1.76,x-.36,2.05,.30,.10,4);_line(x,1.76,x+.31,2.33,.30,.068,5,true)
  2:
   for k in 5:
    var xx:=x-1.70+k*.68
    _line(xx,1.21,xx+.34,2.31,.23,.11,3,false,true);_line(xx+.34,2.31,xx+.68,1.21,.23,.11,3,false,true)
   _box(x,1.22,.24,3.62,.12,.17,4);_box(x,2.35,.24,3.62,.13,.17,2)
 for g:float in [-1.,1.]:
  for j in 3:_box(x+g*1.64,.92+j*.14,.16,.47,.055,.05,2 if j%2 else 4)

func _space(x:float)->void:
 match int(plan.feature):
  0:
   _ring(x,1.72,.23,1.48,.61,.051,2,24);_ring(x,1.72,.25,.67,.91,.048,4,20)
   _ring(x,1.72,.26,1.04,.96,.031,3,24);_orb(x,1.72,.29,.38,.38,.22,3)
   _orb(x+1.18,2.07,.27,.17,.17,.13,4)
   _box(x-.96,1.06,.27,.19,.10,.08,5,true)
  1:
   _ring(x,1.76,.23,.93,.93,.14,3,20);_ring(x,1.76,.25,.43,.43,.14,2,16)
   for i in 15:
    var a:=TAU*i/15.
    _line(x+cos(a)*.48,1.76+sin(a)*.48,x+cos(a+.32)*.87,1.76+sin(a+.32)*.87,.24,.097,3,false,true)
   _ring(x,1.76,.28,.24,.24,.079,5,12,true)
  2:
   _ring(x,1.75,.24,1.38,.98,.18,2,8);_ring(x,1.75,.27,1.13,.77,.08,5,8,true)
   _line(x-.23,.96,x+.21,2.53,.22,.14,3,false,true)
 for q in 4:
  _box(x+1.59,1.17+.28*q,.18,.22+.08*q,.062,.047,4,q==2)

func _crypt(x:float)->void:
 for side:float in [-1.,1.]:
  for k in 3:
   var xx:=x+side*(1.08+k*.26);var y:=.76+.15*k
   _line(xx,.59,xx,y,.24,.078,4);_box(xx,y+.074,.24,.051,.11,.053,5,true)
 match int(plan.feature):
  0:
   _ring(x,1.83,.22,.88,.88,.13,2,18)
   for i in 8:
    var a:=TAU*i/8.;var px:=x+cos(a)*.38;var py:=1.83+sin(a)*.38
    _ring(px,py,.24,.20,.20,.047,4,8)
    _line(x+cos(a)*.59,1.83+sin(a)*.59,x+cos(a)*.84,1.83+sin(a)*.84,.23,.07,3)
   _orb(x,1.83,.25,.27,.34,.14,4)
  1:
   for i in 11:
    var xx:=x+(i-5)*.216;var h:=1.07+.15*absi(i-5)
    _line(xx,.79,xx,.79+h,.22,.13,2)
    _line(xx-.045,.79+h-.23,xx+.052,.79+h-.11,.28,.046,4)
   _box(x,.73,.19,2.62,.22,.23,3)
  2:
   for i in 2:
    var r:=1.31-i*.23
    for side:float in [-1.,1.]:
     _line(x+side*r,.64,x+side*r,1.71,.22,.17,2+i)
     _line(x+side*r,1.71,x+side*.78,2.28,.22,.17,2+i)
     _line(x+side*.78,2.28,x,2.74-i*.12,.22,.17,2+i)
   _orb(x,1.73,.27,.39,.45,.17,4)
   for sg:float in [-1.,1.]:_orb(x+sg*.084,1.77,.36,.091,.115,.06,0)

func _works(x:float)->void:
 match int(plan.feature):
  0:
   for q in 3:
    var xx:=x-1.24+q*.96;var yy:=1.22+q*.31
    _line(xx,.75,xx,yy,.17,.09,2);_line(xx,yy,xx+.60,yy,.17,.09,2)
    _ring(xx,yy,.25,.27,.27,.066,3,12)
    for side:float in [-1.,1.]:_line(xx-.16,yy+side*.16,xx+.16,yy-side*.16,.25,.039,4)
  1:
   for q in 3:
    var xx:=x-1.1+q*1.04
    _box(xx,1.73,.15,.88,1.55,.19,2)
    _ring(xx,2.04,.28,.20,.20,.051,4,12)
    _line(xx-.11,1.51,xx+.08,1.73,.29,.047,3)
    for j in 3:_box(xx,1.39-.11*j,.26,.50,.032,.04,0)
  2:
   for k in 3:
    _line(x-1.68,1.+k*.22,x-.48,1.+k*.22,.2,.063,2+k)
    _line(x-.48,1.+k*.22,x+.39,1.86+k*.22,.2,.063,2+k)
    _line(x+.39,1.86+k*.22,x+1.63,1.86+k*.22,.2,.063,2+k)
    _orb(x+.74,1.86+k*.22,.25,.14,.14,.06,4)

func _entry(_stop:Dictionary)->void:
 _face=1.;_floor=0.;_z=2.34
 for sg:float in [-1.,1.]:
  var x:=sg*3.59
  _box(x,1.63,.0,1.83,3.18,.16,0)
  _pier(x-.65,0);_pier(x+.65,1)
  _box(x,3.27,.01,1.84,.13,.25,2)
  _box(x,3.17,.01,.95,.04,.13,5,true)
  # Entrance design also faces the incoming passenger, not only the platform.
  _box(x,1.85,-.13,1.37,.74,.03,1)
  for q in 3:_line(x-.44+q*.24,1.73,x-.17+q*.24,2.04,-.17,.060,4)

 # Fare-line arch is encountered before a player can even see the platforms.
 # Every intersection with the walking envelope has at least 2.45 m clearance.
 match family:
  "outcast":
   for i in 3:
    var w:=1.73+i*.19
    for sg:float in [-1.,1.]:
     _line(sg*w,1.55,sg*w,2.50,.02+i*.06,.135,2)
     _line(sg*w,2.50,sg*w*.66,3.10,.02+i*.06,.14,2)
     _line(sg*w*.66,3.10,0.,3.58+i*.06,.02+i*.06,.13,4 if i==1 else 2)
   _orb(0,3.46,-.08,.24,.31,.13,4)
  "beaver":
   for i in 4:
    _line(-3.55,3.10+.15*i,3.55,3.14+.15*i,.11*i,.212,1 if i%2 else 2)
   for sg:float in [-1.,1.]:
    _line(2.84*sg,2.21,1.52*sg,3.13,-.04,.21,2)
    for k in 6:
     var xx:=sg*(1.73+k*.29)
     _orb(xx,3.13+sin(k*1.86)*.07,-.12,.53,.27,.25,3)
     _line(xx,3.1,xx+.065*sg,2.96-.19*absf(sin(k)),-.11,.053,3)
  "redneck":
   for yy in [2.93,3.56]:_box(0,yy,-.05,7.53,.129,.28,2)
   for k in 8:
    var xx:=-3.72+k*.93
    _line(xx,2.98,xx+.46,3.52,-.065,.104,3,false,true)
    _line(xx+.46,3.52,xx+.93,2.98,-.065,.104,3,false,true)
    _orb(xx+.46,3.52,-.157,.13,.13,.068,4)
  "spacex":
   for sg:float in [-1.,1.]:
    _line(sg*3.59,2.11,sg*2.88,2.89,-.035,.25,3,false,true)
    _line(sg*2.88,2.89,sg*1.99,3.38,-.035,.25,3,false,true)
    _line(sg*1.99,3.38,0.,3.38,-.035,.25,3,false,true)
    _line(sg*2.81,2.81,sg*1.96,3.26,-.129,.065,5,true,true)
   _box(0,3.26,-.13,3.9,.065,.09,5,true)
  _:
   _box(0,3.48,.06,7.52,.38,.48,2)
   _line(-3.77,3.12,3.77,3.12,-.11,.13,1)
   for k in 9:
    var xx:=-3.33+k*.83
    _box(xx,3.48,.055,.098,.43,.54,3)

 # Enamel/timber medallions face the player on the outside of the fare line.
 for sg:float in [-1.,1.]:
  var x:=sg*3.59
  match family:
   "beaver":
    _ring(x,1.85,-.20,.46,.46,.055,4,16)
    for k in 5:_line(x-.30,1.63+k*.09,x+.25,1.72+k*.07,-.24,.061,2)
    _line(x-.19,1.55,x+.12,2.14,-.27,.14,4)
   "outcast":
    _ring(x,1.83,-.21,.48,.56,.052,3,12)
    _orb(x,1.92,-.23,.52,.52,.19,4);_orb(x,1.69,-.22,.35,.32,.14,4)
    for n:float in [-1.,1.]:_orb(x+n*.115,1.96,-.327,.13,.14,.04,0)
    _box(x,1.76,-.295,.058,.07,.07,0)
    for k in 3:_box(x-.08+k*.08,1.59,-.3,.018,.08,.019,0)
   "redneck":
    for n:float in [-1.,1.]:
     _line(x-.31*n,1.5,x+.29*n,2.21,-.24,.065,4)
     _line(x+.22*n,2.08,x+.41*n,1.99,-.25,.148,2,false,true)
   "spacex":
    _ring(x,1.84,-.23,.54,.31,.045,4,18)
    _line(x-.32,1.53,x+.27,2.23,-.25,.066,5,true,true)
   _:
    _ring(x,1.81,-.22,.34,.34,.066,4,12)
    _line(x-.34,1.79,x+.34,1.79,-.245,.075,2)
 # Floor register is outside the warning strips and changes no floor height.
 for sg:float in [-1.,1.]:
  for k in 5:
   var z:=-2.6+k*.61
   _beam(Vector3(sg*2.36,.027,z),Vector3(sg*(2.18+int(plan.roof)*.04),.027,z+.32),.036,4,family=="spacex",true)

func _vault(x:float,j:int)->void:
 # High transverse ribs project the district's silhouette out into the hall,
 # leaving 3.12 metres under every span and the upper footbridge completely free.
 if x>6. or x< -11.:return
 var peak:=3.71+.035*int(plan.roof)
 var skew:=.36+float(plan.weave)*.13
 match family:
  "outcast":
   for i in 4:
    var d:=2.68+i*1.28
    var ay:float=[3.26,3.54,peak,3.56][i];var by:float=[3.54,peak,3.56,3.26][i]
    _beam(Vector3(x,ay,d),Vector3(x+skew,by,d+1.24),.135,2)
    _beam(Vector3(x+.25,ay-.055,d),Vector3(x+skew+.25,by-.055,d+1.24),.062,4)
  "beaver":
   _beam(Vector3(x,3.47,2.2),Vector3(x+skew,3.68,7.44),.22,2)
   for k in 3:
    var d:=3.33+k*1.39
    _beam(Vector3(x,3.53,d),Vector3(x-.48,3.2,d+.51),.12,1)
    _orb(x-.28,3.29,d+.23,.56,.25,.60,3)
  "spacex":
   _beam(Vector3(x-.58,3.45,2.01),Vector3(x+skew,peak,4.7),.12,3,false,true)
   _beam(Vector3(x+skew,peak,4.7),Vector3(x-.12,3.45,7.49),.12,3,false,true)
   _beam(Vector3(x+skew+.19,peak-.07,4.7),Vector3(x+.08,3.4,7.49),.044,5,true,true)
  "redneck":
   _beam(Vector3(x,3.39,2.4),Vector3(x,3.39,7.49),.14,2,false,true)
   _beam(Vector3(x,3.75,2.4),Vector3(x,3.75,7.49),.12,1,false,true)
   for k in 4:
    var d:=2.42+k*1.22
    _beam(Vector3(x,3.41,d),Vector3(x,3.73,d+.60),.075,3,false,true)
    _beam(Vector3(x,3.73,d+.60),Vector3(x,3.41,d+1.20),.075,3,false,true)
  _:
   _beam(Vector3(x,3.6,2.32),Vector3(x+.08,3.61,7.48),.17,2)
   for k in 3:
    var d:=2.57+k*1.94
    _box(x,3.6,d,.23,.22,.11,3)
