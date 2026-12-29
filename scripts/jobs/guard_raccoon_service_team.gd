extends Node3D
## A deliberately theatrical wildlife-control squad. All flashes and smoke are
## cosmetic / non-harmful; the infestation state owns actual animal movement.
const MODEL_DIR:="res://assets/jobs/guard/raccoon/response/"
const COURIER=preload("res://assets/jobs/guard/supply/courier_rebound.glb")
const MOTION=preload("res://scripts/jobs/guard_courier_motion.gd")
const RigidBatches=preload("res://scripts/jobs/guard_rigid_batches.gd")
const AUDIO_DIR="res://assets/audio/jobs/guard/raccoon/response/"
const REPORT=[preload(AUDIO_DIR+"shot_near.ogg"),preload(AUDIO_DIR+"shot_far.ogg")]
const BURST=[preload(AUDIO_DIR+"burst_film.ogg"),preload(AUDIO_DIR+"burst_range.ogg")]
const THUMP=preload(AUDIO_DIR+"flash_report.ogg")
const METAL=preload(AUDIO_DIR+"metal_clang.ogg")
const WOOD=preload(AUDIO_DIR+"wood_crack.ogg")
const WHOOSH=preload(AUDIO_DIR+"whip_whoosh.ogg")
const RICOCHET=preload(AUDIO_DIR+"ricochet_field.ogg")
const SHOUTS=[preload(AUDIO_DIR+"shout_call_for_backup.ogg"),preload(AUDIO_DIR+"shout_get_down.ogg"),preload(AUDIO_DIR+"shout_everywhere.ogg"),preload(AUDIO_DIR+"shout_fire_in_hole.ogg"),preload(AUDIO_DIR+"shout_help.ogg"),preload(AUDIO_DIR+"shout_to_war.ogg"),preload(AUDIO_DIR+"shout_whoo.ogg")]
# Visual cue annotations of the *recorded audio clips only*, in clip seconds.
# Generic audiovisual editing markers: not a firing-rate or weapon model.
const REPORT_CUES=[[.081],[.590]]
const BURST_CUES=[[.056,.186,.281,.385,.470,.565,.655,.740,.830,.910,.995,1.070,1.160,1.245,1.335,1.420,1.505,1.590,1.675,1.755,1.835],[.006,.086,.216,.710]]
const BLAST_CUES=[.010]
const CLACK=preload("res://assets/audio/jobs/guard/foley/gate_latch.ogg")
const RADIO=[preload("res://assets/audio/jobs/guard/supply/thrashers_nasa_01.ogg"),preload("res://assets/audio/jobs/guard/supply/thrashers_nasa_02.ogg"),preload("res://assets/audio/jobs/guard/supply/thrashers_nasa_03.ogg")]
const SQUELCH=preload("res://assets/audio/jobs/guard/supply/radio_squelch.ogg")
const INDOOR_BOOT=[preload("res://assets/audio/jobs/guard/foley/step_wood_2.ogg"),preload("res://assets/audio/jobs/guard/foley/step_wood_5.ogg")]
const BOOT=[preload("res://assets/audio/street/step_stone_a.ogg"),preload("res://assets/audio/street/step_stone_c.ogg"),preload("res://assets/audio/street/step_stone_e.ogg")]
const ORIGIN:=Vector3(5.3,.04,-20.56)
const CREW_COUNT:=5
# Five disjoint physical stage lanes on the paved yard. These are theatrical
# animation loops; no targets, cover selection, pursuit or weapon simulation.
const ESCAPE_MARKS=[Vector3(4.6,.04,-16.05),Vector3(.9,.04,-13.30),Vector3(4.6,.04,-11.55),Vector3(-.8,.04,-16.15),Vector3(-4.85,.04,-16.05)]
const STAGE_AXES=[Vector3.RIGHT,Vector3.BACK,Vector3.RIGHT,Vector3.RIGHT,Vector3.RIGHT]
const STAGE_DEPTH=[Vector3.FORWARD,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD,Vector3.FORWARD]
const STAGE_SPAN=[1.40,1.10,1.55,1.12,1.10]
const STAGE_PERIOD=[4.3,4.1,4.5,4.4,4.0]
const STAGE_OFFSET=[.45,1.8,2.7,.95,3.8]
# Actor entrance is on the van's driver-door side; no movement through the
# vehicle, fence, cabin wall or dumpsters. These are comedy stage marks only.
const ENTRY=[Vector3(4.66,.04,-21.42),Vector3(3.1,.04,-21.50),Vector3(3.0,.04,-20.10),Vector3(5.12,.04,-19.55),Vector3(5.12,.04,-18.04),Vector3(5.12,.04,-17.35)]
const START:=0.75
const BILL_SPEED:=1.6
const BILL_ENTRY=[Vector3(-1.97,.04,-4.88),Vector3(-1.97,.04,-4.19),Vector3(-1.41,.04,-3.82),Vector3(-1.35,.04,-3.66)]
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
var audio_by_type:Dictionary={}
var burst_serial:=0
var current_shouts:=0
var current_pulses:=0
var queued_pulses:Array[Dictionary]=[]
var recent_pulse:Array[float]=[-100.,-100.,-100.,-100.,-100.]
var max_pulse_lag:=0.
var planned_pulses:=0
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
 for i in 15:
  var voice:=AudioStreamPlayer3D.new();voice.name="ResponseFoley%d"%i;voice.unit_size=5.0 if i>=13 else 3.0;voice.max_distance=38.;voice.bus=&"SFX";add_child(voice);players.append(voice)
 for i in 12:
  var sprite:=Sprite3D.new();sprite.name="PooledResponseEffect%02d"%i;sprite.texture=smoke_texture;sprite.billboard=BaseMaterial3D.BILLBOARD_ENABLED;sprite.pixel_size=.012;sprite.shaded=false;sprite.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(sprite);sprite.hide()
  effects.append({"sprite":sprite,"at":-100.,"duration":0.,"pos":Vector3.ZERO,"kind":"","i":i})
 events=[{"at":.25,"kind":"radio","actor":0},{"at":5.3,"kind":"clack","actor":1},
  {"at":8.4,"kind":"radio","actor":1},{"at":9.25,"kind":"shot","actor":0},{"at":10.15,"kind":"burst","actor":3},
  {"at":10.7,"kind":"shot","actor":0},{"at":11.1,"kind":"shot","actor":1},
  {"at":11.7,"kind":"shot","actor":2},{"at":12.15,"kind":"shout","actor":1},{"at":12.5,"kind":"blast","actor":1},
  {"at":13.2,"kind":"shot","actor":0},{"at":13.6,"kind":"shot","actor":2},{"at":13.95,"kind":"burst","actor":3},
  {"at":14.8,"kind":"radio","actor":4},{"at":15.35,"kind":"shot","actor":4},{"at":16.1,"kind":"burst","actor":1},
  {"at":17.4,"kind":"blast","actor":0},{"at":18.1,"kind":"shot","actor":2},{"at":18.65,"kind":"shot","actor":0},
  {"at":19.2,"kind":"shot","actor":4},{"at":19.75,"kind":"burst","actor":3},{"at":21.0,"kind":"radio","actor":0},
  {"at":22.4,"kind":"burst","actor":1},{"at":23.0,"kind":"shout","actor":4,"optional":1},{"at":23.85,"kind":"shot","actor":4},{"at":25.05,"kind":"blast","actor":0},
  {"at":26.0,"kind":"clack","actor":2},{"at":26.65,"kind":"burst","actor":2},{"at":28.2,"kind":"shot","actor":3},
  {"at":29.5,"kind":"radio","actor":1},{"at":30.9,"kind":"shot","actor":0},{"at":32.1,"kind":"burst","actor":4},
  {"at":34.15,"kind":"shot","actor":2},{"at":35.5,"kind":"blast","actor":1},{"at":36.85,"kind":"burst","actor":3},
  {"at":38.2,"kind":"radio","actor":4},{"at":40.25,"kind":"shot","actor":0},{"at":41.5,"kind":"burst","actor":2},
  {"at":43.2,"kind":"shot","actor":4},{"at":45.4,"kind":"radio","actor":0}]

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
 # Only rigid costume trim under the existing bone attachments.
 if name_ in ["response-helmet","response-vest"]:RigidBatches.install(root,RigidBatches.COSTUME_NAMES)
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
 var route:=_route(i);var returning:=route.duplicate();returning.reverse()
 body.hide();cast.append({"body":body,"skin":skin,"rig":rig,"motion":motion,"prop":prop,"helmet":helmet,"vest":vest,"distance":0.,"last_pos":Vector3.ZERO,"pose":"","last_sample":-100.,"roll":0.,"route":route,"return_route":returning,"route_length":_route_length(route),"panic_depart":-INF,"ground_pos":Vector3.ZERO,"speed":0.,"roll_angle":0.,"yaw":0.})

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

