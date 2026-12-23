extends RefCounted
## Art and local passenger clearance only. Host owns both the timetable
## and the physical platform. The far host turns by PI, so its platform is
## also at local -Z. No duplicate physics, clocks or passenger simulation.
const FINISH=preload("res://assets/metro_consists/finish.gdshader")
const OSSUARY_SMOKE=preload("res://assets/metro_consists/ossuary_smoke.gdshader")
const OSSUARY_FINISH=preload("res://assets/metro_consists/ossuary.gdshader")
const CONSOLE=preload("res://assets/metro_consists/cab.gd")
const FOLDER:="res://assets/metro_consists/"
const TYPES={"outcast":["oss","ОССУАРИЙ","ffc170"],"beaver":["zap","ЗАПРУДА","ffba63"],"redneck":["kedr","КЕДР","ff8643"],"spacex":["r3","AURORA · GROK","63dafe"]}
const STEP:=16.46
const CENTER:=29.32
const ORGAN_KEYS:=Vector2(2.50,CENTER+1.67)
const ORGAN_RECORDINGS:="res://assets/metro_consists/ossuary_audio/chord_%d.ogg"
const DOOR_X=[-21.46,-16.46,-11.46,-5.,0.,5.,11.46,16.46,21.46]
const HALF_LENGTH:=27.23
# Shared by the two hosts for this visit, never by the city or the map.
# Resolve the current consist first; prepare the others while walking to
# the platform, not in a moving train's ownership transition.
class Depot:
 extends Node
 var loaded:={}
 var requests:={}
 func schedule(prefix:String)->void:
  for part in ["Pioneer","Service","Door","Gangway",""]:
   var path:String=prefix+part+".res"
   if loaded.has(path) or requests.has(path):continue
   if ResourceLoader.load_threaded_request(path)==OK:
    requests[path]=prefix
    set_process(true)
   else:push_error("Cannot request rolling stock: "+path)
 func _process(_dt:float)->void:
  for path in requests.keys():
   var status:=ResourceLoader.load_threaded_get_status(path)
   if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
   if status==ResourceLoader.THREAD_LOAD_LOADED:
    loaded[path]=ResourceLoader.load_threaded_get(path)
   else:push_error("Cannot decode rolling stock: "+path)
   requests.erase(path)
  if requests.is_empty():set_process(false)
 func available(prefix:String)->bool:
  for part in ["Pioneer","Service","Door","Gangway",""]:
   if not loaded.has(prefix+part+".res"):return false
  return true
 func _exit_tree()->void:
  # If closing during initial preparation, balance pending engine requests.
  for path in requests:ResourceLoader.load_threaded_get(path)
  requests.clear()
  loaded.clear()

var depot:Depot
var faction:=""
var host:Node3D
var body:Node3D
var cabs:Array[MeshInstance3D]=[]
var boards:Array[Label3D]=[]
var port:MultiMesh
var signal_mat:=StandardMaterial3D.new()
var console:Control
var display:SubViewport
var side:=-1
var slide:=-1.
var service:=""
var badge:=""
var accent:=Color.WHITE
var pipe_organ:AudioStreamPlayer3D
var organ_chord:=-1
var organ_time_msec:=0

var fleet:=TYPES.duplicate()

func install(parent:Node3D,owner:String,neutral_service:=false)->void:
 host=parent
 if neutral_service and ResourceLoader.exists(FOLDER+"neutralPioneer.res"):
  fleet["neutral"]=["neutral","ПУСТОШЬ","d3ad79"]
 var station:=host.get_parent()
 if station==null:station=host
 if station.has_meta(&"rolling_depot"):
  depot=station.get_meta(&"rolling_depot")
 else:
  depot=Depot.new()
  station.set_meta(&"rolling_depot",depot)
  depot.name="RollingDepot"
  depot.process_mode=Node.PROCESS_MODE_ALWAYS
  station.add_child(depot)
  if fleet.has(owner):depot.schedule(FOLDER+fleet[owner][0])
  for id in TYPES:
   if id!="outcast":depot.schedule(FOLDER+TYPES[id][0])
 sync(owner,0.,"")

