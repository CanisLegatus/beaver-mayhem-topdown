extends Node3D
## A deliberately theatrical wildlife-control squad. All flashes and smoke are
## cosmetic / non-harmful; the infestation state owns actual animal movement.
const MODEL_DIR:="res://assets/jobs/guard/raccoon/response/"
const COURIER=preload("res://assets/jobs/guard/supply/courier_rebound.glb")
const MOTION=preload("res://scripts/jobs/guard_courier_motion.gd")
const REPORT=preload("res://assets/audio/jobs/guard/bang.ogg") # CC0 field recording
const THUMP=preload("res://assets/audio/jobs/guard/watch_thunder.ogg") # public-domain field recording
const CLACK=preload("res://assets/audio/jobs/guard/foley/gate_latch.ogg")
const RADIO=[preload("res://assets/audio/jobs/guard/supply/thrashers_nasa_01.ogg"),preload("res://assets/audio/jobs/guard/supply/thrashers_nasa_02.ogg"),preload("res://assets/audio/jobs/guard/supply/thrashers_nasa_03.ogg")]
const SQUELCH=preload("res://assets/audio/jobs/guard/supply/radio_squelch.ogg")
const BOOT=[preload("res://assets/audio/street/step_stone_a.ogg"),preload("res://assets/audio/street/step_stone_c.ogg"),preload("res://assets/audio/street/step_stone_e.ogg")]
const ORIGIN:=Vector3(5.3,.04,-20.56)
const CREW_COUNT:=5
const ESCAPE_MARKS=[Vector3(4.5,.04,-15.6),Vector3(2.4,.04,-14.5),Vector3(5.0,.04,-10.9),Vector3(.4,.04,-16.6),Vector3(-1.0,.04,-15.3)]
# Actor entrance is on the van's driver-door side; no movement through the
# vehicle, fence, cabin wall or dumpsters. These are comedy stage marks only.
const ENTRY=[Vector3(4.66,.04,-21.42),Vector3(3.1,.04,-21.50),Vector3(3.0,.04,-20.10),Vector3(5.12,.04,-19.55),Vector3(5.12,.04,-18.04)]
const START:=0.75
const ARRIVE:=10.2
var table
var van:Node3D
var van_door:Node3D
var cast:Array[Dictionary]=[]
var events:Array[Dictionary]=[]
var players:Array[AudioStreamPlayer3D]=[]
var actor_materials:Dictionary={}
var effects:Array[Dictionary]=[]
var prev:= -99.
var active_due:= -1.
var stage_elapsed:=0.
var gate_owned:=false
var last_gate_node:Node3D
var current_shots:=0
var current_blasts:=0
var current_radios:=0
var last_time:= -1.
var audio_serial:=0
var flash_texture:GradientTexture2D
var smoke_texture:GradientTexture2D
var flash_lamp:OmniLight3D
var beacon_a:OmniLight3D
var beacon_b:OmniLight3D

func setup(owner_table,vehicle:Node3D)->void:
 table=owner_table;van=vehicle;name="WildlifeResponseTheatre"
 if is_instance_valid(van):
  van_door=van.find_child("DriverDoor",true,false) as Node3D
  _mark_van()
 flash_lamp=OmniLight3D.new();flash_lamp.name="ComedyFlashLighting";flash_lamp.light_color=Color("#ffd18e");flash_lamp.omni_range=3.0;flash_lamp.shadow_enabled=false;add_child(flash_lamp);flash_lamp.hide()
 flash_texture=_gradient([Color(1.,.98,.65,1.),Color(1.,.54,.12,.92),Color(1.,.18,.025,0.)])
 smoke_texture=_gradient([Color(.73,.71,.65,.78),Color(.66,.65,.60,.48),Color(.66,.65,.60,0.)])
 for i in CREW_COUNT:_actor(i)
 for i in 7:
  var voice:=AudioStreamPlayer3D.new();voice.name="ResponseFoley%d"%i;voice.unit_size=2.;voice.max_distance=38.;voice.bus=&"SFX";add_child(voice);players.append(voice)
 for i in 12:
  var sprite:=Sprite3D.new();sprite.name="PooledResponseEffect%02d"%i;sprite.texture=smoke_texture;sprite.billboard=BaseMaterial3D.BILLBOARD_ENABLED;sprite.pixel_size=.012;sprite.shaded=false;sprite.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(sprite);sprite.hide()
  effects.append({"sprite":sprite,"at":-100.,"duration":0.,"pos":Vector3.ZERO,"kind":"","i":i})
 events=[{"at":.25,"kind":"radio","actor":0},{"at":5.3,"kind":"clack","actor":1},
  {"at":8.4,"kind":"radio","actor":1},{"at":10.7,"kind":"shot","actor":0},{"at":11.1,"kind":"shot","actor":1},
  {"at":11.7,"kind":"shot","actor":2},{"at":12.5,"kind":"blast","actor":1},
  {"at":13.2,"kind":"shot","actor":0},{"at":13.6,"kind":"shot","actor":2},{"at":13.95,"kind":"shot","actor":3},{"at":14.8,"kind":"radio","actor":4},
  {"at":15.35,"kind":"shot","actor":4},{"at":16.1,"kind":"shot","actor":1},{"at":17.4,"kind":"blast","actor":0},
  {"at":18.1,"kind":"shot","actor":2},{"at":18.65,"kind":"shot","actor":0},{"at":19.2,"kind":"shot","actor":4},{"at":19.75,"kind":"shot","actor":3},{"at":21.0,"kind":"radio","actor":0},
  {"at":26.0,"kind":"clack","actor":2}]

