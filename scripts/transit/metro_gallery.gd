extends RefCounted
## Local platform kit + carriage + a sliding pool of 8 m tunnel vaults.
## The carriage stays at world scale through each 480 m leg. Only the empty
## station is recycled, behind over 100 m of opaque tunnel and a real bend.
const Y:=-6.4
const Z:=29.32
const SPAN:=480.
const STYLES:={
 "delyanka":["94502f","eaa259","ffe0aa"],"zaprud":["224f6e","4eabca","c4ebff"],
 "plotina":["156260","daa753","ffecca"],"zarech":["2e416b","aaacdc","e9eaff"],
 "kosmo":["3b385f","9db6ed","cadeff"],"sosny":["205347","8bbc82","fff0c2"],
 "rynok":["912f28","d59854","ffdaa3"],"lug":["586230","bdda82","fff5c3"],
 "depo":["702834","e37855","ffc9a6"]}
var cabin=preload("res://scripts/transit/metro_cabin.gd").new()
var platform:=Node3D.new()
var riders=preload("res://scripts/transit/metro_commuters.gd").new()
var arch:Array[Node3D]=[]
var styles:Array[Material]=[]
var fascia:=StandardMaterial3D.new()
var accent:=StandardMaterial3D.new()
var lamp:=StandardMaterial3D.new()
var pool:SpotLight3D
var bounce:OmniLight3D
var wayfinding:Array[Label3D]=[]
var destination:Array[Label3D]=[]
var route_cache:=""
var direction_cache:=0
var gate_light:=StandardMaterial3D.new()
var batch_count:=0
var static_pieces:=0
var origin:=0.
var moved:=false
var recycled:=false
var vault_index:=-10000
var tag:=""
var roof:Node3D
var bend:=0.
var speed:=0.
var s
var warm:=Color.WHITE

func install(host,env:Environment)->void:
 s=host
 platform.name="StationArchitecture"
 s.root_3d.add_child(platform)
 for child in s.root_3d.get_children():
  if child==platform or child==s.train or child==s.audio or not child is Node3D or child is Camera3D or child is WorldEnvironment:continue
  if child is AudioStreamPlayer3D and child not in [s.escalator_audio,s.platform_audio,s.chatter_audio]:continue
  child.reparent(platform,false)
 for source in [s.platform_audio,s.escalator_audio,s.chatter_audio]:
  if is_instance_valid(source) and source.get_parent()!=platform:source.reparent(platform,false)
 env.ambient_light_color=Color("#b9c9de")
 env.ambient_light_energy=.245
 env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
 env.tonemap_exposure=1.13
 env.tonemap_white=3.1
 env.fog_enabled=true;env.fog_light_color=Color("#111c26")
 env.fog_density=.009;env.fog_sky_affect=0.
 fascia.roughness=.28;fascia.metallic=.29
 accent.roughness=.28;accent.metallic=.52
 for m in [lamp,gate_light]:
  m.emission_enabled=true;m.emission_energy_multiplier=1.35
 for index in 4:
  var m:=StandardMaterial3D.new()
  m.vertex_color_use_as_albedo=true
  m.roughness=[.72,.24,.31,.52][index]
  m.metallic=[0.,.58,.16,0.][index]
  if index==3:m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  styles.append(m)
 _building()
 _car()
 _cast()
 _theme(s.current_stop)
 _batch(platform)
 _batch(s.train)
 _tunnel()
 riders.install(s,platform)
 s.camera.far=69. if OS.has_feature("mobile") else 88.

func _piece(parent:Node3D,p:Vector3,d:Vector3,c:String,finish:=0)->MeshInstance3D:
 var mesh:MeshInstance3D=s._box(p,d,c,0.,parent)
 mesh.set_meta("finish",finish)
 return mesh

func _custom(parent:Node3D,p:Vector3,d:Vector3,mat:StandardMaterial3D)->MeshInstance3D:
 var mesh:MeshInstance3D=s._box(p,d,"ffffff",0.,parent)
 mesh.material_override=mat
 mesh.set_meta("independent",true)
 return mesh

func _label(parent:Node3D,p:Vector3,heading:float,pitch:float)->Label3D:
 var glyph:=Label3D.new()
 glyph.font=s.FONT;glyph.font_size=52;glyph.pixel_size=pitch
 glyph.modulate=Color("#ffe5a8");glyph.outline_size=0
 glyph.position=p;glyph.rotation.y=heading;glyph.shaded=false
 parent.add_child(glyph)
 return glyph