func _route_length(route:Array)->float:
 var n:=0.
 for j in range(1,route.size()):n+=route[j-1].distance_to(route[j])
 return n

func _route(i:int)->Array:
 var route:Array=ENTRY.duplicate()
 match i:
  0:route.append_array([Vector3(5.1,.04,-16.9),ESCAPE_MARKS[0]])
  1:route.append_array([Vector3(4.6,.04,-16.9),Vector3(1.75,.04,-16.25),Vector3(1.65,.04,-14.5),ESCAPE_MARKS[1]])
  # The clear middle aisle avoids the two bulky dumpsters. This is simply
  # the shortest unobstructed way to the foreground comedy stage mark.
  2:route.append_array([Vector3(4.6,.04,-17.2),Vector3(2.0,.04,-15.85),Vector3(1.9,.04,-12.1),Vector3(3.2,.04,-11.6),ESCAPE_MARKS[2]])
  3:route.append_array([Vector3(4.15,.04,-17.35),Vector3(2.9,.04,-17.1),ESCAPE_MARKS[3]])
  4:route.append_array([Vector3(3.4,.04,-17.35),Vector3(.75,.04,-17.05),Vector3(-2.2,.04,-16.55),ESCAPE_MARKS[4]])
 return route

func _stage_position(i:int,age:float,duration:float)->Vector3:
 var visibility:=smoothstep(0.,.70,age)*(1.-smoothstep(maxf(0.,duration-1.6),duration,age))
 var q:float=fposmod(age+STAGE_OFFSET[i],STAGE_PERIOD[i])/STAGE_PERIOD[i]
 var lateral:Vector3=STAGE_AXES[i]*(STAGE_SPAN[i]*sin(q*TAU))
 var depth:Vector3=STAGE_DEPTH[i]*(.38*(1.-cos(q*TAU))*.5)
 return ESCAPE_MARKS[i]+(lateral+depth)*visibility