func _mark_van()->void:
 # The repurposed delivery van becomes unmistakably a municipal comedy car.
 for visual:MeshInstance3D in van.find_children("*","MeshInstance3D",true,false):
  for i in visual.mesh.get_surface_count():
   var m:=visual.get_active_material(i) as StandardMaterial3D
   if is_instance_valid(m) and m.resource_name=="Weathered ochre enamel":
    var painted:=m.duplicate() as StandardMaterial3D;painted.albedo_color=Color("#465764");visual.set_surface_override_material(i,painted)
 for side in [-1,1]:
  var nameplate:=Label3D.new();nameplate.name="ResponseVanMarking";nameplate.text="P.E.S.T.\nANIMAL CONTROL";nameplate.font_size=42;nameplate.outline_size=5;nameplate.pixel_size=.0035;nameplate.modulate=Color("#f5cb59");nameplate.position=Vector3(-.26,1.05,float(side)*.785);nameplate.rotation.y=PI if side<0 else 0.;van.add_child(nameplate)
 beacon_a=OmniLight3D.new();beacon_a.name="BlueComicBeacon";beacon_a.light_color=Color("#7aa8ff");beacon_a.omni_range=3.5;van.add_child(beacon_a);beacon_a.position=Vector3(.32,1.62,-.43)
 beacon_b=OmniLight3D.new();beacon_b.name="AmberComicBeacon";beacon_b.light_color=Color("#ffb74c");beacon_b.omni_range=3.5;van.add_child(beacon_b);beacon_b.position=Vector3(.32,1.62,.43)
 for lamp:OmniLight3D in [beacon_a,beacon_b]:lamp.shadow_enabled=false;lamp.light_energy=0.

func _gradient(colors:Array)->GradientTexture2D:
 var map:=GradientTexture2D.new();map.width=96;map.height=96;map.fill=GradientTexture2D.FILL_RADIAL;map.fill_from=Vector2(.5,.5);map.fill_to=Vector2(1.,.5)
 var ramp:=Gradient.new();ramp.offsets=PackedFloat32Array([0.,.40,1.]);ramp.colors=PackedColorArray(colors);map.gradient=ramp;return map

func _authored(name_:String,parent:Node3D)->Node3D:
 var scene:PackedScene=load(MODEL_DIR+name_+".glb")
 var root:=scene.instantiate() as Node3D;parent.add_child(root)
 for node:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 return root

func _prop(parent:Node3D)->Node3D:
 # One authored non-functional cartoon silhouette for a third-person prop.
 var prop:=Node3D.new();prop.name="FictionalResponseCarbineProp";parent.add_child(prop)
 _authored("response-comic-prop",prop)
 var front:=Node3D.new();front.name="CartoonFlashPoint";prop.add_child(front);front.position=Vector3(.435,0.,0.)
 return prop

func _gear(rig:Skeleton3D,bone:String,model:String)->Node3D:
 var at:=BoneAttachment3D.new();at.bone_name=bone;rig.add_child(at)
 return _authored(model,at)