func _building()->void:
 # Honey-brass directional lines lead from the kiosk to the platform.
 for side in [-1.,1.]:
  _piece(platform,Vector3(side*1.08,.015,-.4),Vector3(.048,.011,8.5),"dbb878",1)
  _piece(platform,Vector3(side*4.77,1.1,-1.7),Vector3(.07,.08,11.38),"d49d64",1)
  _piece(platform,Vector3(side*4.74,3.21,-1.75),Vector3(.16,.055,11.35),"ffdda1",3)
  for z in range(-7,4,2):
   _piece(platform,Vector3(side*4.73,2.,z),Vector3(.13,2.4,.065),"313934",1)
  # Rail and the warm hairline along the escalator tunnel.
  var slope:=atan2(6.4,12.)
  for pair in [[.22,"99663e"],[.56,"ffd28b"],[1.6,"2c3b42"]]:
   var edge:=_piece(platform,Vector3(side*2.15,float(pair[0])-3.2,10.),Vector3(.085,.072,13.55),pair[1],3 if pair[0]==.56 else 1)
   edge.rotation.x=slope
  for i in 12:
   var z:=4.42+i
   _piece(platform,Vector3(side*1.89,s._floor(Vector2(0,z))+.3,z),Vector3(.21,.10,.46),"f5d992",3)
 # Perforated kiosk grille, lit fares and two distinct card reader lights.
 for i in 16:_piece(platform,Vector3(-4.58+.14*i,.56,-1.794),Vector3(.056,.9,.047),"336462",1)
 _piece(platform,Vector3(-3.55,2.23,-3.15),Vector3(2.56,.54,.09),"122e38",2)
 s._sign("КАССА    /    8",Vector3(-3.55,2.23,-3.21),.0035,PI,platform)
 _custom(platform,Vector3(0,1.49,2.24),Vector3(.37,.04,.027),gate_light)
 # Brushed steel on the gates, edge nosings and jambs.
 for x in [-3.32,-1.52,1.52,3.32]:
  _piece(platform,Vector3(x,.46,2.28),Vector3(.22,.91,.93),"536878",1)
  _piece(platform,Vector3(x,1.02,2.28),Vector3(.23,.18,.96),"a8a395",1)
 for sign in [-1.,1.]:
  _custom(platform,Vector3(sign*9.,Y+2.86,17.41),Vector3(9.85,.56,.11),fascia)
  wayfinding.append(_label(platform,Vector3(sign*9.,Y+2.88,17.49),0.,.004))
  for j in 17:
   var x:float=sign*(4.4+.55*j)
   _piece(platform,Vector3(x,Y+2.,16.71),Vector3(.048,3.68,.24),"354346",1)
  for x in [4.,8.,12.]:
   # The metallic shoe casts a real contact shadow; station enamel inlay.
   _piece(platform,Vector3(sign*x,Y+.15,17.1),Vector3(.88,.29,.88),"394443",1)
   _custom(platform,Vector3(sign*x,Y+1.92,17.47),Vector3(.55,2.98,.115),fascia)
   _custom(platform,Vector3(sign*x,Y+1.92,17.54),Vector3(.067,2.98,.035),accent)
   _piece(platform,Vector3(sign*x,Y+3.44,17.1),Vector3(1.08,.16,.96),"b79268",1)
  # Vault ribs and indirect light follow the length of the platform.
  for i in 5:
   var a:=.13+float(i)*.28
   var z:float=22.3+sign*4.24*sin(a)
   var h:float=Y+2.92+1.02*cos(a)
   var panel:=_piece(platform,Vector3(0,h,z),Vector3(29.6,.18,1.22),"596369",1)
   panel.rotation.x=sign*.25*sin(a)
   _piece(platform,Vector3(0,h-.106,z),Vector3(29.6,.035,.038),"27373b",1)
  _custom(platform,Vector3(0,Y+3.47,22.3+sign*2.54),Vector3(28.8,.046,.16),lamp)
 _custom(platform,Vector3(0,Y+1.42,31.75),Vector3(33.8,.11,.08),accent)
 for i in range(-12,13,3):
  _piece(platform,Vector3(i,Y+.022,25.79),Vector3(1.61,.018,.081),"fce694",3)
  _piece(platform,Vector3(i,Y+.016,25.47),Vector3(1.48,.013,.26),"9c8b58",1)
  for j in 7:_piece(platform,Vector3(i-.6+.2*j,Y+.029,25.47),Vector3(.088,.02,.225),"d6b764",1)
  _custom(platform,Vector3(i,Y+2.,31.745),Vector3(2.92,.17,.08),fascia)
 for i in range(-14,15,2):
  _piece(platform,Vector3(i,Y+.010,22.12),Vector3(.50,.005,6.11),"5c6262",2)
 _custom(platform,Vector3(0,Y+2.58,15.78),Vector3(4.62,.49,.1),fascia)
 wayfinding.append(_label(platform,Vector3(0,Y+2.59,15.70),PI,.0038))
 # Track-side utility conduit and recognizable station motifs.
 roof=Node3D.new();platform.add_child(roof)
 for x in range(-12,13,4):
  _custom(roof,Vector3(x,Y+3.69,22.),Vector3(.093,.52,.093),accent)
  _custom(roof,Vector3(x,Y+3.34,22.),Vector3(1.7,.1,.4),lamp)
  _custom(roof,Vector3(x,Y+3.43,22.),Vector3(1.94,.085,.58),fascia)
 for z in [27.95,30.77]:
  _piece(platform,Vector3(0,Y-.5,z),Vector3(35.,.15,.095),"b1b8c2",1)

