extends Node3D
## Presentation only. Inventory/fees/courier deadlines belong to the shift controller.
const ART:="res://assets/jobs/guard/supply/"
const SONIC:="res://assets/audio/jobs/guard/supply/"
const JUG_AT:=Vector3(.557,.024,-3.221)
const CAB_AT:=Vector3(-.642,1.134,-3.227)
const AMMO_AT:=Vector3(.298,.680,-3.588)
const PHONE_AT:=Vector3(.628,.811,-3.515)
const RADIO_AT:=Vector3(-.442,.820,-4.203)
const FOOD_AT:=Vector3(.568,.051,-3.102)
const DOOR_AT:=Vector3(-.309,.103,-2.938)
const COURT_AT:=Vector3(0,0,-2.765)
const MARK:=Vector3(.055,.016,-2.404)
const CAR_STOP:=Vector3(2.70,.012,2.25)
const PRESENT_MARK:=Vector3(.055,.016,-1.34)
const PRESENT_BAG:=Vector3(.055,.715,-1.99)
const CAR_EXIT:=Vector3(2.29,.016,1.20)
const CAR_ENTRY:=Vector3(7.10,.012,2.25)
const KETTLE_FILL:=Vector3(.526,.940,-4.082)
const POSE:={
 "water":[Vector3(.039,.961,-3.069),Vector3(.475,.481,-3.218),48.0],
 "refill":[Vector3(.173,1.421,-3.618),Vector3(.652,.975,-4.054),49.0],
 "tea":[Vector3(.033,1.794,-3.231),Vector3(-.581,1.437,-3.230),45.0],
 "coffee":[Vector3(.030,1.490,-3.229),Vector3(-.588,1.20,-3.230),45.0],
 "food":[Vector3(.303,.585,-3.110),Vector3(.622,.086,-3.092),52.0],
 "feed":[Vector3(.024,.644,-3.142),Vector3(-.323,.122,-3.130),53.0],
 "ammo":[Vector3(.298,1.195,-3.07),Vector3(.298,.710,-3.177),50.0],
 "phone":[Vector3(.190,1.345,-3.325),Vector3(.635,.866,-3.521),48.0],
 "radio":[Vector3(-.153,1.255,-3.739),Vector3(-.439,.901,-4.158),46.0],
 "door":[Vector3(.019,1.448,-3.535),Vector3(.080,1.192,-2.065),61.0],
 "peek":[Vector3(.13,1.44,-3.095),Vector3(.18,1.16,-1.80),63.0],
 "bag":[Vector3(.091,1.636,-3.075),Vector3(.055,.745,-1.99),54.0],
 "bag_left":[Vector3(-.06,1.590,-3.10),Vector3(-.09,.76,-1.99),51.0],
 "bag_right":[Vector3(.14,1.666,-3.10),Vector3(.19,.748,-1.99),50.0],
 "delivery_approach":[Vector3(.13,1.44,-3.095),Vector3(.47,1.16,-1.80),65.0]
}
const SFX={
 "pickup":SONIC+"phone_pickup.ogg","dial":"res://assets/audio/sfx/latch.ogg","zip":SONIC+"bag_zip.ogg",
 "knock":SONIC+"door_knock.ogg","can":SONIC+"metal_can.ogg","drawer":"res://assets/audio/sfx/door.ogg",
 "latch":"res://assets/audio/sfx/latch.ogg","door":"res://assets/audio/sfx/door.ogg",
 "cloth":"res://assets/audio/sfx/cloth.ogg","packet":"res://assets/audio/sfx/page.ogg",
 "water":"res://assets/audio/jobs/guard/kettle_pour_2.ogg","vehicle":"res://assets/audio/jobs/guard/road_car_1.ogg",
 "step_0":"res://assets/audio/street/step_stone_a.ogg","step_1":"res://assets/audio/street/step_stone_b.ogg",
 "step_2":"res://assets/audio/street/step_stone_c.ogg","radio":SONIC+"radio_squelch.ogg"
}
var stock:Dictionary={}
var shelves:Dictionary={}
var rendered_counts:Dictionary={}
var bag_stock:Dictionary={}
var scene_cache:Dictionary={}
var sound_cache:Dictionary={}
var speakers:Array[AudioStreamPlayer3D]=[]
var speaker_track:=0
var mute:Callable
var jug:Node3D
var cap:MeshInstance3D
var cap_rest:=Transform3D.IDENTITY
var water_mesh:MeshInstance3D
var pour:MeshInstance3D
var cabinet:Node3D
var cabinet_door:Node3D
var tea_box:Node3D
var coffee_box:Node3D
var tea_lid:Node3D
var coffee_lid:Node3D
var drawer:Node3D
var phone:Node3D
var radio:Node3D
var radio_lamp:StandardMaterial3D
var handset:Node3D
var dial:Node3D
var feeding:Node3D
var can_show:Node3D
var door:Node3D
var courier:Node3D
var courier_rig:Skeleton3D
var courier_skin:Node3D
var walking:AnimationPlayer
var bag:Node3D
var bag_lid:Node3D
var car:Node3D
var car_door:Node3D
var contact_shadow:MeshInstance3D
var vehicle_shadow:MeshInstance3D
var car_wheels:Array[Node3D]=[]
var prior_car_pos:=Vector3.ZERO
var gait_distance:=0.0
var gait_foot_world:Dictionary={}
var gait_max_slide:=0.0
var gait_points:=0
var gait_last_phase:Dictionary={}
var water_material:Material
var water_amount:=-1.0
var water_timer:=0.0
var water_normal:=Vector3.UP
var water_prev:=Vector3.UP
var water_slopes:=Vector3.ZERO
var water_points:Array[Vector3]=[]
var water_sides:Array[PackedVector3Array]=[]
var court:Node3D
var court_light:OmniLight3D
var prop_tweens:Dictionary={}
var delivery_phase:=""
var phase_start:=0.0
var clock:=0.0
var last_step:=0
var last_knock:=0.0
var phase_from:=Vector3.ZERO
var last_inspect:=""
var bag_sig:=""
var bag_items:Node3D
var prior_door:=false
var door_peek:=false
var door_goal:=0.0
var powered:=true
var darkness:=0.0
var running_refill:=false
var stage_progress:=-1.0