func _actor(i:int)->void:
 var body:=Node3D.new();body.name="WildlifeResponder%02d"%i;add_child(body)
 var skin:=COURIER.instantiate() as Node3D;skin.rotation.y=PI*.5;body.add_child(skin)
 for node:MeshInstance3D in skin.find_children("*","MeshInstance3D",true,false):
  node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if table.low_quality or i>0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
  for j in node.mesh.get_surface_count():
   var m:=node.get_active_material(j) as StandardMaterial3D
   if not is_instance_valid(m):continue
   var n:=m.resource_name
   if n in ["Weathered olive canvas","Khaki cotton twill","Slate reinforced textile","Charcoal ripstop","Reflective faded tape","Faded cream embroidery"]:
    if not actor_materials.has(n):
     var newmat:=m.duplicate() as StandardMaterial3D
     newmat.albedo_color=Color("#e5c347") if "tape" in n or "embroidery" in n else Color("#354450") if "canvas" in n or "twill" in n else Color("#283647")
     # Preserve the authored texture, roughness, seams, silhouette and normals.
     actor_materials[n]=newmat
    node.set_surface_override_material(j,actor_materials[n])
 var rig:=skin.find_children("*","Skeleton3D",true,false).front() as Skeleton3D
 var motion:=MOTION.new();motion.setup(rig)
 var prop:=_prop(rig)
 var helmet:=_gear(rig,"head","response-helmet")
 var vest:=_gear(rig,"chest","response-vest")
 var label:=Label3D.new();label.name="AnimalControlPatch";label.text="P.E.S.T.\n%02d"%(i+1);label.font_size=36;label.outline_size=4;label.pixel_size=.0022;label.modulate=Color("#e9c85d");label.position=Vector3(.244,-.06,0.);label.rotation.y=PI*.5;vest.add_child(label)
 if i>2:skin.scale=Vector3.ONE*(1.025 if i==3 else .96)
 body.hide();cast.append({"body":body,"skin":skin,"rig":rig,"motion":motion,"prop":prop,"helmet":helmet,"vest":vest,"distance":0.,"last_pos":Vector3.ZERO,"pose":"","last_sample":-100.,"roll":0.})

func warm_bodies()->Array[Node3D]:
 var result:Array[Node3D]=[]
 for row:Dictionary in cast:result.append(row.body)
 for fx:Dictionary in effects:result.append(fx.sprite)
 return result

func _path_point(points:Array,elapsed:float,speed:float)->Dictionary:
 var d:=maxf(0.,elapsed)*speed
 var travelled:=0.
 var direction:=Vector3.FORWARD
 for j in range(1,points.size()):
  var a:Vector3=points[j-1];var b:Vector3=points[j];var length:=a.distance_to(b);direction=(b-a).normalized()
  if d<length:return {"pos":a.lerp(b,d/maxf(.001,length)),"dir":direction,"distance":travelled+d,"moving":true}
  d-=length;travelled+=length
 return {"pos":points.back(),"dir":direction,"distance":travelled,"moving":false}

func _route(i:int)->Array:
 var route:Array=ENTRY.duplicate()
 match i:
  0:route.append_array([Vector3(5.1,.04,-16.9),ESCAPE_MARKS[0]])
  1:route.append_array([Vector3(5.1,.04,-16.9),Vector3(3.2,.04,-16.1),ESCAPE_MARKS[1]])
  2:route.append_array([Vector3(5.8,.04,-16.2),Vector3(6.7,.04,-13.6),Vector3(6.2,.04,-11.8),ESCAPE_MARKS[2]])
  3:route.append_array([Vector3(4.15,.04,-17.85),Vector3(2.9,.04,-17.35),ESCAPE_MARKS[3]])
  4:route.append_array([Vector3(3.4,.04,-18.05),Vector3(.75,.04,-17.7),Vector3(-1.2,.04,-17.15),ESCAPE_MARKS[4]])
 return route