func _car()->void:
 var train:Node3D=s.train
 # A long dark window mask, warm light bands, inset cab and steel bumpers.
 for sign in [-1.,1.]:
  var x:float=sign*8.15
  _piece(train,Vector3(x,1.53,0),Vector3(.21,1.47,4.14),"121e29",2)
  _piece(train,Vector3(x+sign*.14,1.48,0),Vector3(.06,.97,3.58),"24445b",1)
  _piece(train,Vector3(x+sign*.18,1.46,0),Vector3(.018,1.07,.075),"60757b",1)
  _piece(train,Vector3(x+sign*.035,.35,0),Vector3(.33,.56,4.12),"183b50",2)
  _piece(train,Vector3(x+sign*.14,.762,0),Vector3(.085,.075,4.03),"e2ce96",3)
  for edge in [-1.,1.]:
   var cheek:=_piece(train,Vector3(x,1.25,edge*2.12),Vector3(.25,2.36,.41),"274950",1)
   cheek.rotation.y=sign*edge*.66
   _piece(train,Vector3(x+sign*.24,.65,edge*1.42),Vector3(.08,.14,.53),"fff2ce" if sign<0. else "f75b39",3)
  _piece(train,Vector3(x+sign*.14,2.2,0),Vector3(.055,.34,2.83),"101b23",2)
  destination.append(_label(train,Vector3(x+sign*.18,2.19,0),sign*PI*.5,.0031))
  _piece(train,Vector3(0,2.63,sign*2.267),Vector3(16.,.13,.14),"183544",1)
  _piece(train,Vector3(0,.067,sign*2.30),Vector3(15.91,.083,.05),"ebb971",1)
  _piece(train,Vector3(0,2.36,sign*.91),Vector3(15.38,.043,.115),"ffefca",3)
  _piece(train,Vector3(0,2.47,sign*1.1),Vector3(15.65,.094,.72),"232f39",1)
 for x in [-6.9,-2.5,2.5,6.9]:
  var w:=2.17 if absf(x)>6. else 3.04
  for y in [.34,.78]:
   _piece(train,Vector3(x,y,-2.332),Vector3(w,.044,.04),"cee2da",1)
  _piece(train,Vector3(x,.63,-2.339),Vector3(w,.072,.036),"f1ba6d",1)
  _piece(train,Vector3(x,1.00,-2.31),Vector3(w,.042,.076),"182328",2)
  _piece(train,Vector3(x,1.75,-2.31),Vector3(w,.046,.081),"182328",2)
  for side in [-1.,1.]:
   _piece(train,Vector3(x+side*(w*.5-.043),1.37,-2.31),Vector3(.08,.775,.081),"182328",2)
 for mark in s.MARKS:
  _piece(train,Vector3(mark,.017,-2.08),Vector3(1.73,.021,.12),"ffb54d",3)
  _piece(train,Vector3(mark,2.372,-2.344),Vector3(2.41,.335,.044),"142530",2)
  destination.append(_label(train,Vector3(mark,2.362,-2.38),PI,.0027))
  _piece(train,Vector3(mark,2.231,-2.13),Vector3(2.22,.264,.05),"132a33",2)
  var inner:=_label(train,Vector3(mark,2.234,-2.08),0.,.0022)
  inner.set_meta("next_stop",true)
  destination.append(inner)
 cabin.install(self)