func _mount(key:String,dest:Node3D,at:=Vector3.ZERO,turn:=0.0)->Node3D:
 if not scene_cache.has(key):scene_cache[key]=load(ART+key+".glb")
 var p:PackedScene=scene_cache[key]
 var n:=p.instantiate() as Node3D
 dest.add_child(n);n.position=at;n.rotation.y=turn
 return n

func _node3d(root:Node3D,key:String)->Node3D:
 if root.name==StringName(key):return root
 return root.find_child(key,true,false) as Node3D

func setup(parent:Node3D,anchor:Dictionary={})->void:
 if get_parent()==null:parent.add_child(self)
 name="GuardSupplyPresentation"
 var booth:Node3D=anchor.get("booth")
 if is_instance_valid(booth):
  var source:=booth.find_child("keeper-window",true,false) as MeshInstance3D
  if source:
   var revised:=_mount("booth_threshold",self)
   var cut:=revised.find_child("keeper-window",true,false) as MeshInstance3D
   if cut:
    var overrides:Array[Material]=[]
    for i in source.mesh.get_surface_count():overrides.append(source.get_surface_override_material(i))
    source.mesh=cut.mesh
    for i in mini(source.mesh.get_surface_count(),overrides.size()):
     if overrides[i]!=null:source.set_surface_override_material(i,overrides[i])
   revised.queue_free()
 mute=anchor.get("muted",Callable())
 jug=_mount("jug",self,JUG_AT,-.22)
 var shell:=jug.find_child("Continuous Blow Molded Shell",true,false) as MeshInstance3D
 if shell:
  var pet:=ShaderMaterial.new();var sh:=Shader.new()
  sh.code="shader_type spatial; render_mode blend_mix, depth_draw_never, cull_back; void fragment(){float rim=pow(1.0-max(0.0,dot(normalize(NORMAL),normalize(VIEW))),2.1); ALBEDO=mix(vec3(.30,.54,.63),vec3(.76,.92,.98),rim); ROUGHNESS=.14+.25*rim; SPECULAR=.6; ALPHA=.055+.52*rim;}"
  pet.shader=sh;shell.material_override=pet;shell.sorting_offset=.02
 cap=jug.find_child("Batched Tank closure",true,false) as MeshInstance3D
 if is_instance_valid(cap):cap_rest=cap.transform
 water_mesh=_node3d(jug,"Liquid") as MeshInstance3D
 if water_mesh:
  water_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  water_mesh.sorting_offset=-.05
  water_material=water_mesh.mesh.surface_get_material(0)
  _build_water_volume()
 cabinet=_mount("cabinet",self,CAB_AT,PI*.5)
 cabinet_door=_node3d(cabinet,"CabinetDoor")
 tea_box=_mount("tea_carton",cabinet,Vector3(0,.250,-.004))
 coffee_box=_mount("coffee_carton",cabinet,Vector3(0,.028,-.004))
 tea_lid=_node3d(tea_box,"CartonLid");coffee_lid=_node3d(coffee_box,"CartonLid")
 drawer=_mount("drawer",self,AMMO_AT)
 phone=_mount("phone",self,PHONE_AT,-.38)
 handset=_node3d(phone,"Handset");dial=_node3d(phone,"NumberplateStage")
 radio=_mount("radio",self,RADIO_AT,.18)
 var bulb:=_node3d(radio,"RadioLamp")
 if bulb:
  var lenses:=bulb.find_children("*","MeshInstance3D",true,false)
  if not lenses.is_empty():
   var lens:=lenses.front() as MeshInstance3D
   radio_lamp=lens.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
   radio_lamp.emission=Color("#ffa841")
   lens.set_surface_override_material(0,radio_lamp)
 feeding=_mount("portion",self,Vector3(-.372,.038,-3.039));feeding.hide()
 can_show=_mount("can",self);can_show.hide()
 door=_mount("door",self,DOOR_AT)
 court=_mount("court",self,COURT_AT)
 _mount("court_detail",self,COURT_AT)
 _mount("court_backdrop",self,COURT_AT)
 court_light=OmniLight3D.new();court_light.name="ServiceDoorEnamelLamp"
 court_light.position=Vector3(.536,1.864,-2.519);court_light.omni_range=4.8
 court_light.light_color=Color("#ffe0b0");court_light.light_energy=.78
 court_light.omni_attenuation=1.35;court_light.shadow_enabled=false
 add_child(court_light)
 courier=Node3D.new();courier.name="DepotCourierBody";add_child(courier)
 courier_skin=_mount("courier",courier,Vector3.ZERO,PI*.5)
 var skeletons:=courier_skin.find_children("*","Skeleton3D",true,false)
 if not skeletons.is_empty():courier_rig=skeletons.front() as Skeleton3D
 walking=courier_skin.find_child("AnimationPlayer",true,false) as AnimationPlayer
 if walking!=null:
  for clip:StringName in walking.get_animation_list():
   walking.get_animation(clip).loop_mode=Animation.LOOP_LINEAR if clip==&"carry_walk" else Animation.LOOP_NONE
 if courier_rig:
  var hat_join:=BoneAttachment3D.new();courier_rig.add_child(hat_join);hat_join.bone_name="head"
  var cap:=_mount("courier_cap",hat_join)
  var h:=courier_rig.find_bone("head")
  if h>=0:
   var head:=_mount("courier_head",hat_join)
   var local:=courier_rig.get_bone_global_rest(h).affine_inverse()
   head.transform=local*Transform3D(Basis.IDENTITY,Vector3(.043,1.506,0))
   cap.transform=local*Transform3D(Basis.IDENTITY,Vector3(.028,1.631,0))
 bag=_mount("bag",courier,Vector3(0,.841,-.235),PI)
 contact_shadow=_contact_shadow(Vector2(.55,.38));add_child(contact_shadow)
 bag_lid=_node3d(bag,"BagLid")
 bag_items=Node3D.new();bag_items.name="HandCountedUnits";bag.add_child(bag_items);bag_items.hide()
 car=_mount("service_van",self)
 car.rotation.y=PI
 vehicle_shadow=_contact_shadow(Vector2(3.35,1.57));add_child(vehicle_shadow)
 car_door=_node3d(car,"DriverDoor")
 for w:Node in car.find_children("Wheel_*","Node3D",true,false):car_wheels.append(w as Node3D)
 for side in [-1,1]:
  var lamp:=SpotLight3D.new();car.add_child(lamp);lamp.position=Vector3(1.81,.68,.48*side)
  lamp.rotation=Vector3(-.14,-PI/2,0);lamp.light_color=Color("#fff0c8")
  lamp.light_energy=2.2;lamp.spot_range=13.0;lamp.spot_angle=24.0;lamp.shadow_enabled=false
  var rear:=OmniLight3D.new();car.add_child(rear);rear.position=Vector3(-1.78,.74,.5*side)
  rear.light_color=Color("#c8301b");rear.light_energy=.24;rear.omni_range=1.4;rear.shadow_enabled=false
 for i in range(3):
  var a:=AudioStreamPlayer3D.new();a.unit_size=1.5;a.max_distance=12.;add_child(a);speakers.append(a)
 pour=MeshInstance3D.new();pour.name="ContinuousRefill";pour.mesh=ImmediateMesh.new()
 var liquid:=StandardMaterial3D.new();liquid.albedo_color=Color("#9bbbb9b0")
 liquid.roughness=.21;liquid.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 liquid.cull_mode=BaseMaterial3D.CULL_DISABLED
 pour.material_override=liquid;pour.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 pour.hide();add_child(pour)
 for key:String in SFX:
  var path:String=SFX[key]
  if ResourceLoader.exists(path):sound_cache[key]=load(path)
 _bag_units({"water":1,"tea":10,"coffee":5,"food":5,"ammo":20})
 bag_items.hide()
 sync({});show_delivery("idle")