func _build(owner:String)->void:
 if is_instance_valid(body):body.free()
 boards.clear();cabs.clear()
 pipe_organ=null;organ_chord=-1;organ_time_msec=0
 side=-1;slide=-1.;service="";faction=owner
 body=Node3D.new();body.name="Consist";host.add_child(body)
 var identity:Array=fleet.get(owner,["","ИЗГОИ" if owner=="outcast" else "ОКРУЖНАЯ","ca986d" if owner=="outcast" else "96b4ca"])
 badge=identity[1];accent=Color(identity[2])
 var mesh:Mesh
 if identity[0]!="":
  var prefix:String=FOLDER+identity[0]
  var paint:=ShaderMaterial.new();paint.shader=OSSUARY_FINISH if owner=="outcast" else FINISH
  paint.set_shader_parameter("atlas",depot.loaded[prefix+".res"])
  if owner in ["beaver","redneck"]:paint.set_shader_parameter("interior_lamplight",.88 if owner=="beaver" else .70)
  if owner=="neutral":paint.set_shader_parameter("cabin_reflection",.56)
  var rear:=paint.duplicate() as ShaderMaterial
  rear.set_shader_parameter("front",false)
  var glass:=StandardMaterial3D.new()
  glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
  glass.vertex_color_use_as_albedo=true;glass.vertex_color_is_srgb=true
  glass.albedo_color=Color(1,1,1,.53);glass.roughness=.15
  var pane:=StandardMaterial3D.new()
  pane.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  pane.albedo_color=accent.darkened(.72)
  var smoke:ShaderMaterial
  if owner=="outcast":
   smoke=ShaderMaterial.new();smoke.shader=OSSUARY_SMOKE
  # Never edit the shared imported data. Each host has its own marker
  # circuit and cab displays; only immutable meshes and atlases are shared.
  var lead:Mesh=depot.loaded[prefix+"Pioneer.res"]
  var center:Mesh=depot.loaded[prefix+"Service.res"]
  var joint:Mesh=depot.loaded[prefix+"Gangway.res"]
  for i in [-1,0,1]:
   var car:=MeshInstance3D.new()
   car.name="Car%d"%(i+2);car.mesh=center if i==0 else lead
   car.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   car.position.x=i*STEP
   if i==1:car.rotation.y=PI
   car.set_surface_override_material(0,rear if i==1 else paint)
   car.set_surface_override_material(1,glass)
   if i!=0:
    car.set_surface_override_material(2,pane);cabs.append(car)
    if smoke!=null and car.mesh.get_surface_count()>3:car.set_surface_override_material(3,smoke)
   body.add_child(car)
   if i==0:
    var rack:=preload("res://scripts/visual/interior_craft.gd").mount(car,"rack_"+owner,Vector3(-2.5,1.73,-2.16))
    var luggage:Dictionary={"beaver":"reed_satchel","redneck":"wares_redneck","spacex":"wares_spacex","outcast":"wares_outcast","neutral":"wares_neutral"}
    preload("res://scripts/visual/interior_craft.gd").mount(rack,luggage[owner],Vector3(-.25,.285,.15),Vector3.ONE*(1.0 if owner=="beaver" else .62))
    var opposite:=preload("res://scripts/visual/interior_craft.gd").mount(car,"rack_"+owner,Vector3(2.5,1.73,2.16),Vector3.ONE,PI)
    preload("res://scripts/visual/interior_craft.gd").mount(opposite,luggage[owner],Vector3(.32,.285,.15),Vector3.ONE*(.93 if owner=="beaver" else .70))
    for mo:Node in opposite.find_children("*","MeshInstance3D",true,false):
     mo.visibility_range_end=15.;mo.visibility_range_end_margin=3.;mo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    # Solid pier between two doors, only drawn at boarding/cabin distance.
    for mo:Node in rack.find_children("*","MeshInstance3D",true,false):
     mo.visibility_range_end=15.;mo.visibility_range_end_margin=3.;mo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   if owner=="neutral" and i==0:
    var fault:=preload("res://scripts/transit/metro_neutral_fault.gd").new()
    fault.name="FaultSparks"
    car.add_child(fault)
  _batch(joint,[Transform3D(Basis.IDENTITY,Vector3(-STEP*.5,0,0)),Transform3D(Basis.IDENTITY,Vector3(STEP*.5,0,0))],paint,"Gangways")
  mesh=depot.loaded[prefix+"Door.res"].duplicate()
  mesh.surface_set_material(0,paint);mesh.surface_set_material(1,glass)
 else:
  mesh=_local_car()
 var leaves:=[]
 var lamps:=[]
 var steps:=[]
 for x in DOOR_X:
  for sign_x in [-1.,1.]:
   var rest:=_door(leaves.size(),0.)
   rest.origin.z=2.343
   leaves.append(rest)
  lamps.append(_box(x,2.242,-2.410,1.52,.047,.06))
  steps.append(_box(x,-.054,-2.69,1.60,.105,.93))
 # One draw group per bank. Only the 18 platform-side leaves move.
 _batch(mesh,leaves,null,"ClosedBank")
 port=_batch(mesh,leaves,null,"PlatformBank")
 port.custom_aabb=AABB(Vector3(-23.32,-.05,-2.52),Vector3(46.64,2.4,.4))
 signal_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 _batch(BoxMesh.new(),lamps,signal_mat,"Signals")
 _batch(BoxMesh.new(),steps,_solid(Color("697379")),"Steps")
 for car in [-1,0,1]:
  _board(Vector3(car*STEP,2.427,-2.475),PI)
  _board(Vector3(car*STEP,2.19,-1.825),0.)