func _stage_sample(i:int,age:float,duration:float)->Dictionary:
 var p:=_stage_position(i,age,duration)
 var a:=_stage_position(i,maxf(0.,age-.02),duration)
 var b:=_stage_position(i,minf(duration,age+.02),duration)
 var dynamic:=((b-a)/.04)
 var q:float=fposmod(age+STAGE_OFFSET[i],STAGE_PERIOD[i])/STAGE_PERIOD[i]
 var loop_start:float=age-q*STAGE_PERIOD[i]
 var phase:=0.
 # Only a complete tumble is allowed, so neither enter nor exit interpolation
 # can cut off the rotation. Each cycle has an individual rhythm and phase.
 if (floori((age+STAGE_OFFSET[i])/float(STAGE_PERIOD[i]))+i)%2==0 and loop_start+.375*STAGE_PERIOD[i]>.7 and loop_start+.625*STAGE_PERIOD[i]<duration-1.6 and q>=.375 and q<.625:
  phase=(q-.375)/.25
 var aim:=dynamic.normalized() if dynamic.length_squared()>.004 else Vector3(-1.,0.,.28).normalized()
 return {"pos":p,"dir":aim,"speed":dynamic.length(),"phase":phase}

func _pop_pose(i:int,t:float)->float:
 # A brief cartoon wince tied to presentation cues, not a ballistic recoil.
 var since:=t-recent_pulse[i]
 return exp(-since*17.) if since>=0. and since<.18 else 0.