func _contact_shadow(size:Vector2)->MeshInstance3D:
 var node:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=size;node.mesh=plane
 var material:=ShaderMaterial.new();var shader:=Shader.new()
 shader.code="shader_type spatial;render_mode unshaded,blend_mix,depth_draw_never,cull_disabled;void fragment(){float r=length((UV-vec2(.5))*2.0); ALBEDO=vec3(.045,.047,.039); ALPHA=.48*(1.-smoothstep(.15,1.0,r));}"
 material.shader=shader;node.material_override=material;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.hide();return node

func set_radio_active(active:bool)->void:
 if radio_lamp:
  radio_lamp.emission_enabled=active
  radio_lamp.emission_energy_multiplier=1.5 if active else 0.0

func set_power(live:bool,night_darkness:float)->void:
 powered=live;darkness=clampf(night_darkness,0.0,1.0)
 if court_light:court_light.light_energy=(.27+darkness*.82) if powered else 0.0

func _rebuild(key:String,count:int)->void:
 if rendered_counts.get(key,-1)==count:return
 rendered_counts[key]=count
 if not shelves.has(key):
  var base:Node3D=self
  var model:="can"
  match key:
   "tea":base=tea_box;model="tea_packet"
   "coffee":base=coffee_box;model="coffee_packet"
   "ammo":base=drawer;model="token"
  var parent:=Node3D.new();parent.name=key.capitalize()+"Stock"
  base.add_child(parent);shelves[key]=parent
  for i in {"tea":10,"coffee":5,"food":5,"ammo":20}[key]:
   var at:=Vector3.ZERO
   match key:
    "tea":at=Vector3(-.108+float(i%5)*.054,.009,-.035+.067*float(i/5))
    "coffee":at=Vector3(-.124+i*.062,.009,0)
    "food":at=FOOD_AT+Vector3((i%2)*.091,0,float(i/2)*.086)
    "ammo":at=Vector3(-.113+float(i%5)*.049,.011,-.078+float(i/5)*.048)
   var unit:=_mount(model,parent,at)
   if key=="ammo":unit.rotation.x=-PI/2
 for i in shelves[key].get_child_count():
  shelves[key].get_child(i).visible=i<count
 _set_stock_visibility()

func _set_stock_visibility()->void:
 for key in ["tea","coffee","ammo"]:
  if shelves.has(key):
   shelves[key].visible=last_inspect==key or ((key in ["tea","coffee"]) and last_inspect in ["tea","coffee"])

func sync(current:Dictionary)->void:
 stock=current.duplicate()
 if water_mesh and not running_refill:_set_water(float(stock.get("water_ml",stock.get("water",5000))))
 _rebuild("tea",clampi(int(stock.get("tea",0)),0,10))
 _rebuild("coffee",clampi(int(stock.get("coffee",0)),0,5))
 _rebuild("food",clampi(int(stock.get("food",0)),0,5))
 _rebuild("ammo",clampi(int(stock.get("ammo",0)),0,20))

# Closed volume: explicit interior sections, triangulated only below a world-level plane.
# Stratified samples give a stable approximate volume quantile; visible surface is a real polygon.
func _build_water_volume()->void:
 var heights=[.008,.025,.060,.11,.16,.21,.25,.268,.286,.301,.314]
 var radii=[.066,.077,.077,.077,.077,.077,.077,.073,.053,.029,.024]
 var rings:Array[PackedVector3Array]=[]
 for i in heights.size():
  var ring:=PackedVector3Array()
  for j in 24:
   var a:=TAU*float(j)/24.;var k:=pow(pow(absf(cos(a)),4.)+pow(absf(sin(a)),4.),-.25)
   ring.append(Vector3(radii[i]*cos(a)*k,heights[i],radii[i]*sin(a)*k*.88))
  rings.append(ring)
 for i in range(rings.size()-1):
  for j in 24:water_sides.append(PackedVector3Array([rings[i][j],rings[i][(j+1)%24],rings[i+1][(j+1)%24],rings[i+1][j]]))
 water_sides.append(rings.front());water_sides.append(rings.back())
 for yi in 24:
  var y:=.008+(float(yi)+.5)*.306/24.
  var r:=.077
  for i in range(heights.size()-1):
   if y>=heights[i] and y<heights[i+1]:r=lerpf(radii[i],radii[i+1],(y-heights[i])/(heights[i+1]-heights[i]));break
  for xi in 10:
   for zi in 10:
    var x:=-.083+(float(xi)+.5)*.166/10.;var z:=-.073+(float(zi)+.5)*.146/10.
    if pow(x/r,4.)+pow(z/(r*.88),4.)<=1.:water_points.append(Vector3(x,y,z))