func _batch(mesh:Mesh,poses:Array,mat:Material,label:String)->MultiMesh:
 var mm:=MultiMesh.new()
 mm.transform_format=MultiMesh.TRANSFORM_3D
 mm.mesh=mesh;mm.instance_count=poses.size()
 for i in poses.size():mm.set_instance_transform(i,poses[i])
 var group:=MultiMeshInstance3D.new()
 group.name=label;group.multimesh=mm;group.material_override=mat
 group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 body.add_child(group)
 return mm

func _box(x:float,y:float,z:float,w:float,h:float,d:float)->Transform3D:
 return Transform3D(Basis.from_scale(Vector3(w,h,d)),Vector3(x,y,z))

func _solid(c:Color)->StandardMaterial3D:
 var finish:=StandardMaterial3D.new()
 finish.albedo_color=c;finish.roughness=.63
 return finish

func _local_car()->Mesh:
 # Independent non-faction reserve, not a reskin attributed to another owner.
 var shell:=[]
 var trim:=[]
 for mark in [-STEP,0.,STEP]:
  shell.append(_box(mark,-.06,0.,15.98,.12,4.49))
  shell.append(_box(mark,2.61,0.,15.98,.18,4.58))
  for s in [-1.,1.]:
   shell.append(_box(mark,2.39,2.23*s,15.98,.37,.13))
   trim.append(_box(mark,2.488,2.31*s,15.98,.095,.06))
   for post in [-6.953,-2.5,2.5,6.953]:
    var width:=2.094 if absf(post)>5. else 3.19
    shell.append(_box(mark+post,.50,2.23*s,width,1.,.13))
    shell.append(_box(mark+post,2.03,2.23*s,width,.44,.13))
    shell.append(_box(mark+post,1.39,2.23*s,.08,.84,.13))
    trim.append(_box(mark+post,.39,1.795*s,width-.56,.23,.58))
 for s in [-1.,1.]:
  shell.append(_box(s*25.49,1.2,0.,.16,2.48,4.48))
  shell.append(_box(s*24.96,-.06,0.,1.03,.12,4.49))
  shell.append(_box(s*24.96,2.61,0.,1.03,.18,4.58))
  shell.append(_box(s*8.23,-.06,0.,.64,.12,1.63))
  for edge in [-1.,1.]:
   shell.append(_box(s*24.96,1.23,2.23*edge,1.03,2.5,.13))
   shell.append(_box(s*8.23,1.15,edge*.90,.7,2.3,.145))
   for sign_x in [-1.,1.]:
    shell.append(_box(s*8.23+sign_x*.26,1.15,edge*1.562,.13,2.3,1.385))
 _batch(BoxMesh.new(),shell,_solid(Color("506470")),"Municipal")
 _batch(BoxMesh.new(),trim,_solid(accent),"Livery")
 var door:=BoxMesh.new()
 door.size=Vector3(.87,2.20,.10);door.material=_solid(accent.darkened(.22))
 return door

func _board(at:Vector3,angle:float)->void:
 var label:=Label3D.new()
 label.font_size=29;label.outline_size=6;label.pixel_size=.00345
 label.position=at;label.rotation.y=angle;label.modulate=accent
 label.double_sided=false;label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 body.add_child(label);boards.append(label)

func _door(i:int,amount:float)->Transform3D:
 var sign_x:float=-1. if i%2==0 else 1.
 var shift:=.881*amount*amount*(3.-2.*amount)
 if not fleet.has(faction):shift+=.435
 return Transform3D(Basis(Vector3.UP,PI if sign_x<0. else 0.),Vector3(DOOR_X[i>>1]+sign_x*shift,0. if fleet.has(faction) else 1.1,-2.343))