func _tuck_pose(motion,phase:float)->void:
 # Pull knees and snout toward the body during the moving somersault; use
 # the same anatomical foot/leg pivots as the existing courier animations.
 var tuck:=sin(PI*phase)
 var d:=Vector3(.055*tuck,-.18*tuck,0.)
 motion._body(d,-.46*tuck,.11*tuck,.27*tuck)
 for side in ["L","R"]:
  var ankle:Vector3=motion._at("foot_"+side)+Vector3(.09*tuck,.24*tuck,0.)
  motion._leg(side,motion._at("thigh_"+side)+d,ankle,-.33*tuck)

func _panic_return(i:int,depart:float,arrival:float,start:float,arrival_speed:float)->Array:
 var route:Array=cast[i].route
 var result:Array=[]
 if depart>=arrival:
  result.append(_stage_position(i,depart-arrival,48.-arrival))
  result.append(ESCAPE_MARKS[i])
  for j in range(route.size()-2,-1,-1):result.append(route[j])
 else:
  var point:=_path_point(route,depart-start-.55,arrival_speed)
  result.append(point.pos)
  var distance:=float(point.distance)
  for j in range(1,route.size()):
   var length:float=route[j-1].distance_to(route[j])
   if distance<=length:
    for k in range(j-1,-1,-1):result.append(route[k])
    break
   distance-=length
 return result