func _set_water(amount:float)->void:
 var next_amount:=clampf(amount,0.,5000.)
 if absf(next_amount-water_amount)<.1:return
 water_amount=next_amount
 if water_mesh:
  water_mesh.visible=water_amount>.01
  water_mesh.scale=Vector3.ONE
  if water_mesh.visible:_render_water()

func _render_water()->void:
 if water_points.is_empty() or not water_mesh or water_amount<=.01:return
 var n:=water_normal.normalized()
 var samples:=PackedFloat32Array()
 for q:Vector3 in water_points:samples.append(q.dot(n))
 samples.sort()
 var index:=clampf(water_amount/5000.,0.,1.)*float(samples.size()-1)
 var level:=lerpf(samples[int(index)],samples[mini(int(index)+1,samples.size()-1)],index-floorf(index))
 if water_amount>=4999.9:level=samples[-1]+.016
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var cut:=PackedVector3Array()
 for poly:PackedVector3Array in water_sides:
  var clip:=PackedVector3Array()
  for i in poly.size():
   var a:=poly[i];var b:=poly[(i+1)%poly.size()]
   var da:=a.dot(n)-level;var db:=b.dot(n)-level
   if da<=0.:clip.append(a)
   if (da<=0.)!=(db<=0.):
    var x:=a.lerp(b,da/(da-db));clip.append(x);cut.append(x)
  for j in range(1,clip.size()-1):
   for v in [clip[0],clip[j],clip[j+1]]:st.add_vertex(v)
 if cut.size()>2:
  var center:=Vector3.ZERO
  for x in cut:center+=x
  center/=float(cut.size())
  var u:=n.cross(Vector3.RIGHT if absf(n.x)<.8 else Vector3.FORWARD).normalized();var v:=n.cross(u)
  var ordered:Array[Vector3]=[]
  for x in cut:ordered.append(x)
  ordered.sort_custom(func(a:Vector3,b:Vector3):return atan2((a-center).dot(v),(a-center).dot(u))<atan2((b-center).dot(v),(b-center).dot(u)))
  for i in ordered.size():
   for q in [center,ordered[(i+1)%ordered.size()],ordered[i]]:st.add_vertex(q)
 st.generate_normals();var m:=st.commit();if m==null:return
 water_mesh.mesh=m;water_mesh.material_override=water_material

func _water_tick(dt:float)->void:
 if not water_mesh or not water_mesh.visible:return
 var up:=jug.global_basis.inverse()*Vector3.UP
 water_slopes=water_slopes*exp(-dt*5.0)+(water_prev-up)*.8
 water_prev=up
 var next:Vector3=(up+water_slopes*.30).normalized()
 water_timer+=dt
 if water_timer>=.065 and next.distance_to(water_normal)>.003:
  water_timer=0.;water_normal=next;_render_water()

func camera_pose(key:String)->Transform3D:
 var k:Array=POSE.get(key,POSE.door)
 return Transform3D(Basis.looking_at(k[1]-k[0],Vector3.UP),k[0])

func camera_fov(key:String)->float:
 return float(POSE.get(key,POSE.door)[2])

func hit(c:Camera3D,at:Vector2)->String:
 var points:Dictionary={"phone":PHONE_AT+Vector3.UP*.062,"water":JUG_AT+Vector3.UP*.160,
 "tea":CAB_AT+Vector3(.040,.257,.079),"coffee":CAB_AT+Vector3(.040,.257,-.093),
 "ammo":AMMO_AT+Vector3(0,.046,.138),"food":FOOD_AT+Vector3(.05,.024,.052),
 "radio":RADIO_AT+Vector3.UP*.11,
 "door":DOOR_AT+Vector3(.495,.945,-.034)}
 var best:=""
 var distance:=100000.0
 for key:String in points:
  var p:Vector3=points[key]
  if c.is_position_behind(p):continue
  var d:=at.distance_to(c.unproject_position(p))
  var radius:=clampf(c.unproject_position(p).distance_to(c.unproject_position(p+Vector3.UP*.050)),16.0,57.0)
  if d<radius and d<distance:distance=d;best=key
 return best

func _tween(key:String)->Tween:
 if prop_tweens.has(key) and is_instance_valid(prop_tweens[key]):prop_tweens[key].kill()
 var t:=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT);prop_tweens[key]=t
 return t

func _sound(key:String,p:Vector3,db:float=-7.0)->void:
 if mute.is_valid() and bool(mute.call()):return
 if speakers.is_empty():return
 var path:String=SFX.get(key,"")
 if path.is_empty():return
 if not sound_cache.has(key):
  sound_cache[key]=load(path) if ResourceLoader.exists(path) else null
 var stream:AudioStream=sound_cache[key]
 if stream==null:return
 var a:=speakers[speaker_track%speakers.size()];speaker_track+=1
 a.global_position=to_global(p);a.stream=stream;a.volume_db=db;a.pitch_scale=1.0;a.play()