func cabin_clear(p:Vector2)->bool:
 return cabin.clear(p)

func _cast()->void:
 # One downlight follows the nearest bank of high-level fixtures. Static
 # fill and emissive strips approximate indirect bounce on mobile.
 pool=SpotLight3D.new();platform.add_child(pool)
 pool.rotation.x=-PI*.5;pool.spot_range=8.
 pool.spot_angle=57.;pool.spot_attenuation=1.2
 pool.light_energy=2.2;pool.shadow_enabled=not OS.has_feature("mobile")
 pool.shadow_bias=.04;pool.shadow_normal_bias=.55
 bounce=OmniLight3D.new();s.train.add_child(bounce)
 bounce.position=Vector3(0,1.58,-1.47);bounce.omni_range=5.8
 bounce.light_color=Color("#ffbc72");bounce.light_energy=.24

func _theme(stop:Dictionary)->void:
 tag=str(stop.id)
 var key:=str(stop.get("pa_key",""))
 var palette:Array=STYLES[key] if STYLES.has(key) else STYLES.values()[absi(tag.hash())%STYLES.size()]
 fascia.albedo_color=Color(palette[0]);accent.albedo_color=Color(palette[1])
 warm=Color(palette[2])
 lamp.albedo_color=warm;lamp.emission=warm
 pool.light_color=warm
 for label in wayfinding:label.text=str(stop.name)
 for label in s.station_signs:label.text=str(stop.name)
 # Three distinct overhead profiles: high line, staggered hanging ribbon,
 # and compressed canopy. They have separate light and baffle silhouettes.
 var design:=absi(tag.hash())%3
 roof.scale=Vector3(1.,1.,[1.,2.,.68][design])
 roof.position.z=22.*(1.-roof.scale.z)
 for j in roof.get_child_count()/3:
  var h:=.28*sin(j*1.6) if design==1 else (-.18 if design==2 else .0)
  for k in 3:
   var n:Node3D=roof.get_child(3*j+k)
   n.position.y=Y+[3.69,3.34,3.43][k]+h

func _batch(parent:Node3D)->void:
 # Collapse hundreds of static panels by finish. One shared native BoxMesh
 # and instance colours per finish, no per-frame mesh rebuilding.
 var batches:={}
 for child in parent.get_children():
  if not child is MeshInstance3D or not child.mesh is BoxMesh:continue
  if child==s.gate_fin or child in s.steps or child.get_meta("independent",false):continue
  var finish:int=child.get_meta("finish",3 if child.material_override.emission_enabled else 0)
  if not batches.has(finish):batches[finish]=[]
  batches[finish].append(child)
 for finish in batches:
  var list:Array=batches[finish]
  var models:=MultiMesh.new()
  models.transform_format=MultiMesh.TRANSFORM_3D
  models.use_colors=true
  models.mesh=BoxMesh.new();models.instance_count=list.size()
  for i in list.size():
   var item:MeshInstance3D=list[i]
   var t:=item.transform
   t.basis=t.basis.scaled_local(item.mesh.size)
   models.set_instance_transform(i,t)
   models.set_instance_color(i,item.material_override.albedo_color)
   parent.remove_child(item)
   item.free()
  var node:=MultiMeshInstance3D.new();node.multimesh=models
  node.material_override=styles[finish]
  if OS.has_feature("mobile") or finish==3:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  parent.add_child(node)
  static_pieces+=list.size();batch_count+=1

func _tunnel()->void:
 var base:=Node3D.new();s.root_3d.add_child(base)
 # Elliptical masonry, steel conduits, sleepers and warm maintenance lamps.
 for i in 12:
  var a:=2.*PI*float(i)/12.
  var tile:=_piece(base,Vector3(0,1.08+2.99*cos(a),3.49*sin(a)),Vector3(8.24,.18,2.0),"18242e")
  tile.rotation.x=a
  var arc:=_piece(base,Vector3(-3.92,1.08+2.82*cos(a),3.31*sin(a)),Vector3(.22,.22,1.99),"354650",1)
  arc.rotation.x=a
 for z in [-1.,1.]:
  for h in [.66,.77,1.91]:
   _piece(base,Vector3(0,h,z*2.93),Vector3(8.16,.058,.068),"95775f",1)
  _piece(base,Vector3(0,-.8,z*.79),Vector3(8.12,.15,.12),"909699",1)
  _piece(base,Vector3(0,1.42,z*2.91),Vector3(1.48,.27,.12),"354652",1)
  _piece(base,Vector3(0,1.43,z*2.83),Vector3(1.24,.14,.08),"ffcf81",3)
  _piece(base,Vector3(0,1.09,z*2.94),Vector3(.14,.28,.09),"cd9559",1)
 _batch(base);arch.append(base)
 for i in range(1,15):
  var row:Node3D=base.duplicate()
  arch.append(row);s.root_3d.add_child(row)