func _visual_pose(i:int,t:float,end:float,dt:float,retreat:=-1.)->void:
 var row:Dictionary=cast[i];var body:Node3D=row.body;var motion=row.motion
 var start:=START+float(i)*.78
 if t<start or t>end-1.:body.hide();return
 var failed:=retreat>=0.
 var depart:=retreat if failed else maxf(28.,end-15.)
 var arrival_speed:=2.04+.095*float(i)
 var arrival:=start+.55+float(row.route_length)/arrival_speed
 var reversed:=t>=depart
 var local:=t-start-.55
 var p:Dictionary
 var theatre:=t>=arrival and not reversed
 var roll_phase:=0.;var speed:=0.;var ground:Vector3
 if reversed:
  if failed:
   # All five actors run back along the already measured arrival routes,
   # starting from the actual pose reached at defeat, not a teleported mark.
   local=t-depart-float(i)*.12
   # Departure time is fixed for this event and route/crew identity is immutable.
   if row.panic_depart!=depart:
    row.panic_depart=depart
    row.panic_path=_panic_return(i,depart,arrival,start,arrival_speed)
   var run_speed:=3.30+.16*float(i)
   p=_path_point(row.panic_path,local,run_speed)
   if not p.moving and local>0.:body.hide();return
   speed=run_speed if local>0. else 0.
  else:
   local=t-depart-float(CREW_COUNT-1-i)*.60
   p=_path_point(row.return_route,local,2.05+.075*float(i))
   if not p.moving and local>0.:body.hide();return
   speed=2.05+.075*float(i) if local>0. else 0.
 elif theatre:
  p=_stage_sample(i,t-arrival,(48. if failed else depart)-arrival)
  roll_phase=p.phase;speed=p.speed
 else:
  p=_path_point(row.route,local,arrival_speed)
  speed=arrival_speed if local>0. and p.moving else 0.
 ground=p.pos
 body.show()
 var aim:Vector3=p.dir
 # Accumulated physical distance drives the legs and contact cadence; not
 # wall-time shuffled steps. On fast-forward/reset do not bridge the gap.
 var sequential:=t>=float(row.last_sample) and t-float(row.last_sample)<=.35
 var delta_dist:=ground.distance_to(row.ground_pos) if sequential else 0.
 var distance:float=float(row.distance)+delta_dist
 var pop:=_pop_pose(i,t)
 var panicking:=failed and reversed
 row.helmet.visible=not (panicking and i in [1,3,4])
 row.prop.visible=not panicking
 if t<start+.55:motion.dismount(smoothstep(start,start+.55,t))
 elif roll_phase>0.:
  _tuck_pose(motion,roll_phase)
 elif speed>.12:
  motion.walk(distance,clampf(speed/1.45,.38,1.),1.,.74 if panicking else .34*pop)
  if not table.low_quality and floori(distance/.36)!=floori(float(row.distance)/.36) and t-stage_elapsed<.3:
   _sound(BOOT[(i+int(distance))%3],ground,-24.)
 else:
  motion.stand(t,.35*sin(t*1.6+i),.35+.3*sin(t*(2.5+.13*i)+i)+.15*pop)
 var yaw:float=row.yaw
 var wanted:=atan2(-aim.x,-aim.z)
 yaw=lerp_angle(yaw,wanted,1.-exp(-dt*(18. if roll_phase>0. else 10.))) if sequential else wanted
 var roll_angle:=TAU*smoothstep(0.,1.,roll_phase) if roll_phase>0. else 0.
 var lean:=clampf(speed/2.5,0.,1.)*.10*sin(t*7.+i)*(1.-float(roll_phase>0.))
 # The old tumble spun on one point. Here the floor projection keeps racing
 # along the ellipse throughout the whole tuck/roll, with lift, a rounded
 # center pivot and damped landing. No physical weapon entities are involved.
 body.rotation=Vector3(roll_angle,yaw,lean)
 var pivot:=Vector3.UP*.78
 var lift:=.16*sin(PI*roll_phase) if roll_phase>0. else .03*absf(sin(distance*TAU/.72))*clampf(speed/2.,0.,1.)
 body.position=ground+pivot-body.basis*pivot+Vector3.UP*lift
 if sequential and float(row.roll)<.78 and roll_phase>=.78:
  _fx("dust",ground+Vector3.UP*.08,t,.75)
 var prop:Node3D=row.prop
 var tuck:=sin(PI*roll_phase)
 prop.position=Vector3(.28-.12*tuck-.07*pop,.92-.17*tuck+.018*sin(t*5.+i),0.)
 prop.rotation.z=-.13*clampf(speed,0.,1.)+.18*pop+.30*tuck
 motion._arm("L",prop.position+Vector3(.18,-.034,-.05))
 var arm_goal:=prop.position+Vector3(-.018,-.042,.05)
 if not reversed and roll_phase<=0.:
  var gesture:=.0
  if i==4:gesture=smoothstep(14.1,14.55,t)*(1.-smoothstep(16.1,16.55,t))
  elif i==3:gesture=smoothstep(15.,15.4,t)*(1.-smoothstep(16.3,16.8,t))
  arm_goal=arm_goal.lerp(Vector3(.11,1.32,.19),gesture*(1.-pop))
 if panicking:
  var arms:=sin(distance*TAU/.72)
  motion._arm("L",Vector3(.32+.12*arms,1.30+.16*arms,-.19))
  arm_goal=Vector3(.23-.18*arms,1.26-.16*arms,.23)
 motion._arm("R",arm_goal)
 row.distance=distance;row.last_sample=t;row.ground_pos=ground;row.roll=roll_phase;row.roll_angle=roll_angle;row.speed=speed;row.yaw=yaw
 row.pose="dismount" if t<start+.55 else "panic" if panicking else "stunt" if roll_phase>0. else "walk" if speed>.12 else "stand"

func _sound(stream:AudioStream,p:Vector3,db:float,kind:="foley")->void:
 if players.is_empty() or not is_instance_valid(table.sound) or not table.sound._available():return
 # Independent bounded banks: footsteps must never cut the report/flash or radio.
 var start:=0;var count:=3
 if kind=="report":start=3;count=5
 elif kind=="radio":start=8;count=2
 elif kind=="accent":start=10;count=3
 elif kind=="shout":start=13;count=2
 var pick:=start
 for i in range(start,start+count):
  if not players[i].playing:pick=i;break
  if players[i].get_playback_position()>players[pick].get_playback_position():pick=i
 var a:AudioStreamPlayer3D=players[pick];audio_serial+=1
 audio_by_type[kind]=int(audio_by_type.get(kind,0))+1
 a.stop();a.stream=stream;a.position=p;a.bus=table.sound.bed_bus;a.volume_db=db;a.pitch_scale=1.;a.play()