func animate_action(action:String)->void:
 if not is_instance_valid(jug):return
 if action=="close":
  last_inspect=""
  _set_stock_visibility()
  if not running_refill:
   var lowered:=_tween("jug")
   lowered.tween_property(jug,"position",JUG_AT,.42)
   lowered.parallel().tween_property(jug,"rotation",Vector3(0,-.22,0),.42)
  var cabinet_close:=_tween("cab")
  cabinet_close.tween_property(cabinet_door,"rotation:y",0.0,.38)
  cabinet_close.parallel().tween_property(tea_lid,"rotation:x",0.0,.36)
  cabinet_close.parallel().tween_property(coffee_lid,"rotation:x",0.0,.36)
  cabinet_close.parallel().tween_property(tea_box,"position:z",-.004,.40)
  cabinet_close.parallel().tween_property(coffee_box,"position:z",-.004,.40)
  _tween("drawer").tween_property(drawer,"position",AMMO_AT,.35)
  var h:=_tween("phone")
  h.tween_property(handset,"position",Vector3(0,.114,-.048),.32)
  h.parallel().tween_property(handset,"rotation:z",0.0,.32)
  h.parallel().tween_property(dial,"rotation:y",0.0,.32)
  return
 if action=="radio":
  var stream:AudioStream=sound_cache.get("radio")
  if stream:
   _sound("radio",RADIO_AT,-10.0)
   set_radio_active(true)
   var transmission:=_tween("radio_tx")
   transmission.tween_interval(stream.get_length())
   transmission.tween_callback(set_radio_active.bind(false))
  return
 last_inspect=action
 _set_stock_visibility()
 match action:
  "water":
   if running_refill:return
   var u:=_tween("jug");u.tween_property(jug,"position",JUG_AT+Vector3(-.095,.272,.018),.72)
   u.parallel().tween_property(jug,"rotation",Vector3(.12,-.50,.17),.72)
  "refill":_refill()
  "tea","coffee":
   _sound("drawer",CAB_AT)
   var u:=_tween("cab")
   u.tween_property(cabinet_door,"rotation:y",-1.60,.55)
   u.parallel().tween_property(tea_lid,"rotation:x",-1.02,.54)
   u.parallel().tween_property(coffee_lid,"rotation:x",-1.12,.54)
   var selected_box:Node3D=tea_box if action=="tea" else coffee_box
   u.parallel().tween_property(selected_box,"position:z",.080,.52)
   u.tween_callback(func():_sound("packet",CAB_AT))
  "ammo":
   _sound("drawer",AMMO_AT);_tween("drawer").tween_property(drawer,"position",AMMO_AT+Vector3(0,0,.404),.52)
  "phone":
   _sound("pickup",PHONE_AT)
   var u:=_tween("phone")
   u.tween_property(handset,"position",Vector3(-.034,.201,.015),.37)
   u.parallel().tween_property(handset,"rotation:z",-.44,.37)
   u.tween_callback(func():_sound("dial",PHONE_AT))
   u.tween_property(dial,"rotation:y",-.93,.20)
   u.tween_property(dial,"rotation:y",0.0,.32)
  "feed":
   _sound("can",FOOD_AT)
   can_show.position=FOOD_AT+Vector3(-.025,.26,.02);can_show.show()
   var lid:=_node3d(can_show,"CanLid")
   if lid:lid.rotation.x=0.
   var u:=_tween("feeding")
   if lid:u.tween_property(lid,"rotation:x",-1.65,.53)
   u.tween_property(can_show,"position",feeding.position+Vector3(0,.19,.01),.61)
   u.parallel().tween_property(can_show,"rotation:z",1.20,.61)
   u.tween_callback(func():feeding.show())
   u.tween_interval(.68)
   u.tween_callback(func():can_show.hide();can_show.rotation=Vector3.ZERO)
   u.tween_interval(3.0);u.tween_callback(func():feeding.hide())
  "door_open","bag":
   if not prior_door:_sound("latch",DOOR_AT,-5.0)
   _door(true)
  "door_close":_door(false)
  "knock":_sound("knock",DOOR_AT,-4.)
  "reload":_sound("latch",AMMO_AT,-8.0)

func _refill()->void:
 running_refill=true
 var u:=_tween("jug")
 # Handless inspection: remove the molded cap, then aim into the now
 # inward-facing kettle spout (the lid is not a pretend open sink).
 var goal:=KETTLE_FILL+Vector3(-.347,.243,0)
 if is_instance_valid(cap) and cap.get_parent()==jug:
  cap.reparent(self,true)
  var cap_centre:=cap.get_aabb().get_center()
  var coaster:=Vector3(.567,.826,-3.912)-cap.basis*cap_centre
  var loosen:=_tween("cap")
  loosen.tween_property(cap,"position",coaster,.48)
 u.tween_property(jug,"position",goal,.65)
 u.parallel().tween_property(jug,"rotation",Vector3(0.,0.,-1.77),.65)
 u.tween_callback(func():pour.show();_sound("water",KETTLE_FILL,-5.0))
 var before:=float(stock.get("water_ml",stock.get("water",4500)))
 var after:=maxf(0.,before-minf(750.,floorf(before/250.)*250.))
 u.tween_method(_set_water,before,after,1.17)
 u.tween_callback(func():pour.hide())
 u.tween_property(jug,"position",JUG_AT,.60)
 u.parallel().tween_property(jug,"rotation",Vector3(0,-.22,0),.60)
 if is_instance_valid(cap) and cap.get_parent()!=jug:
  var closed:=jug.transform*cap_rest
  closed.origin=JUG_AT
  closed.basis=Basis(Vector3.UP,-.22)*cap_rest.basis
  closed.origin+=Basis(Vector3.UP,-.22)*cap_rest.origin
  u.tween_property(cap,"transform",closed,.24)
  u.tween_callback(func():
   cap.reparent(jug,false);cap.transform=cap_rest)
 u.tween_callback(func():running_refill=false;_set_water(float(stock.get("water_ml",stock.get("water",after)))))

func _stream()->void:
 if not pour.visible:return
 var run:ImmediateMesh=pour.mesh
 run.clear_surfaces();run.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 var start:=to_local(jug.to_global(Vector3(0,.352,0)))
 var target:=KETTLE_FILL
 for i in range(14):
  var a:=float(i)/14.;var b:=float(i+1)/14.
  var s:=start.lerp(target,a)+Vector3(0,.028*sin(a*PI),.003*sin(a*7.+clock*8.))
  var q:=start.lerp(target,b)+Vector3(0,.028*sin(b*PI),.003*sin(b*7.+clock*8.))
  for j in range(7):
   var u:=TAU*float(j)/7.;var v:=TAU*float(j+1)/7.
   var r:=lerpf(.0085,.0047,a)*(1.+.11*sin(clock*15.+a*14.))
   var l:=Vector3(cos(u)*r,0,sin(u)*r);var m:=Vector3(cos(v)*r,0,sin(v)*r)
   for p in [s+l,s+m,q+l,q+l,s+m,q+m]:run.surface_add_vertex(p)
 run.surface_end()