func sync(owner:String,amount:float,route_text:String,observer_x:float=999.)->void:
 if not is_instance_valid(host):return
 if faction!=owner or not is_instance_valid(body):
  # Out-of-view before boarding: never stall the movement loop resolving
  # resources, and never offer the previous owner's shell as the new one.
  if fleet.has(owner) and not depot.available(FOLDER+fleet[owner][0]):
   depot.schedule(FOLDER+fleet[owner][0])
   if is_instance_valid(body):body.hide()
   return
  _build(owner)
 elif not body.visible:body.show()
 var change:=not is_equal_approx(slide,amount)
 if change:
  slide=clampf(amount,0.,1.)
  for i in port.instance_count:port.set_instance_transform(i,_door(i,slide))
  signal_mat.albedo_color=Color("47ffac") if slide>.98 else Color("ffa743") if slide>.01 else Color("cd5743")
 if service!=route_text or boards[0].text.is_empty():
  service=route_text
  for board in boards:board.text=badge+"  ·  "+service.left(34)
 var wanted:=-1
 if not cabs.is_empty() and absf(observer_x)>15. and absf(observer_x)<26.:wanted=int(observer_x>0.)
 if wanted!=side:_select_panel(wanted)
 if side!=-1:console.show_status(badge,service,"ОТКРЫТЫ" if slide>.98 else "ДВИЖЕНИЕ" if slide>.01 else "ЗАКРЫТЫ",accent,side==0)

func can_play_organ(p:Vector2)->bool:
 # Middle car only, inside. This is the side bay beside the keyboard,
 # never a platform, door threshold, or either inter-car junction.
 return faction=="outcast" and is_instance_valid(body) and body.visible and absf(p.x-ORGAN_KEYS.x)<.94 and p.y>=CENTER+.22 and p.distance_to(ORGAN_KEYS)<1.50

func play_organ(p:Vector2,muted:bool)->bool:
 if not can_play_organ(p):return false
 var now:=Time.get_ticks_msec()
 if muted or now<organ_time_msec:return false
 if not is_instance_valid(pipe_organ):
  pipe_organ=AudioStreamPlayer3D.new()
  pipe_organ.name="OssuaryOrgan"
  pipe_organ.position=Vector3(ORGAN_KEYS.x,1.43,ORGAN_KEYS.y-CENTER)
  pipe_organ.bus=&"SFX" if AudioServer.get_bus_index(&"SFX")>=0 else &"Master"
  pipe_organ.unit_size=2.8
  pipe_organ.max_distance=12.
  pipe_organ.max_polyphony=1
  pipe_organ.volume_db=-5.0
  body.add_child(pipe_organ)
 if pipe_organ.playing and pipe_organ.get_playback_position()<.9:return false
 var next:=(organ_chord+1)%4
 var cue:=load(ORGAN_RECORDINGS%next) as AudioStreamOggVorbis
 if cue==null:return false
 pipe_organ.stream=cue
 pipe_organ.play()
 organ_chord=next;organ_time_msec=now+940
 return true

func mute_organ(muted:bool)->void:
 if muted and is_instance_valid(pipe_organ) and pipe_organ.playing:pipe_organ.stop()

func _select_panel(wanted:int)->void:
 if side!=-1:
  cabs[side].set_surface_override_material(2,cabs[1-side].get_surface_override_material(2))
 side=wanted
 if side==-1:return
 if not is_instance_valid(display):
  display=SubViewport.new();display.disable_3d=true
  display.size=Vector2i(770,200);display.render_target_update_mode=SubViewport.UPDATE_ONCE
  body.add_child(display)
  console=CONSOLE.new();display.add_child(console)
 var mat:=StandardMaterial3D.new()
 mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mat.albedo_texture=display.get_texture()
 cabs[side].set_surface_override_material(2,mat)

static func at_door(x:float)->bool:
 for mark in DOOR_X:
  # Leave 1 cm before the projected edge of the over-rail footbridge.
  var clearance:=.62 if absf(mark)==11.46 else .65
  if absf(x-mark)<clearance:return true
 return false

static func clear(p:Vector2)->bool:
 var local:=p.y-CENTER
 var z:=absf(local)
 var x:=absf(p.x)
 if x>STEP+8.79 or z>1.963:return false
 if x>STEP+6.85:
  if x<=STEP+7.125:return z<.646
  return z<1.26
 if absf(x-STEP*.5)<=.53:return z<.57
 var cx:=absf(x-STEP*roundf(x/STEP))
 if z>1.16 and (absf(cx-2.5)<1.45 or absf(cx-6.59)<.798):return false
 if local< -1.64:return at_door(p.x)
 return true