func _fx(kind:String,pos:Vector3,now:float,span:float)->void:
 var slot:Dictionary=effects[0]
 for row:Dictionary in effects:
  if float(row.at)+float(row.duration)<float(slot.at)+float(slot.duration):slot=row
 slot.at=now;slot.duration=span;slot.pos=pos;slot.kind=kind

func _queue_recorded_cues(actor:int,t:float,marks:Array,kind:String,point:Vector3)->void:
 for marker in marks:
  queued_pulses.append({"at":t+float(marker),"actor":actor,"kind":kind,"point":point,"first":marker==marks[0]})
  planned_pulses+=1

func _sync_recorded_cues(t:float)->void:
 # The audio clip starts once. Its individual visual annotations then follow
 # its presentation clock; use the live animated prop point on every cue.
 # No catch-up flashes when the game clock jumps past a whole event.
 var pending:Array[Dictionary]=[]
 for cue in queued_pulses:
  var at:float=cue.at
  if at>t:pending.append(cue);continue
  if t-at>.30:continue
  var actor:int=cue.actor;var row:Dictionary=cast[actor]
  current_pulses+=1;max_pulse_lag=maxf(max_pulse_lag,t-at)
  if cue.kind=="blast":
   var point:Vector3=cue.point
   _fx("blast",point,t,.45);_fx("smoke",point,t,3.8);_fx("smoke",point+Vector3(.3,0.,.15),t,3.2)
  else:
   recent_pulse[actor]=at
   var point:Vector3=to_local(row.prop.get_node("CartoonFlashPoint").global_position)
   _fx("flash",point,t,.064)
   if cue.first:_fx("smoke",point,t,1.45)
 queued_pulses=pending

func _fire(e:Dictionary,t:float)->void:
 var row:Dictionary=cast[int(e.actor)];var p:Vector3=row.body.position
 match e.kind:
  "radio":
   current_radios+=1;_sound(SQUELCH,p,-12.,"radio");_sound(RADIO[(current_radios-1)%RADIO.size()],p,-6.,"radio")
  "clack":_sound(CLACK,p,-12.)
  "shout":
   # One or two rare, human-recorded comedy interjections per incident.
   if int(e.get("optional",0))==0 or posmod(int(table.night.seed),3)==0:
    var index:int=posmod(int(table.night.seed),4) if current_shouts==0 else posmod(int(table.night.seed)+current_shouts,SHOUTS.size())
    _sound(SHOUTS[index],p+Vector3.UP*.8,-1.,"shout");current_shouts+=1
  "shot","burst":
   current_shots+=1
   var muzzle:Vector3=to_local(row.prop.get_node("CartoonFlashPoint").global_position)
   if e.kind=="burst":
    var variant:=burst_serial%BURST.size()
    _sound(BURST[variant],muzzle,-4.,"report");burst_serial+=1
    _queue_recorded_cues(int(e.actor),t,BURST_CUES[variant],"flash",muzzle)
   else:
    var variant:=current_shots%REPORT.size()
    _sound(REPORT[variant],muzzle,-4.,"report")
    _queue_recorded_cues(int(e.actor),t,REPORT_CUES[variant],"flash",muzzle)
   # These are inert soundstage marks, not collision/trajectory/target logic.
   # Foley recordings are used to suggest a clattering bin, wood and passing noise.
   match current_shots%4:
    0:_sound(METAL,Vector3(2.4,.65,-14.3),-5.,"accent");_fx("dust",Vector3(2.4,.65,-14.3),t,.7)
    1:_sound(WOOD,Vector3(-1.1,.38,-15.8),-5.,"accent");_fx("dust",Vector3(-1.1,.38,-15.8),t,.7)
    2:_sound(WHOOSH,Vector3(.2,.8,-10.7),-5.,"accent")
    3:_sound(RICOCHET,Vector3(3.2,.35,-11.5),-9.,"accent")
   _sound(CLACK,muzzle,-20.)
  "blast":
   current_blasts+=1
   # Harmless theatrical fog pop from a clear stage mark; just COMEDY VFX.
   var point:=Vector3(1.5 if e.actor==1 else 3.2,.24,-15.2 if e.actor==1 else -12.6)
   _sound(THUMP,point,0.,"report");_queue_recorded_cues(int(e.actor),t,BLAST_CUES,"blast",point);_sound(METAL,point,-9.,"accent")