func set_door_peek(enabled:bool)->void:
 if door_peek==enabled:return
 door_peek=enabled
 _door(prior_door)

func _door(open:bool)->void:
 prior_door=open
 var target:=-1.73 if open else -1.64 if door_peek else 0.
 if is_equal_approx(door_goal,target):return
 door_goal=target
 _sound("door",DOOR_AT,-8.)
 _tween("door").tween_property(door,"rotation:y",target,.61)

func _bag_units(items:Dictionary)->void:
 var sig:=""
 for key in ["water","tea","coffee","food","ammo"]:sig+="%s:%s;"%[key,items.get(key,items.get("water_ml",0) if key=="water" else 0)]
 if bag_sig==sig:return
 bag_sig=sig;bag_stock=items.duplicate()
 if bag_items.get_child_count()>0:
  for part:Node in bag_items.get_children():
   var bits:=String(part.name).split("_");var key:String=bits[0];var index:=int(bits[1]);part.visible=index<=int(items.get(key,0))
  return
 for key in ["water","tea","coffee","food","ammo"]:
  var count:=int(items.get(key,items.get("water_ml",0) if key=="water" else 0))
  var cap_count:int={"water":1,"tea":10,"coffee":5,"food":5,"ammo":20}[key]
  for i in clampi(count,0,cap_count):
   var unit:Node3D
   match key:
    "water":
     unit=_mount("jug",bag_items,Vector3(-.271,.105,-.188));unit.rotation.x=PI/2
    "tea":unit=_mount("tea_packet",bag_items,Vector3(-.065+.090*float(i%5),.028,-.091+.060*float(i/5)))
    "coffee":unit=_mount("coffee_packet",bag_items,Vector3(-.076+.093*i,.028,-.206))
    "food":unit=_mount("can",bag_items,Vector3(-.063+.094*i,.027,.103))
    "ammo":
     unit=_mount("token",bag_items,Vector3(-.088+.046*float(i%10),.038,.199+.041*float(i/10)));unit.rotation.x=-PI/2
   if unit:unit.name="%s_%02d"%[key,i+1]

func visible_bag_count()->int:
 var count:=0
 for part:Node in bag_items.get_children():
  if part.visible:count+=1
 return count

func bag_item_nodes(key:String)->Array[Node3D]:
 var found:Array[Node3D]=[]
 for part:Node in bag_items.get_children():
  if part.visible and String(part.name).begins_with(key+"_"):found.append(part as Node3D)
 return found

func visible_stock_count(key:String)->int:
 return int(rendered_counts.get(key,0))

func inspect_bag_section(section:String)->void:
 # No inventories rendered as text; both viewpoints inspect the same physical items.
 if section not in ["bag","bag_left","bag_right"]:return

func _carry_bag()->void:
 if bag.get_parent()!=courier:bag.reparent(courier,true)
 bag.scale=Vector3.ONE;bag.rotation=Vector3(0,PI,0);bag.position=Vector3(-.05,.785,-.42)

func _placed_bag()->void:
 if bag.get_parent()!=self:bag.reparent(self,true)
 bag.scale=Vector3.ONE
 var u:=_tween("bag")
 u.tween_property(bag,"position",PRESENT_BAG,.62)
 u.parallel().tween_property(bag,"rotation",Vector3(0,PI,0),.62)
 u.tween_callback(func():_sound("zip",PRESENT_BAG,-7.0);bag_items.show())
 u.tween_property(bag_lid,"rotation:x",-1.63,.57)

func show_delivery(phase:String,items:Dictionary={},progress:float=-1.0)->void:
 if not is_instance_valid(courier):return
 stage_progress=progress
 if phase=="open":_bag_units(items)
 if phase==delivery_phase:return
 phase_from=courier.position;phase_start=clock;delivery_phase=phase
 last_step=-1
 match phase:
  "idle":
   courier.hide();car.hide();bag_items.hide();_door(false)
  "approach":
   courier.hide();car.show();_carry_bag()
   car.rotation.y=PI;car.position=CAR_ENTRY;prior_car_pos=car.position;courier.position=CAR_EXIT;courier.rotation.y=0.0
   if car_door:car_door.rotation.y=0.
   if walking:walking.stop()
   gait_distance=0.;gait_foot_world.clear();gait_last_phase.clear()
   _sound("vehicle",CAR_STOP,-9.0)
  "knock":
   car.show();car.position=CAR_STOP;courier.show();courier.position=MARK;courier.rotation.y=0.0
   _door(false)
   if walking:walking.stop()
   bag_lid.rotation.x=0.;bag_lid.scale=Vector3.ONE;bag_items.hide();last_knock=-7.
   _carry_bag()
   bag.position=Vector3(-.40,.75,.10);bag.rotation.y=PI/2
  "open":
   car.show();car.position=CAR_STOP;courier.show();courier.rotation.y=0.0
   _door(true)
   if walking:walking.stop()
   _tween("courier_open").tween_property(courier,"position",PRESENT_MARK,.54)
   _placed_bag()
  "leave":
   bag_items.hide();_door(false)
   bag_lid.rotation.x=0.;bag_lid.scale=Vector3.ONE;_carry_bag()
   if walking:walking.stop()
   gait_foot_world.clear();gait_last_phase.clear()