# Smooth S-curve, level and tangent to both straight platform approaches.
func _curve(d:float)->float:
 var t:=clampf((d-48.)/(SPAN-96.),0.,1.)
 var wave:=sin(PI*t)
 return 28.*sin(2.*PI*t)*wave*wave

func _vaults(world_x:float)->void:
 var centre:=floori(world_x/8.)
 if vault_index==centre:return
 vault_index=centre
 for i in arch.size():
  var row:=arch[i]
  var x:=8.*(centre+i-7)+4.
  var d:=origin-x
  row.visible=absf(x-platform.position.x)>=18.
  if not row.visible:continue
  var a:=_curve(d-4.);var b:=_curve(d+4.)
  row.position=Vector3(x,Y,Z+(a+b)*.5)
  row.rotation.y=atan2(b-a,8.)
  row.scale.x=Vector2(8.,b-a).length()/8.

func position_train()->void:
 var d:=0.
 if s.moving:
  var progress:float=s.travel/maxf(.1,s.leg_seconds)
  d=SPAN*.5*(1.-cos(PI*progress))
  speed=SPAN*.5*PI*sin(PI*progress)/s.leg_seconds
  if d>=SPAN*.5 and not recycled:
   recycled=true
   platform.position.x=origin-SPAN
   _theme(s.next_stop)
   riders.reset_platform(s)
   vault_index=-10000
  moved=true
 else:
  if moved:
   moved=false;recycled=false
   origin-=SPAN
   platform.position.x=origin
   vault_index=-10000
   if tag!=s.current_stop.id:_theme(s.current_stop)
  d=-s.train.position.x
  speed=0.
 var x:=origin-d
 s.train.position=Vector3(x,Y,Z+_curve(d))
 s.train.rotation.y=atan2(_curve(d+1.)-_curve(d-1.),2.)
 bend=clampf((_curve(d+5.)+_curve(d-5.)-2.*_curve(d))*3.,-1.,1.)
 platform.visible=absf(platform.position.x-x)<74. or not s.moving
 _vaults(x)
 # Outside: advertise the same terminus as the station. Inside: the next
 # stop, even if the express is reversing at the end of the line.
 var target:=str(s.next_stop.get("id",""))
 if not target.is_empty() and (target!=route_cache or direction_cache!=s.direction):
  route_cache=target;direction_cache=s.direction
  var ids:Array=s.line.stop_ids
  var terminal:Dictionary=s.game.transit_network.stop(ids.back() if s.direction>0 else ids.front())
  for panel in destination:
   panel.text=s.next_stop.name if panel.get_meta("next_stop",false) else str(terminal.get("name",s.next_stop.name))

func step(dt:float)->void:
 riders.step(s,dt)
 if not s.boarding:
  s.camera.position.x+=platform.position.x
 else:
  var local:=Vector3(s.pose.x,s.camera.position.y-Y,s.pose.y-Z)
  s.camera.position=s.train.transform*local
  s.camera.rotation.y+=s.train.rotation.y
  s.camera.rotation.z+=bend*.032
 var platform_dist:float=absf(platform.position.x-s.train.position.x)
 var dark:=smoothstep(15.,32.,platform_dist) if s.moving else 0.
 var lamp_phase:=absf(fposmod(s.train.position.x,8.)-4.)
 var pulse:=1.-smoothstep(.2,2.9,lamp_phase)
 cabin.step(s,dark,pulse)
 bounce.light_energy=.18+(1.-dark)*.37+dark*pulse*1.72
 bounce.position.z=1.66 if s.pose.y>Z else -1.66
 bounce.position.x=clampf(s.pose.x,-6.,6.)
 if platform.visible:
  var top:float=3.48 if s.pose.y<4.2 else Y+3.46
  pool.position=Vector3(s.pose.x*.78,top,-1.6 if s.pose.y<4.2 else 22.2)
  pool.visible=s.pose.y<4.2 or s.pose.y>15.8
  var card:=Color("#63ebb8") if s.ticket else Color("#dc6c48")
  gate_light.albedo_color=card;gate_light.emission=card