func _visual_pose(i:int,t:float,end:float,dt:float)->void:
 var row:Dictionary=cast[i];var body:Node3D=row.body;var motion=row.motion
 var start:=START+float(i)*.92
 if t<start or t>end-1.:body.hide();return
 var route:=_route(i)
 var depart:=maxf(28.,end-15.)
 var reversed:=t>=depart
 var local:=t-start-.55
 if reversed:route.reverse();local=t-depart-float(CREW_COUNT-1-i)*.60
 var p:=_path_point(route,local,1.75 if not reversed else 1.65)
 if reversed and not p.moving and local>0.:body.hide();return
 body.show();body.position=p.pos
 var aim:Vector3=p.dir
 if t<start+.55:motion.dismount(smoothstep(start,start+.55,t))
 elif p.moving and local>0.:
  motion.walk(float(p.distance),.9)
  if not table.low_quality and floori(float(p.distance)/.36)!=floori(float(row.distance)/.36) and t-stage_elapsed<.3:_sound(BOOT[(i+int(p.distance))%3],body.position,-24.)
 else:
  # A comical crouch and staggered head turns, not a tactical behavior model.
  var dip:=0.45+0.38*sin(t*(2.5+.13*i)+i)
  motion.stand(t,.35*sin(t*1.6+i),dip)
  if not reversed:aim=Vector3(-1. if i<3 else 1.,0.,.22 if i!=2 else -.65).normalized()
 var wanted:=atan2(-aim.x,-aim.z)
 body.rotation.y=lerp_angle(body.rotation.y,wanted,1.-exp(-dt*12.)) if row.last_sample>=0. else wanted
 var stunt:=0.
 if i==1 and not reversed and t>=12.05 and t<13.05:stunt=smoothstep(12.05,13.05,t)
 if i==2 and not reversed and t>=17.55 and t<18.42:stunt=smoothstep(17.55,18.42,t)
 # A brief animated whole-body tumble followed by a physical stance; kept
 # above ground and in the clear mark, without gameplay colliders.
 body.rotation.z=TAU*stunt
 if stunt>0.:body.position+=Vector3.UP*.66-body.basis*Vector3.UP*.66
 var prop:Node3D=row.prop
 prop.position=Vector3(.28,.92+.018*sin(t*3.+i),0.)
 prop.rotation.z=-.13 if p.moving else .015
 motion._arm("L",prop.position+Vector3(.18,-.034,-.05))
 var arm_goal:=prop.position+Vector3(-.018,-.042,.05)
 if i==4 and not reversed:
  var radio_bob:=smoothstep(14.1,14.55,t)*(1.-smoothstep(16.1,16.55,t))
  arm_goal=arm_goal.lerp(Vector3(.08,1.27,.14),radio_bob)
 if i==3 and not reversed:
  var theatrical_hello:=smoothstep(15.,15.4,t)*(1.-smoothstep(16.3,16.8,t))
  arm_goal=arm_goal.lerp(Vector3(.17,1.44,.27),theatrical_hello)
 motion._arm("R",arm_goal)
 row.distance=float(p.distance);row.last_sample=t
 row.pose="dismount" if t<start+.55 else "walk" if p.moving else "stunt" if stunt>0. else "stand"

func _sound(stream:AudioStream,p:Vector3,db:float)->void:
 if players.is_empty() or not is_instance_valid(table.sound) or not table.sound._available():return
 var a:AudioStreamPlayer3D=players[audio_serial%players.size()];audio_serial+=1
 a.stop();a.stream=stream;a.position=p;a.bus=table.sound.bed_bus;a.volume_db=db;a.pitch_scale=1.;a.play()

func _fx(kind:String,pos:Vector3,now:float,span:float)->void:
 var slot:Dictionary=effects[0]
 for row:Dictionary in effects:
  if float(row.at)+float(row.duration)<float(slot.at)+float(slot.duration):slot=row
 slot.at=now;slot.duration=span;slot.pos=pos;slot.kind=kind

func _fire(e:Dictionary,t:float)->void:
 var row:Dictionary=cast[int(e.actor)];var p:Vector3=row.body.position
 match e.kind:
  "radio":
   current_radios+=1;_sound(SQUELCH,p,-13.);_sound(RADIO[(current_radios-1)%RADIO.size()],p,-8.)
  "clack":_sound(CLACK,p,-12.)
  "shot":
   current_shots+=1
   var muzzle:Vector3=to_local(row.prop.get_node("CartoonFlashPoint").global_position)
   _fx("flash",muzzle,t,.13);_fx("smoke",muzzle,t,1.25);_sound(REPORT,muzzle,-3.);_sound(CLACK,muzzle,-18.)
  "blast":
   current_blasts+=1
   # Harmless theatrical fog pop from a clear stage mark; just COMEDY VFX.
   var point:=Vector3(1.5 if e.actor==1 else 3.2,.24,-15.2 if e.actor==1 else -12.6)
   _fx("blast",point,t,.45);_fx("smoke",point,t,3.8);_fx("smoke",point+Vector3(.3,0.,.15),t,3.2);_sound(THUMP,point,-3.)