func _idle_character(elapsed:float,knocking:bool)->void:
 if not is_instance_valid(courier_rig):return
 var tap:=0.0
 if knocking:
  var t:=fposmod(elapsed,4.35)
  for when in [0.24,.49,.75]:tap=maxf(tap,maxf(0.,1.0-absf(t-float(when))/.10))
 var b:=sin(clock*2.7)*.004
 var open:=delivery_phase=="open"
 for id:String in ["head","spine","chest","upper_arm_R","forearm_R","upper_arm_L","forearm_L"]:
  var i:=courier_rig.find_bone(id)
  if i<0:continue
  var d:=Vector3.ZERO
  var rot:=Basis.IDENTITY
  match id:
   "head":d=Vector3(0,b*.66,0);rot=Basis(Vector3.UP,sin(clock*1.7)*.11+.09)
   "spine","chest":d=Vector3(0,b,0)
   "upper_arm_R":rot=Basis(Vector3.FORWARD,.08-.78*tap);d=Vector3(.045 if open else .12*tap,0,-.043 if open else -.091*tap)
   "forearm_R":rot=Basis(Vector3.FORWARD,.20-1.10*tap);d=Vector3(.275,-.108,-.065) if open else Vector3(.28*tap,.14*tap,-.12*tap)
   "upper_arm_L":rot=Basis(Vector3.UP,-.2);d=Vector3(.043,-.021,.042) if open else Vector3(.038,-.015,.082)
   "forearm_L":rot=Basis(Vector3.UP,-.46);d=Vector3(.267,-.106,.054) if open else Vector3(.15,.024,.19)
  courier_rig.set_bone_pose_rotation(i,(rot*courier_rig.get_bone_rest(i).basis).get_rotation_quaternion())
  courier_rig.set_bone_pose_position(i,courier_rig.get_bone_rest(i).origin+d)
 if bag.get_parent()==courier:bag.rotation.z=sin(clock*3.0)*.014

# Original contact-constrained gait for the existing flat-rest anatomical rig.
# Stride is measured in world metres. During stance local X cancels translation,
# hence both sole contact points are fixed rather than sliding through a timed clip.
# Elbows stay outside the upright flap; forearms reach under the two external
# tray corners, not through the liner. This leaves an unobstructed inventory top.
func _support_presented_tray()->void:
 if courier_rig==null:return
 for id in ["L","R"]:
  var side:float=-1. if id=="L" else 1.
  var shoulder:=Vector3(.038,1.33,side*.215)
  var elbow:=Vector3(.188,.978,side*.340)
  var wrist:=Vector3(.535,.665,side*.390)
  _bone("upper_arm_"+id,shoulder,Quaternion(Vector3.DOWN,(elbow-shoulder).normalized()))
  _bone("forearm_"+id,elbow,Quaternion(Vector3.DOWN,(wrist-elbow).normalized()))

func _bone(name:String,p:Vector3,q:Quaternion=Quaternion.IDENTITY)->void:
 var i:=courier_rig.find_bone(name)
 if i<0:return
 courier_rig.set_bone_pose_position(i,p)
 courier_rig.set_bone_pose_rotation(i,q*courier_rig.get_bone_rest(i).basis.get_rotation_quaternion())

func _gait(distance:float,weight:float=1.0)->void:
 if courier_rig==null:return
 var stride:=.75
 gait_distance=distance
 var phase:=fposmod(distance/stride,1.)
 var shift:=.023*cos(phase*TAU)*weight
 var bob:=-.033+.023*cos(phase*TAU*2.)*weight
 var hip_y:=.84+bob
 _bone("pelvis",Vector3(.024,hip_y,shift),Quaternion(Vector3.RIGHT,shift*2.7))
 _bone("spine",Vector3(.035,1.04+bob,shift*.72),Quaternion(Vector3.BACK,-.08*weight))
 _bone("chest",Vector3(.055,1.26+bob,shift*.38),Quaternion(Vector3.BACK,-.10*weight)*Quaternion(Vector3.UP,.055*sin(phase*TAU)*weight))
 _bone("head",Vector3(.071,1.46+bob,shift*.2),Quaternion(Vector3.BACK,.04*weight)*Quaternion(Vector3.UP,-.04*sin(phase*TAU)))
 for id in ["L","R"]:
  var side:float=-1. if id=="L" else 1.
  var ph:=fposmod(phase+(0. if id=="L" else .5),1.)
  var stance:=ph<.60
  var forward:=stride*(.30-ph)
  var lift:=0.
  var pitch:=0.
  if not stance:
   var u:=(ph-.60)/.40
   forward=lerpf(-stride*.30,stride*.30,smoothstep(0.,1.,u));lift=.092*sin(PI*u);pitch=.16*sin(TAU*u)
  var ankle:=Vector3(forward*weight,.051+lift*weight,side*.11)
  var hip:=Vector3(.017,hip_y,side*.109+shift)
  var v:=ankle-hip
  var axis:=v.normalized()
  var d:=clampf(v.length(),.05,.82)
  var l1:=.420;var l2:=.410
  var along:=(l1*l1-l2*l2+d*d)/(2.*d)
  var bend:=sqrt(maxf(.0001,l1*l1-along*along))
  var forward_dir:=(Vector3.RIGHT-axis*axis.dot(Vector3.RIGHT)).normalized()
  var knee:=hip+axis*along+forward_dir*bend
  _bone("thigh_"+id,hip,Quaternion(Vector3.DOWN,(knee-hip).normalized()))
  _bone("shin_"+id,knee,Quaternion(Vector3.DOWN,(ankle-knee).normalized()))
  _bone("foot_"+id,ankle,Quaternion(Vector3.BACK,pitch*weight))
  var point:=courier_rig.to_global(ankle)
  if stance and gait_last_phase.get(id,false) and weight>.99:
   gait_max_slide=maxf(gait_max_slide,point.distance_to(gait_foot_world[id]));gait_points+=1
  gait_foot_world[id]=point;gait_last_phase[id]=stance
  # Hands absorb the bag's inertia; chest leans slightly forward under load.
  _bone("upper_arm_"+id,Vector3(.040,1.36+bob,side*.210),Quaternion(Vector3.BACK,.37))
  _bone("forearm_"+id,Vector3(.225,1.08+bob,side*.28),Quaternion(Vector3.BACK,.57))