func _sync_fx(t:float)->void:
 # Determine the final light once. Hiding then showing the same light
 # on every frame invalidated visibility even when the light remained live.
 var lit:=false;var light_at:=Vector3.ZERO;var energy:=0.
 for row:Dictionary in effects:
  var node:Sprite3D=row.sprite;var age:=t-float(row.at);var span:=float(row.duration)
  if age<0. or age>=span:node.hide();continue
  var q:=age/span;var kind:String=row.kind
  if not node.visible:node.show()
  var texture:=flash_texture if kind in ["flash","blast"] else smoke_texture
  if node.texture!=texture:node.texture=texture
  var scale_v:=lerpf(.28,.025,q) if kind=="flash" else lerpf(.55,1.65,q) if kind=="blast" else lerpf(.28,.86,q) if kind=="dust" else lerpf(.34,1.15,q)
  node.scale=Vector3.ONE*scale_v;node.position=row.pos+Vector3(.24*q,.47*q,0.) if kind=="smoke" else row.pos+Vector3(.05*q,.15*q,0.) if kind=="dust" else row.pos
  node.modulate=Color(.82,.76,.63,1.-smoothstep(.05,1.,q)) if kind=="dust" else Color(1.,1.,1.,1.-smoothstep(.15,1.,q))
  if kind in ["flash","blast"] and age<minf(span,.19):
   # Same final light as the old traversal (last eligible slot wins).
   lit=true;light_at=row.pos;energy=(2.0 if kind=="blast" else 1.15)*(1.-age/minf(span,.19))
 if lit:
  flash_lamp.position=light_at;flash_lamp.light_energy=energy
 if flash_lamp.visible!=lit:flash_lamp.visible=lit

func _gate(elapsed:float,end:float,retreat:=-1.)->void:
 var walker=table.head_look.get("walk") if is_instance_valid(table.head_look) else null
 if not is_instance_valid(walker) or not is_instance_valid(walker.gate):return
 var gate:Node3D=walker.gate
 var depart:=retreat-2. if retreat>=0. else maxf(28.,end-15.)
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
 queued_pulses.clear()
 for voice in players:
  if voice.playing:voice.stop()
 for row:Dictionary in cast:row.body.hide()
 for row:Dictionary in effects:row.sprite.hide()
 if gate_owned and is_instance_valid(last_gate_node):last_gate_node.rotation.y=0.
 gate_owned=false
 if is_instance_valid(van_door):van_door.rotation.y=0.
 if is_instance_valid(flash_lamp):flash_lamp.hide()
 if is_instance_valid(beacon_a):beacon_a.light_energy=0.;beacon_b.light_energy=0.

func bill_route(state:Dictionary,stage:String)->Array:
 match stage:
  "approach":return state.get("bill_path",[])
  "enter":return BILL_ENTRY.duplicate()
  "exit":
   var route:=BILL_ENTRY.duplicate();route.reverse();return route
  "return":return state.get("bill_return",[])
 return []