func _sync_fx(t:float)->void:
 flash_lamp.hide()
 for row:Dictionary in effects:
  var node:Sprite3D=row.sprite;var age:=t-float(row.at);var span:=float(row.duration)
  if age<0. or age>=span:node.hide();continue
  var q:=age/span;var kind:String=row.kind
  node.show();node.texture=flash_texture if kind in ["flash","blast"] else smoke_texture
  var scale_v:=lerpf(.18,.02,q) if kind=="flash" else lerpf(.55,1.65,q) if kind=="blast" else lerpf(.34,1.1,q)
  node.scale=Vector3.ONE*scale_v;node.position=row.pos+Vector3(.24*q,.47*q,0.) if kind=="smoke" else row.pos
  node.modulate=Color(1.,1.,1.,1.-smoothstep(.15,1.,q))
  if kind in ["flash","blast"] and age<.19:
   flash_lamp.show();flash_lamp.position=row.pos;flash_lamp.light_energy=(2.0 if kind=="blast" else 1.15)*(1.-age/.19)

func _gate(elapsed:float,end:float)->void:
 var walker=table.head_look.get("walk") if is_instance_valid(table.head_look) else null
 if not is_instance_valid(walker) or not is_instance_valid(walker.gate):return
 var gate:Node3D=walker.gate
 var depart:=maxf(28.,end-15.)
 var wanted:=smoothstep(3.,4.,elapsed)*(1.-smoothstep(12.,13.,elapsed))
 wanted=maxf(wanted,smoothstep(depart+2.,depart+3.,elapsed)*(1.-smoothstep(end-2.,end-1.,elapsed)))
 if wanted>0. and not gate_owned and not walker.gate_open:
  gate_owned=true;last_gate_node=gate
 if gate_owned:
  if walker.gate_opened_for_exit:gate_owned=false;return
  if is_instance_valid(walker.gate_tween) and walker.gate_tween.is_running():walker.gate_tween.kill()
  gate.rotation.y=1.48*wanted
  if wanted<=0.:gate_owned=false

func hide_all()->void:
 for row:Dictionary in cast:row.body.hide()
 for row:Dictionary in effects:row.sprite.hide()
 if gate_owned and is_instance_valid(last_gate_node):last_gate_node.rotation.y=0.
 gate_owned=false
 if is_instance_valid(van_door):van_door.rotation.y=0.
 if is_instance_valid(flash_lamp):flash_lamp.hide()
 if is_instance_valid(beacon_a):beacon_a.light_energy=0.;beacon_b.light_energy=0.

func advance(now:float,state:Dictionary,dt:float)->void:
 var due:=float(state.get("service_due",-1.));var end:=float(state.get("service_end",-1.))
 if due<0. or end<0. or now<due or now>end+1. or table.night.finished:
  hide_all();return
 if due!=active_due:
  active_due=due;prev=-.01;current_shots=0;current_blasts=0;current_radios=0
 var t:=now-due;var end_t:=end-due
 if is_instance_valid(beacon_a):
  beacon_a.light_energy=.75*(.5+.5*cos(t*8.)) if t<end_t else 0.
  beacon_b.light_energy=.75*(.5-.5*cos(t*8.)) if t<end_t else 0.
 for i in cast.size():_visual_pose(i,t,end_t,dt)
 _gate(t,end_t)
 if is_instance_valid(van_door):
  van_door.rotation.y=1.04*smoothstep(.15,.65,t)*(1.-smoothstep(5.65,6.1,t))
  van_door.rotation.y=maxf(van_door.rotation.y,1.04*smoothstep(end_t-13.,end_t-12.,t)*(1.-smoothstep(end_t-1.,end_t,t)))
 # If resuming at a later clock, show current pose but do not replay old SFX.
 if t-prev<=1.:
  for e:Dictionary in events:
   if float(e.at)>prev and float(e.at)<=t:_fire(e,t)
 _sync_fx(t);prev=t;stage_elapsed=t