func _dismount_pose(progress:float)->void:
 if courier_rig==null:return
 var p:=smoothstep(0.,1.,progress)
 var hip_y:=lerpf(.67,.807,p)
 _bone("pelvis",Vector3(-.025,hip_y,0))
 _bone("spine",Vector3(.065,hip_y+.20,0),Quaternion(Vector3.BACK,-.14*(1.-p)))
 _bone("chest",Vector3(.096,hip_y+.42,0),Quaternion(Vector3.BACK,-.17*(1.-p)))
 _bone("head",Vector3(.10,hip_y+.62,0))
 for id in ["L","R"]:
  var side:float=-1. if id=="L" else 1.
  var phase:=clampf((progress-(0.0 if id=="L" else .39))/(.61 if id=="L" else .61),0.,1.)
  var h:=Vector3(0,hip_y,side*.11)
  var f:=Vector3(.20*(1.-phase),.051+.29*(1.-phase)+.055*sin(PI*phase),side*.11)
  var axis:=(f-h).normalized();var d:=clampf(f.distance_to(h),.05,.82);var along:=(.42*.42-.41*.41+d*d)/(2.*d)
  var k:=h+axis*along+(Vector3.RIGHT-axis*axis.dot(Vector3.RIGHT)).normalized()*sqrt(maxf(.0001,.42*.42-along*along))
  _bone("thigh_"+id,h,Quaternion(Vector3.DOWN,(k-h).normalized()))
  _bone("shin_"+id,k,Quaternion(Vector3.DOWN,(f-k).normalized()))
  _bone("foot_"+id,f)
  _bone("upper_arm_"+id,Vector3(.040,hip_y+.56,side*.21),Quaternion(Vector3.BACK,.36))
  _bone("forearm_"+id,Vector3(.225,hip_y+.27,side*.28),Quaternion(Vector3.BACK,.57))

func gait_metrics()->Dictionary:
 return {"samples":gait_points,"max_stance_frame_slide_m":gait_max_slide}

func _knock_contact(e:float)->void:
 if courier_rig==null:return
 var t:=fposmod(e,4.35);var tap:=0.0
 for beat:float in [.24,.49,.75]:tap=maxf(tap,maxf(0.,1.-absf(t-beat)/.115))
 var shoulder:=Vector3(.02,1.36,.21)
 var plate:=courier_rig.to_local(to_global(DOOR_AT+Vector3(.475,1.10,.041)))
 var wrist:=Vector3(.14,1.03,.33).lerp(plate-Vector3(.075,0,0),tap)
 var elbow:=(shoulder+wrist)*.5+Vector3(-.065,-.14,.11)
 var upper:=(elbow-shoulder).normalized();var fore:=(wrist-elbow).normalized()
 _bone("upper_arm_R",shoulder,Quaternion(Vector3.DOWN,upper))
 _bone("forearm_R",elbow,Quaternion(Vector3.DOWN,fore))

func _process(dt:float)->void:
 clock+=dt
 if not is_instance_valid(courier):return
 var e:=clock-phase_start
 _stream()
 _water_tick(dt)
 if contact_shadow:
  contact_shadow.visible=courier.visible;contact_shadow.position=Vector3(courier.position.x,.032,courier.position.z)
 if vehicle_shadow:
  vehicle_shadow.visible=car.visible;vehicle_shadow.position=Vector3(car.position.x,.023,car.position.z);vehicle_shadow.rotation.y=car.rotation.y
 match delivery_phase:
  "approach":
   var tick:=stage_progress*8.0 if stage_progress>=0.0 else e
   var f:=clampf(tick/2.2,0.,1.)
   car.position=CAR_ENTRY.lerp(CAR_STOP,smoothstep(0.,1.,f))
   _wheel_motion()
   if car_door:car_door.rotation.y=1.05*sin(PI*clampf((tick-2.0)/1.50,0.,1.))
   courier.visible=tick>=2.20
   var from_seat:=CAR_STOP+Vector3(-.30,.016,-.26)
   var dismount:=clampf((tick-2.20)/1.11,0.,1.)
   var a:=clampf((tick-3.31)/4.21,0.,1.)
   var progress:=a*a*(3.-2.*a)
   courier.position=from_seat.lerp(CAR_EXIT,dismount) if tick<3.31 else CAR_EXIT.lerp(MARK,progress)
   var d:=MARK-CAR_EXIT
   courier.rotation.y=atan2(-d.x,-d.z) if a<.94 else lerp_angle(atan2(-d.x,-d.z),0.0,(a-.94)/.06)
   if tick<3.31:_dismount_pose(dismount)
   else:_gait(progress*d.length(),smoothstep(0.,.08,a)*(1.-smoothstep(.93,1.,a)))
   bag.position.y=(lerpf(.66,.77,dismount) if tick<3.31 else .77)+.012*cos(gait_distance/.75*TAU*2.);bag.position.z=lerpf(.16,-.42,dismount) if tick<3.31 else -.42;bag.rotation.z=.025*sin(gait_distance/.75*TAU)
   if courier.visible and tick>3.31 and tick<7.6 and int(e/.46)!=last_step:
    last_step=int(e/.46);_sound("step_%d"%(last_step%3),courier.position,-13.)
  "knock":
   _idle_character(e,true)
   _knock_contact(e)
   var beat:=int(e/4.35)
   if fposmod(e,4.35)>=.22 and last_knock<float(beat):last_knock=float(beat);_sound("knock",DOOR_AT+Vector3(.40,1.16,.038),-2.)
  "open":
   _idle_character(e,false)
   _support_presented_tray()
  "leave":
   var tick:=stage_progress*6.0 if stage_progress>=0.0 else e
   var target:=CAR_EXIT
   var f:=clampf(tick/3.6,0.,1.);courier.position=phase_from.lerp(target,smoothstep(0.,1.,f))
   var d:=target-phase_from
   courier.rotation.y=atan2(-d.x,-d.z)
   _gait(smoothstep(0.,1.,f)*d.length(),smoothstep(0.,.10,f)*(1.-smoothstep(.93,1.,f)))
   if tick>=3.55:
    if car_door:car_door.rotation.y=1.05*sin(PI*clampf((tick-3.55)/1.,0.,1.))
    courier.position=target.lerp(CAR_STOP+Vector3(-.30,.016,-.26),clampf((tick-3.55)/.85,0.,1.));courier.visible=tick<4.4
    _dismount_pose(1.-clampf((tick-3.55)/.85,0.,1.))
   if tick>=4.5:
    car.position=CAR_STOP.lerp(CAR_ENTRY,smoothstep(0.,1.,clampf((tick-4.5)/1.5,0.,1.)));_wheel_motion()
    if tick>=6.0:car.hide()

func _wheel_motion()->void:
 var dist:=car.position.distance_to(prior_car_pos)
 for wheel in car_wheels:wheel.rotation.z-=dist/.32
 prior_car_pos=car.position
