extends Node3D
## Presentation only. Inventory/fees/courier deadlines belong to the shift controller.
const ART:="res://assets/jobs/guard/supply/"
const SONIC:="res://assets/audio/jobs/guard/supply/"
const JUG_AT:=Vector3(.557,.024,-3.221)
const CAB_AT:=Vector3(-.642,1.034,-3.227)
const AMMO_AT:=Vector3(.298,.680,-3.588)
const PHONE_AT:=Vector3(.628,.811,-3.515)
const RADIO_AT:=Vector3(-.442,.820,-4.203)
const FOOD_AT:=Vector3(.568,.051,-3.102)
const DOOR_AT:=Vector3(-.309,.103,-2.938)
const COURT_AT:=Vector3(0,0,-2.765)
const MARK:=Vector3(.055,.016,-2.232)
const CAR_STOP:=Vector3(2.33,.012,1.55)
const CAR_ENTRY:=Vector3(6.7,.012,1.60)
const KETTLE_FILL:=Vector3(.526,.940,-4.082)
const POSE:={
 "water":[Vector3(.039,.961,-3.069),Vector3(.475,.481,-3.218),48.0],
 "refill":[Vector3(.173,1.421,-3.618),Vector3(.652,.975,-4.054),49.0],
 "tea":[Vector3(.059,1.416,-3.246),Vector3(-.565,1.293,-3.236),51.0],
 "coffee":[Vector3(.059,1.416,-3.246),Vector3(-.565,1.293,-3.236),51.0],
 "food":[Vector3(.303,.585,-3.110),Vector3(.622,.086,-3.092),52.0],
 "feed":[Vector3(.024,.644,-3.142),Vector3(-.323,.122,-3.130),53.0],
 "ammo":[Vector3(.298,1.195,-3.07),Vector3(.298,.710,-3.177),50.0],
 "phone":[Vector3(.190,1.345,-3.325),Vector3(.635,.866,-3.521),48.0],
 "radio":[Vector3(-.153,1.255,-3.739),Vector3(-.439,.901,-4.158),46.0],
 "door":[Vector3(.019,1.448,-3.535),Vector3(.080,1.192,-2.065),61.0],
 "bag":[Vector3(.017,1.573,-3.023),Vector3(.054,.986,-2.547),64.0]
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
 cap=jug.find_child("Batched Tank closure",true,false) as MeshInstance3D
 if is_instance_valid(cap):cap_rest=cap.transform
 water_mesh=_node3d(jug,"Liquid") as MeshInstance3D
 if water_mesh:
  water_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  water_mesh.sorting_offset=-.05
 cabinet=_mount("cabinet",self,CAB_AT,PI*.5)
 cabinet_door=_node3d(cabinet,"CabinetDoor")
 tea_box=_mount("tea_carton",cabinet,Vector3(-.054,.250,-.004))
 coffee_box=_mount("coffee_carton",cabinet,Vector3(.048,.028,-.004))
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
 bag_lid=_node3d(bag,"BagLid")
 bag_items=Node3D.new();bag_items.name="HandCountedUnits";bag.add_child(bag_items);bag_items.hide()
 car=preload("res://assets/jobs/guard/passing-car.glb").instantiate() as Node3D
 add_child(car);car.rotation.y=PI;car.scale=Vector3(.67,.78,.70)
 var car_mesh:=car.find_child("passing-car",true,false) as MeshInstance3D
 if car_mesh:
  for s in car_mesh.mesh.get_surface_count():
   var src:=car_mesh.mesh.surface_get_material(s) as StandardMaterial3D
   if src and src.resource_name=="car":
    var paint:=src.duplicate() as StandardMaterial3D
    paint.albedo_color=Color("#b7a16d");car_mesh.set_surface_override_material(s,paint)
 var head_lamp:=SpotLight3D.new()
 car.add_child(head_lamp);head_lamp.position=Vector3(1.76,.66,0)
 head_lamp.rotation.y=-PI/2;head_lamp.light_color=Color("#f8dea0")
 head_lamp.light_energy=.68;head_lamp.spot_range=9.0;head_lamp.spot_angle=28.0
 for i in range(3):
  var a:=AudioStreamPlayer3D.new();a.unit_size=1.5;a.max_distance=12.;add_child(a);speakers.append(a)
 pour=MeshInstance3D.new();pour.name="ContinuousRefill";pour.mesh=ImmediateMesh.new()
 var liquid:=StandardMaterial3D.new();liquid.albedo_color=Color("#9bbbb9b0")
 liquid.roughness=.21;liquid.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 liquid.cull_mode=BaseMaterial3D.CULL_DISABLED
 pour.material_override=liquid;pour.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 pour.hide();add_child(pour)
 sync({});show_delivery("idle")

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
 if shelves.has(key):shelves[key].queue_free()
 var base:Node3D=self
 var model:="can"
 match key:
  "tea":base=tea_box;model="tea_packet"
  "coffee":base=coffee_box;model="coffee_packet"
  "ammo":base=drawer;model="token"
 var parent:=Node3D.new();parent.name=key.capitalize()+"Stock"
 base.add_child(parent);shelves[key]=parent
 for i in count:
  var at:=Vector3.ZERO
  var turn:=0.0
  match key:
   "tea":at=Vector3((i%2-.5)*.053,.046,-.049+.023*float(i/2))
   "coffee":at=Vector3((i%2-.5)*.055,.046,-.053+.043*float(i/2));turn=0.
   "food":at=FOOD_AT+Vector3((i%2)*.091,0,float(i/2)*.086)
   "ammo":at=Vector3(-.113+float(i%5)*.049,.011,-.078+float(i/5)*.048)
  var unit:=_mount(model,parent,at,turn)
  if key=="ammo":unit.rotation.x=-PI/2
  if key=="tea" or key=="coffee":unit.rotation.x=.78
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

func _set_water(amount:float)->void:
 if water_mesh:
  var f:=clampf(amount/5000.0,0.0,1.0)
  water_mesh.visible=f>.0001
  water_mesh.scale.y=maxf(.0001,f)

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
  _tween("drawer").tween_property(drawer,"position",AMMO_AT,.35)
  var h:=_tween("phone")
  h.tween_property(handset,"position",Vector3(0,.114,-.048),.32)
  h.parallel().tween_property(handset,"rotation:z",0.0,.32)
  h.parallel().tween_property(dial,"rotation:y",0.0,.32)
  return
 if action=="radio":
  _sound("radio",RADIO_AT,-10.0)
  set_radio_active(true)
  return
 last_inspect=action
 _set_stock_visibility()
 match action:
  "water":
   if running_refill:return
   var u:=_tween("jug");u.tween_property(jug,"position",JUG_AT+Vector3(-.095,.272,.018),.56)
  "refill":_refill()
  "tea","coffee":
   _sound("drawer",CAB_AT)
   var u:=_tween("cab")
   u.tween_property(cabinet_door,"rotation:y",-1.60,.55)
   u.parallel().tween_property(tea_lid,"rotation:x",-1.02,.54)
   u.parallel().tween_property(coffee_lid,"rotation:x",-1.12,.54)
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

func _door(open:bool)->void:
 if prior_door==open:return
 prior_door=open
 _sound("door",DOOR_AT,-8.)
 _tween("door").tween_property(door,"rotation:y",-1.73 if open else 0.,.61)

func _bag_units(items:Dictionary)->void:
 var sig:=""
 for key in ["water","tea","coffee","food","ammo"]:sig+="%s:%s;"%[key,items.get(key,items.get("water_ml",0) if key=="water" else 0)]
 if bag_sig==sig:return
 bag_sig=sig;bag_stock=items.duplicate()
 for part in bag_items.get_children():part.queue_free()
 for key in ["water","tea","coffee","food","ammo"]:
  var count:=int(items.get(key,items.get("water_ml",0) if key=="water" else 0))
  var cap:int={"water":1,"tea":10,"coffee":5,"food":5,"ammo":20}[key]
  for i in clampi(count,0,cap):
   match key:
    "water":
     var j:=_mount("jug",bag_items,Vector3(-.208,.023,-.065),PI)
     j.scale=Vector3.ONE*.72
    "tea":
     var t:=_mount("tea_packet",bag_items,Vector3(-.103+(i%3)*.052,.036,-.142+.046*float(i/3)))
     t.rotation.x=.52
    "coffee":
     var f:=_mount("coffee_packet",bag_items,Vector3(.047+(i%2)*.061,.040,-.124+.066*float(i/2)))
     f.rotation.x=.54
    "food":_mount("can",bag_items,Vector3(-.203+.095*i,.025,.113))
    "ammo":
     var a:=_mount("token",bag_items,Vector3(.151+.026*float(i%5),.041,-.146+.043*float(i/5)))
     a.rotation.x=-PI/2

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
   courier.hide();car.show()
   car.position=CAR_ENTRY;courier.position=Vector3(1.82,.017,.93);courier.rotation.y=0.0
   if walking and walking.has_animation(&"carry_walk"):walking.play(&"carry_walk",.11,.86)
   _sound("vehicle",CAR_STOP,-9.0)
  "knock":
   car.show();car.position=CAR_STOP;courier.show();courier.position=MARK;courier.rotation.y=0.0
   _door(false)
   if walking:walking.stop()
   bag_lid.rotation.x=0.;bag_lid.scale=Vector3.ONE;bag_items.hide();last_knock=-7.
   bag.position=Vector3(-.250,.833,-.201)
  "open":
   car.show();car.position=CAR_STOP;courier.show();courier.position=MARK;courier.rotation.y=0.0
   _door(true)
   if walking:walking.stop()
   var u:=_tween("bag")
   u.tween_property(bag,"position",Vector3(0,.806,-.472),.41)
   u.parallel().tween_property(bag,"rotation:x",.15,.41)
   u.tween_callback(func():_sound("zip",MARK+Vector3.UP,-7.0);bag_items.show())
   u.tween_property(bag_lid,"rotation:x",-1.68,.57)
   u.parallel().tween_property(bag_lid,"scale:z",.72,.57)
  "leave":
   bag_items.hide();_door(false)
   bag_lid.rotation.x=0.;bag_lid.scale=Vector3.ONE;bag.rotation.x=0.;bag.position=Vector3(-.250,.830,-.196)
   if walking and walking.has_animation(&"carry_walk"):walking.play(&"carry_walk",.12,.96)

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
 bag.rotation.z=sin(clock*3.0)*.014

func _process(dt:float)->void:
 clock+=dt
 if not is_instance_valid(courier):return
 var e:=clock-phase_start
 _stream()
 match delivery_phase:
  "approach":
   var tick:=stage_progress*5.0 if stage_progress>=0.0 else e
   var f:=clampf(tick/1.5,0.,1.)
   car.position=CAR_ENTRY.lerp(CAR_STOP,smoothstep(0.,1.,f))
   courier.visible=tick>=1.4
   var start:=Vector3(1.75,.016,.91)
   var a:=clampf((tick-1.4)/3.6,0.,1.)
   courier.position=start.lerp(MARK,a)
   var d:=MARK-start
   courier.rotation.y=atan2(-d.x,-d.z) if a<.94 else lerp_angle(atan2(-d.x,-d.z),0.0,(a-.94)/.06)
   bag.position=Vector3(-.233,.820+.022*sin(e*8.1),-.194)
   if courier.visible and int(e/.46)!=last_step:
    last_step=int(e/.46);_sound("step_%d"%(last_step%3),courier.position,-13.)
  "knock":
   _idle_character(e,true)
   if e-last_knock>=4.35:last_knock=e;_sound("knock",DOOR_AT+Vector3(.40,1.16,.038),-2.)
  "open":_idle_character(e,false)
  "leave":
   var target:=Vector3(1.74,.016,.93)
   var f:=clampf(e/3.5,0.,1.);courier.position=phase_from.lerp(target,f)
   var d:=target-phase_from
   courier.rotation.y=atan2(-d.x,-d.z);courier.visible=f<1.0
   if e>=3.3:
    car.rotation.y=0.;car.position=CAR_STOP.lerp(CAR_ENTRY,clampf((e-3.3)/2.,0.,1.))
    if e>=5.3:car.hide()