func bill_pose(state:Dictionary,dt:float)->void:
 var stage:String=state.get("bill_stage","")
 var row:Dictionary=cast[2];var body:Node3D=row.body
 if stage=="returned":body.hide();return
 if not state.has("bill_path"):return
 var sample:Dictionary={}
 var path:=bill_route(state,stage)
 if not path.is_empty():sample=_path_point(path,float(state.get("bill_clock",0.)),BILL_SPEED)
 else:
  var anchor:Vector3=BILL_ENTRY.back() if stage=="collect" else BILL_ENTRY.front()
  sample={"pos":anchor,"dir":Vector3.BACK,"moving":false,"distance":0.}
 body.show();row.prop.hide();row.helmet.show()
 var location:Vector3=sample.pos
 var walking:bool=sample.moving and location.distance_to(body.position)>.0005
 var distance:float=float(row.distance)+(body.position.distance_to(location) if walking else 0.)
 var direction:Vector3=sample.dir
 if stage=="collect":
  direction=table.camera.global_position-to_global(location);direction.y=0.
 var target_yaw:=atan2(-direction.x,-direction.z)
 var yaw:=lerp_angle(float(row.yaw),target_yaw,1.-exp(-12.*clampf(dt,0.,.2)))
 body.position=location;body.rotation=Vector3(0.,yaw,0.)
 if walking:
  row.motion.walk(distance,.9,1.,0.)
  if floori(distance/.39)!=floori(float(row.distance)/.39):
   var steps:Array=INDOOR_BOOT if location.z> -4.40 else BOOT
   _sound(steps[int(distance/.39)%steps.size()],location,-19.)
 else:row.motion.stand(float(state.get("bill_clock",0.)),.0,.22 if stage=="collect" else 0.)
 row.distance=distance;row.yaw=yaw;row.ground_pos=location;row.pose="billing_"+stage;row.speed=BILL_SPEED if walking else 0.;row.roll=0.
 var indoors:=location.z> -4.40
 if row.get("bill_indoors",false)!=indoors:
  row.bill_indoors=indoors
  for visual in row.skin.find_children("*","MeshInstance3D",true,false):visual.layers=table.cozy.INTERIOR_LIGHT_LAYER if indoors else 1

func advance(now:float,state:Dictionary,dt:float)->void:
 var due:=float(state.get("service_due",-1.));var end:=float(state.get("service_end",-1.))
 if due<0. or end<0. or now<due or now>end+1. or table.night.finished:
  hide_all();return
 if due!=active_due:
  active_due=due;prev=-.01;current_shots=0;current_blasts=0;current_radios=0;burst_serial=0;audio_by_type.clear();current_shouts=0;current_pulses=0;planned_pulses=0;max_pulse_lag=0.;queued_pulses.clear();recent_pulse=[-100.,-100.,-100.,-100.,-100.]
 var t:=now-due;var end_t:=end-due
 if is_instance_valid(table.sound) and not table.sound._available():
  for voice in players:
   if voice.playing:voice.stop()
 if is_instance_valid(beacon_a):
  beacon_a.light_energy=.75*(.5+.5*cos(t*8.)) if t<end_t else 0.
  beacon_b.light_energy=.75*(.5-.5*cos(t*8.)) if t<end_t else 0.
 var retreat:float=float(state.get("service_retreat_due",-1.))-due if bool(state.get("service_failed",false)) else -1.
 var crew_end:float=float(state.get("bill_crew_end",end))-due
 for i in cast.size():
  if i==2 and int(state.get("bill_count",0))>0 and state.get("bill_stage","")!="pending":continue
  _visual_pose(i,t,crew_end,dt,retreat)
 _gate(t,t+10. if state.get("bill_stage","")=="return" and cast[2].body.position.z< -15.5 else crew_end,retreat)
 if is_instance_valid(van_door):
  van_door.rotation.y=1.04*smoothstep(.15,.65,t)*(1.-smoothstep(5.65,6.1,t))
  van_door.rotation.y=maxf(van_door.rotation.y,1.04*smoothstep(end_t-13.,end_t-12.,t)*(1.-smoothstep(end_t-1.,end_t,t)))
 # If resuming at a later clock, show current pose but do not replay old SFX.
 if t-prev<=1.:
  for e:Dictionary in events:
   if float(e.at)>prev and float(e.at)<=t and (retreat<0. or float(e.at)<retreat):_fire(e,t)
  if retreat>=0.:
   # Recorded, licensed panic calls follow the runner who is actually present.
   # Clear theatrical presentation cues as the defeat begins.
   if prev<retreat and t>=retreat:
    queued_pulses.clear()
    for voice in range(3,8):players[voice].stop()
   for cue in [[0.,1,2],[.85,3,4],[2.25,4,0],[4.4,0,1]]:
    var at:float=retreat+float(cue[0])
    if prev<at and t>=at:
     _sound(SHOUTS[int(cue[2])],cast[int(cue[1])].body.position+Vector3.UP*.8,-1.,"shout");current_shouts+=1
 _sync_recorded_cues(t)
 _sync_fx(t);prev=t;stage_elapsed=t
