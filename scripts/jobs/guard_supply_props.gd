extends Node3D
## Presentation only. Inventory/fees/courier deadlines belong to the shift controller.
const CourierMotion=preload("res://scripts/jobs/guard_courier_motion.gd")
const ART:="res://assets/jobs/guard/supply/"
const SONIC:="res://assets/audio/jobs/guard/supply/"
const RADIO_DISPATCH=[
 preload(SONIC+"thrashers_nasa_01.ogg"),
 preload(SONIC+"thrashers_nasa_02.ogg"),
 preload(SONIC+"thrashers_nasa_03.ogg"),
]
static var last_radio_index:int=-1
const JUG_AT:=Vector3(2.32,.024,-3.39)
const CAB_AT:=Vector3(2.05,1.22,-4.27)
const AMMO_AT:=Vector3(.55,.680,-3.588)
const PHONE_AT:=Vector3(-.72,.811,-3.90)
const RADIO_AT:=Vector3(.77,.809,-4.05)
const RADIO_FACE:=RADIO_AT+Vector3(.04,.103,.08)
const FOOD_AT:=Vector3(2.36,.028,-1.78)
const BATTERY_AT:=CAB_AT+Vector3(.112,.482,0.)
const FLASHLIGHT_AT:=CAB_AT+Vector3(-.102,.506,0.)
const PORTION_AT:=Vector3(1.635,.029,-1.35)
const REAR_OFFSET:=Vector3(0,0,2.0)
const DOOR_AT:=Vector3(-.374,.103,-2.938)+REAR_OFFSET
const DOOR_SCALE_X:=1.25
const DOOR_FACE:=DOOR_AT+Vector3(.371,1.012,-.038)
const COURT_AT:=Vector3(0,0,-2.765)+REAR_OFFSET
const MARK:=Vector3(.055,.016,-2.404)+REAR_OFFSET
const PEEK_MARK:=Vector3(.055,.016,-1.842)+REAR_OFFSET
const CAR_STOP:=Vector3(2.70,.012,2.25)+REAR_OFFSET
const PRESENT_MARK:=Vector3(.055,.016,-1.34)+REAR_OFFSET
const PRESENT_BAG:=Vector3(.055,.715,-1.99)+REAR_OFFSET
const CARRY_FRONT:=Vector3(0,.847,-.448)
const CARRY_SIDE:=Vector3(-.386,.781,.093)
const CAR_EXIT:=Vector3(2.29,.016,1.20)+REAR_OFFSET
const CAR_ENTRY:=Vector3(10.25,.012,2.25)+REAR_OFFSET
const QUARRY_CAR_ENTRY:=Vector3(7.10,.012,2.25)+REAR_OFFSET
const VEHICLE_GATE_NORTH:=Vector3(7.75,0.,3.13)
const VEHICLE_GATE_SOUTH:=Vector3(7.75,0.,5.60)
const KETTLE_FILL:=Vector3(1.290,.940,-4.082)
const POSE:={
 "water":[Vector3(1.76,.961,-3.08),Vector3(2.225,.481,-3.36),48.0],
 "refill":[Vector3(.95,1.421,-3.618),Vector3(1.42,.975,-4.054),49.0],
 "tea":[Vector3(1.98,1.794,-3.42),Vector3(2.05,1.54,-4.11),45.0],
 "coffee":[Vector3(1.98,1.490,-3.42),Vector3(2.05,1.32,-4.11),45.0],
 "food":[Vector3(1.79,.76,-1.63),FOOD_AT+Vector3(.05,.07,.07),50.0],
 "feed":[Vector3(.97,1.08,-1.52),PORTION_AT+Vector3.UP*.12,53.0],
 "battery":[Vector3(1.95,1.98,-3.69),BATTERY_AT+Vector3(-.075,.035,0.),38.0],
 "ammo":[Vector3(.55,1.195,-3.07),Vector3(.55,.710,-3.177),50.0],
 "phone":[Vector3(-.72,1.345,-3.25),Vector3(-.72,.886,-3.90),48.0],
 "radio":[Vector3(.75,1.29,-3.27),RADIO_FACE,46.0],
 "door":[Vector3(.019,1.448,-3.535)+REAR_OFFSET,Vector3(.080,1.192,-2.065)+REAR_OFFSET,61.0],
 "peek":[Vector3(.13,1.44,-3.095)+REAR_OFFSET,Vector3(.18,1.16,-1.80)+REAR_OFFSET,63.0],
 "bag":[Vector3(.091,1.636,-3.075)+REAR_OFFSET,Vector3(.055,.745,-1.99)+REAR_OFFSET,54.0],
 "bag_left":[Vector3(-.06,1.590,-3.10)+REAR_OFFSET,Vector3(-.09,.76,-1.99)+REAR_OFFSET,51.0],
 "bag_right":[Vector3(.14,1.666,-3.10)+REAR_OFFSET,Vector3(.19,.748,-1.99)+REAR_OFFSET,50.0],
 "delivery_approach":[Vector3(.13,1.44,-3.095)+REAR_OFFSET,Vector3(.47,1.16,-1.80)+REAR_OFFSET,65.0]
}
const SFX={
 "pickup":SONIC+"phone_pickup.ogg","dial":"res://assets/audio/jobs/guard/foley/phone_dial.ogg","zip":SONIC+"bag_zip.ogg",
 "knock":SONIC+"door_knock.ogg","can":SONIC+"metal_can.ogg","drawer":"res://assets/audio/sfx/door.ogg",
 "latch":"res://assets/audio/sfx/latch.ogg","door":"res://assets/audio/sfx/door.ogg",
 "cloth":"res://assets/audio/sfx/cloth.ogg","packet":"res://assets/audio/sfx/page.ogg",
 "water":"res://assets/audio/jobs/guard/kettle_pour_2.ogg","vehicle":"res://assets/audio/jobs/guard/road_car_1.ogg",
 "step_0":"res://assets/audio/street/step_stone_a.ogg","step_1":"res://assets/audio/street/step_stone_b.ogg",
 "step_2":"res://assets/audio/street/step_stone_c.ogg"
}
const FOLEY:="res://assets/audio/jobs/guard/foley/"
const HINGE_CUES={
 "front_door":"front","rear_door":"rear","window_left":"window","window_right":"window",
 "gate":"gate","vehicle_gate":"vehicle","cabinet":"cabinet"
}
const INTERACTION_CUES={
 "chair_sit":["chair_sit"],"chair_stand":["chair_stand"],"cloth":["res://assets/audio/sfx/cloth.ogg"],
 "breaker":["breaker_1","breaker_2","breaker_3"],"button":["button_1","button_2"],"terminal":["terminal_1","terminal_2"],
 "repair_open":["repair_open"],"repair_close":["repair_close"],"kettle_switch":["kettle_switch"],
 "drawer_open":["drawer_open"],"drawer_close_move":["drawer_close_move"],"drawer_contact":["drawer_contact"],
 "phone_hangup":["phone_hangup"],"jug_move":["jug_move"],"jug_set":["jug_set"]
}
const INTERACTION_FAMILIES={
 "chair_sit":"chair","chair_stand":"chair","cloth":"cloth",
 "breaker":"breaker","button":"button","terminal":"terminal","repair_open":"repair","repair_close":"repair",
 "kettle_switch":"kettle","drawer_open":"drawer","drawer_close_move":"drawer","drawer_contact":"drawer",
 "phone_hangup":"phone","jug_move":"jug","jug_set":"jug"
}
signal interaction_cue(key:String,index:int,at:Vector3)
var interaction_voices:Dictionary={}
var interaction_variant:Dictionary={}
var drawer_foley_open:=false
var jug_foley_raised:=false
var phone_foley_raised:=false
signal hinge_cue(key:String,phase:String)
var hinge_voices:Dictionary={}
var cabinet_foley_open:=false

var flashlight_shelf:Node3D
var battery_tray:Node3D
var stock:Dictionary={}
var shelves:Dictionary={}
var rendered_counts:Dictionary={}
var bag_stock:Dictionary={}
var scene_cache:Dictionary={}
var sound_cache:Dictionary={}
var speakers:Array[AudioStreamPlayer3D]=[]
var speaker_track:=0
# Assigned only by the guard table: quarry and other clients keep plain SFX.
var outside_audio_bus:StringName=&"SFX"
var mute:Callable
var jug:Node3D
var cap:MeshInstance3D
var cap_rest:=Transform3D.IDENTITY
var water_mesh:MeshInstance3D
var pour:MeshInstance3D
var tea_counter:Node3D
var tea_utensils:Node3D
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
var radio_voice:AudioStreamPlayer3D
var handset:Node3D
var dial:Node3D
var feeding:Node3D
var can_show:Node3D
var door:Node3D
var courier:Node3D
var courier_rig:Skeleton3D
var courier_skin:Node3D
var courier_motion:CourierMotion
var bag:Node3D
var bag_lid:Node3D
var car:Node3D
var car_door:Node3D
var contact_shadow:MeshInstance3D
var vehicle_shadow:MeshInstance3D
var rear_perimeter:Node3D
var vehicle_gate_leaves:Array[MeshInstance3D]=[]
var vehicle_gate_north:Node3D
var vehicle_gate_south:Node3D
var vehicle_gate_aperture:=0.
var _gate_motion_direction:=0
var _gate_contact_sent:=true
var car_wheels:Array[Node3D]=[]
var prior_car_pos:=Vector3.ZERO
var gait_distance:=0.0
var water_material:Material
var water_amount:=-1.0
var water_timer:=0.0
var water_normal:=Vector3.UP
var water_prev:=Vector3.UP
var water_slopes:=Vector3.ZERO
var water_points:Array[Vector3]=[]
var water_sides:Array[PackedVector3Array]=[]
# The exact plane orientation, not a quantized approximation, determines
# sorting/clipping. A stationary jug can reuse these projections as its
# fill amount changes during the pour.
var water_projection_normal:=Vector3.INF
var water_levels:=PackedFloat32Array()
var water_poly_dots:Array[PackedFloat64Array]=[]
var water_poly_limits:Array[Vector2]=[]
var water_projection_builds:=0
var water_geometry_builds:=0
var water_pending:=false
var rear_extensions:Node3D
var rear_environment_enabled:=true
var walk_present:=false
var walk_outside:=false
var walk_door_open:=false
var dog_door_open:=false
var court_detail_model:Node3D
var workshop_model:Node3D
var court_backdrop_model:Node3D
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
var grip_error_by_phase:Dictionary={}
var held_from:=Vector3.ZERO
var held_yaw:=0.0
var leaving_yaw:=0.0
var keeper_at_peek:=0.0
var threshold_breath:=0.0
var depot_fuel:PackedScene

func _mount(key:String,dest:Node3D,at:=Vector3.ZERO,turn:=0.0)->Node3D:
 if not scene_cache.has(key):scene_cache[key]=load("res://assets/jobs/guard/"+key+".glb" if key in ["flashlight-r29","battery-r29","battery-tray-r29"] else ART+key+".glb")
 var p:PackedScene=scene_cache[key]
 var n:=p.instantiate() as Node3D
 dest.add_child(n);n.position=at;n.rotation.y=turn
 return n

func _painted_wood(root:Node3D,key:String,metre_uv:float)->void:
 # Original geometry, hardware and pivots are untouched. The old striped
 # base image stretched especially on the door face; metre-space local
 # triplanar mapping uses the real 1.83m CC0 oak scan without stretching.
 var finish:=StandardMaterial3D.new()
 finish.resource_name="Warm satin oak wood · "+key
 finish.albedo_texture=load(ART+key+"_color.png")
 finish.normal_enabled=true
 finish.normal_texture=load(ART+"rear_door_paint_normal.png")
 finish.normal_scale=.25
 finish.roughness=1.
 finish.roughness_texture=load(ART+"rear_door_paint_rough.png")
 finish.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 finish.metallic=0.
 finish.uv1_triplanar=true
 finish.uv1_scale=Vector3.ONE*metre_uv
 finish.uv1_offset=Vector3(.32,.19,.28) if key=="rear_cabinet_paint" else Vector3(.06,.03,.06)
 finish.uv1_triplanar_sharpness=6.
 finish.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 for part:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  for surface in part.mesh.get_surface_count():
   var source:=part.get_active_material(surface)
   if source!=null and source.resource_name=="Faded grey green lacquer":
    part.set_surface_override_material(surface,finish)

# Rear central closure and two physical eastern gate leaves are authored in
# guard-world metres, not courier-local synthetic rails. Static root stays
# visible when rear peek temporarily culls the front yard.
func _mount_vehicle_gate()->void:
 rear_perimeter=_mount("vehicle-gate-r14",self)
 rear_perimeter.name="R14ClosedRearPerimeter"
 preload("res://scripts/jobs/guard_yard_finish_r12.gd").apply(rear_perimeter)
 vehicle_gate_north=Node3D.new();vehicle_gate_north.name="VehicleGateNorthHinge"
 vehicle_gate_south=Node3D.new();vehicle_gate_south.name="VehicleGateSouthHinge"
 add_child(vehicle_gate_north);add_child(vehicle_gate_south)
 vehicle_gate_north.position=VEHICLE_GATE_NORTH
 vehicle_gate_south.position=VEHICLE_GATE_SOUTH
 # Both leaves are independent hinged meshes, with actual corrugations,
 # diagonal bracing, lock hardware and no stationary dummy covering them.
 for part:MeshInstance3D in rear_perimeter.find_children("*","MeshInstance3D",true,false):
  var leaf_name:=String(part.name).to_lower()
  var hinge:Node3D
  if leaf_name.begins_with("r14 vehicle leaf north"):hinge=vehicle_gate_north
  elif leaf_name.begins_with("r14 vehicle leaf south"):hinge=vehicle_gate_south
  if not is_instance_valid(hinge):continue
  # The guard is sometimes constructed before its UI joins SceneTree.
  # Preserve the authored local pose without querying an invalid global.
  var pose:=part.transform
  var ancestor:=part.get_parent() as Node3D
  while ancestor!=self and is_instance_valid(ancestor):
   pose=ancestor.transform*pose
   ancestor=ancestor.get_parent() as Node3D
  assert(ancestor==self)
  part.owner=null;part.reparent(hinge,false)
  part.transform=hinge.transform.affine_inverse()*pose
  vehicle_gate_leaves.append(part)
 set_vehicle_gate_aperture(0.)

func set_vehicle_gate_aperture(aperture:float)->void:
 if not is_instance_valid(vehicle_gate_north) or not is_instance_valid(vehicle_gate_south):return
 var amount:=clampf(aperture,0.,1.)
 var prior:=vehicle_gate_aperture
 if is_equal_approx(prior,amount):return
 vehicle_gate_aperture=amount
 # North points +Z and swings toward +X; south points -Z and
 # swings to +X as well, both out of player and van interior lane.
 vehicle_gate_north.rotation.y=1.57*amount
 vehicle_gate_south.rotation.y=-1.57*amount
 var direction:=1 if amount>prior else -1
 var gate_pos:=Vector3(7.75,1.,4.36)
 if direction!=_gate_motion_direction:
  _gate_motion_direction=direction
  if direction>0:_gate_contact_sent=false
  hinge_start("vehicle_gate",direction>0,gate_pos,-15.)
 if direction<0 and amount<=.001 and not _gate_contact_sent:
  # Emit once on actual panel contact, never on every aperture update.
  _gate_contact_sent=true
  hinge_contact("vehicle_gate",gate_pos,-11.)

func _car_entry()->Vector3:return CAR_ENTRY if is_instance_valid(vehicle_gate_north) else QUARRY_CAR_ENTRY

func _mark_room(root:Node)->void:
 if root is VisualInstance3D:root.layers|=1<<17
 for child:Node in root.get_children():_mark_room(child)

func _warm_cabinet(root:Node3D)->void:
 var finish:=StandardMaterial3D.new()
 finish.resource_name="Oiled antique oak"
 finish.albedo_color=Color.WHITE
 finish.albedo_texture=load(ART+"oak-r11-color.png")
 finish.normal_enabled=true;finish.normal_texture=load(ART+"rear_door_paint_normal.png")
 finish.normal_scale=.26;finish.roughness=.85
 finish.roughness_texture=load(ART+"rear_door_paint_rough.png")
 finish.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 finish.uv1_triplanar=true;finish.uv1_scale=Vector3.ONE*.78
 finish.uv1_triplanar_sharpness=6.
 finish.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 var recessed:=finish.duplicate() as StandardMaterial3D
 recessed.albedo_texture=load(ART+"oak-r11-recess.png")
 for part:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  for surface in part.mesh.get_surface_count():
   var source:=part.get_active_material(surface)
   if source!=null and source.resource_name in ["Faded grey green lacquer","Aged honey pine","Cabinet warm oak","Worn honey oak"]:
    part.set_surface_override_material(surface,recessed if source.resource_name=="Faded grey green lacquer" else finish)

func _node3d(root:Node3D,key:String)->Node3D:
 if root.name==StringName(key):return root
 return root.find_child(key,true,false) as Node3D

func setup(parent:Node3D,anchor:Dictionary={})->void:
 if get_parent()==null:parent.add_child(self)
 name="GuardSupplyPresentation"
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
 tea_counter=load("res://assets/jobs/guard/keeper-tea-counter-r11.glb").instantiate() as Node3D
 add_child(tea_counter);tea_counter.position=Vector3(1.765,0.,-4.04)
 _mark_room(tea_counter);_warm_cabinet(tea_counter)
 tea_utensils=load("res://assets/jobs/guard/keeper-tea-utensils-r11.glb").instantiate() as Node3D
 add_child(tea_utensils);tea_utensils.position=tea_counter.position;_mark_room(tea_utensils);_warm_cabinet(tea_utensils)
 cabinet=_mount("cabinet-r11",self,CAB_AT)
 _warm_cabinet(cabinet)
 if ResourceLoader.exists("res://assets/jobs/guard/battery-tray-r29.glb"):
  battery_tray=_mount("battery-tray-r29",self,BATTERY_AT);_mark_room(battery_tray)
 if ResourceLoader.exists("res://assets/jobs/guard/flashlight-r29.glb"):
  flashlight_shelf=_mount("flashlight-r29",self,FLASHLIGHT_AT,PI/2);_mark_room(flashlight_shelf)
 cabinet_door=_node3d(cabinet,"CabinetDoor")
 tea_box=_mount("tea_carton",cabinet,Vector3(0,.250,-.004))
 coffee_box=_mount("coffee_carton",cabinet,Vector3(0,.028,-.004))
 tea_lid=_node3d(tea_box,"CartonLid");coffee_lid=_node3d(coffee_box,"CartonLid")
 drawer=_mount("drawer-r11",self,AMMO_AT);_warm_cabinet(drawer)
 phone=_mount("phone-r11",self,PHONE_AT,-.15)
 handset=_node3d(phone,"Handset");dial=_node3d(phone,"NumberplateStage")
 radio=_mount("radio-r11",self,RADIO_AT,-.26)
 _prepare_radio_voice()
 var bulb:=_node3d(radio,"RadioLamp")
 if bulb:
  var lenses:=bulb.find_children("*","MeshInstance3D",true,false)
  if not lenses.is_empty():
   var lens:=lenses.front() as MeshInstance3D
   radio_lamp=lens.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
   radio_lamp.emission=Color("#ffa841")
   lens.set_surface_override_material(0,radio_lamp)
 feeding=_mount("portion",self,PORTION_AT);feeding.hide()
 can_show=_mount("can",self);can_show.hide()
 door=_mount("door",self,DOOR_AT)
 door.scale.x=DOOR_SCALE_X
 _painted_wood(door,"rear_door_paint",.54645)
 court=_mount("court",self,COURT_AT)
 court_detail_model=_mount("court_detail",self,COURT_AT)
 _mount_vehicle_gate()
 # Replace original coarse bicycle/rack/bench meshes BEFORE walk collision
 # is built. Keep the actual concrete hardstanding and living vegetation.
 for old:MeshInstance3D in court_detail_model.find_children("*","MeshInstance3D",true,false):
  var title:=String(old.name).to_lower().replace("_"," ")
  var bicycle_group:=title.contains("west tool and bicycle hardstanding") and not title.contains("concrete")
  if bicycle_group or title.contains("west sheltered maintenance rack") or title.contains("west wall side workbench"):
   old.free()
 workshop_model=_mount("workshop-r13",court_detail_model)
 workshop_model.name="AuthoredWorkshopEquipmentR13"
 court_backdrop_model=_mount("court_backdrop",self,COURT_AT)
 rear_extensions=_mount("rear_yard_extensions",self,COURT_AT)
 rear_extensions.name="RearServiceDistrict"
 rear_extensions.hide()
 # Distant blocks and canopy contribute silhouette, but do not consume
 # mobile directional-shadow submissions. Near lanes retain real shadows.
 for part:MeshInstance3D in rear_extensions.find_children("*","MeshInstance3D",true,false):
  var label:=String(part.name).to_lower()
  if "distant" in label or not ("brick" in label or "concrete" in label or "roof" in label or "bark" in label):
   part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 court_light=OmniLight3D.new();court_light.name="ServiceDoorEnamelLamp"
 court_light.position=Vector3(0.,2.025,-.71);court_light.omni_range=2.9
 court_light.light_color=Color("#ffe0b0");court_light.light_energy=.78
 court_light.omni_attenuation=1.35;court_light.shadow_enabled=false
 add_child(court_light)
 _setup_courier()
 pour=MeshInstance3D.new();pour.name="ContinuousRefill";pour.mesh=ImmediateMesh.new()
 var liquid:=StandardMaterial3D.new();liquid.albedo_color=Color("#9bbbb9b0")
 liquid.roughness=.21;liquid.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 liquid.cull_mode=BaseMaterial3D.CULL_DISABLED
 pour.material_override=liquid;pour.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 pour.hide();add_child(pour)
 _load_delivery_audio()
 _bag_units({"water":1,"tea":10,"coffee":5,"food":5,"ammo":20,"battery":3})
 bag_items.hide()
 sync({});show_delivery("idle")

## The very same courier, van, door, bag and motion on a smaller depot.
## No second rig, phase timeline or duplicate guard-only scene geometry.
func setup_quarry(parent:Node3D,at:Vector3,phone_world:Vector3,fuel:PackedScene,muted:Callable)->void:
 parent.add_child(self);position=at;depot_fuel=fuel;mute=muted
 name="QuarrySupplyPresentation"
 phone=_mount("phone",self,to_local(phone_world),-.38)
 handset=_node3d(phone,"Handset");dial=_node3d(phone,"NumberplateStage")
 door=_mount("door",self,DOOR_AT)
 door.scale.x=DOOR_SCALE_X
 _painted_wood(door,"rear_door_paint",.54645)
 _setup_courier()
 _load_delivery_audio()
 _bag_units({"diesel":1,"food":5})
 bag_items.hide();show_delivery("idle")

func _lower_phone()->void:
 if not is_instance_valid(handset):return
 var moved:=phone_foley_raised or handset.position.distance_to(Vector3(0,.114,-.048))>.005
 phone_foley_raised=false
 var u:=_tween("phone")
 u.tween_property(handset,"position",Vector3(0,.114,-.048),.32)
 u.parallel().tween_property(handset,"rotation:z",0.,.32)
 if is_instance_valid(dial):u.parallel().tween_property(dial,"rotation:y",0.,.32)
 if moved:u.parallel().tween_callback(play_interaction.bind("phone_hangup",phone.position,-10.)).set_delay(.32)

func depot_phone(lifted:bool)->void:
 if not is_instance_valid(handset):return
 if not lifted:_lower_phone();return
 if not phone_foley_raised:_sound("pickup",phone.position)
 phone_foley_raised=true
 var u:=_tween("phone")
 u.tween_property(handset,"position",Vector3(-.034,.201,.015) if lifted else Vector3(0,.114,-.048),.37 if lifted else .32)
 u.parallel().tween_property(handset,"rotation:z",-.44 if lifted else 0.,.37 if lifted else .32)
 if lifted:
  u.tween_callback(func():_sound("dial",phone.position))
  u.tween_property(dial,"rotation:y",-.93,.20)
  u.tween_property(dial,"rotation:y",0.0,.32)

func _load_delivery_audio()->void:
 for key:String in SFX:
  var path:String=SFX[key]
  if ResourceLoader.exists(path):sound_cache[key]=load(path)
 for key:String in HINGE_CUES:
  var stem:String=HINGE_CUES[key]
  for phase:String in ["open","close_move","latch"]:
   var id:=stem+"_"+phase
   if not sound_cache.has(id):sound_cache[id]=load(FOLEY+id+".ogg")
  # Dedicated finite voices prevent an unrelated courier footstep from
  # interrupting the door swing. No loops or idle processing.
  var voice:=AudioStreamPlayer3D.new();voice.name="HingeFoley_"+key
  voice.unit_size=1.5;voice.max_distance=12.;add_child(voice);hinge_voices[key]=voice

 for key:String in INTERACTION_CUES:
  for id:String in INTERACTION_CUES[key]:
   if not sound_cache.has(id):sound_cache[id]=load(id if id.begins_with("res://") else FOLEY+id+".ogg")
  var family:String=INTERACTION_FAMILIES[key]
  if not interaction_voices.has(family):
   var voice:=AudioStreamPlayer3D.new();voice.name="InteractionFoley_"+family
   voice.unit_size=1.5;voice.max_distance=9.;add_child(voice);interaction_voices[family]=voice

## A physical one-shot at the prop location, separate from the pooled delivery
## sounds. Variants rotate without immediate repetition; no idle loops.
func play_interaction(key:String,p:Vector3,db:float=-10.,outdoors:=false)->void:
 if not INTERACTION_CUES.has(key) or (mute.is_valid() and bool(mute.call())):return
 var voice:AudioStreamPlayer3D=interaction_voices.get(INTERACTION_FAMILIES[key])
 if not is_instance_valid(voice) or not voice.is_inside_tree():return
 var clips:Array=INTERACTION_CUES[key]
 var index:int=posmod(int(interaction_variant.get(key,-1))+1,clips.size())
 var stream:AudioStream=sound_cache.get(clips[index])
 if stream==null:return
 interaction_variant[key]=index
 voice.stop();voice.stream=stream;voice.position=p
 voice.bus=outside_audio_bus if outdoors else &"SFX"
 voice.volume_db=db;voice.pitch_scale=1.;voice.play()
 interaction_cue.emit(key,index,p)

func hinge_start(key:String,opening:bool,p:Vector3,db:float)->void:
 _hinge_sound(key,"open" if opening else "close_move",p,db)

func hinge_contact(key:String,p:Vector3,db:float)->void:
 _hinge_sound(key,"latch",p,db)

func _hinge_sound(key:String,phase:String,p:Vector3,db:float)->void:
 if mute.is_valid() and bool(mute.call()):return
 var voice:AudioStreamPlayer3D=hinge_voices.get(key)
 if not is_instance_valid(voice) or not voice.is_inside_tree():return
 var stream:AudioStream=sound_cache.get(String(HINGE_CUES[key])+"_"+phase)
 if stream==null:return
 voice.stop();voice.stream=stream;voice.position=p
 voice.bus=outside_audio_bus if key in ["gate","vehicle_gate"] else &"SFX"
 voice.volume_db=db;voice.pitch_scale=1.;voice.play()
 hinge_cue.emit(key,phase)

func _setup_courier()->void:
 courier=Node3D.new();courier.name="DepotCourierBody";add_child(courier)
 courier_skin=_mount("courier_rebound",courier,Vector3.ZERO,PI*.5)
 var skeletons:=courier_skin.find_children("*","Skeleton3D",true,false)
 if not skeletons.is_empty():
  courier_rig=skeletons.front() as Skeleton3D
  courier_motion=CourierMotion.new()
  courier_motion.setup(courier_rig)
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

func _contact_shadow(size:Vector2)->MeshInstance3D:
 var node:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=size;node.mesh=plane
 var material:=ShaderMaterial.new();var shader:=Shader.new()
 shader.code="shader_type spatial;render_mode unshaded,blend_mix,depth_draw_never,cull_disabled;void fragment(){float r=length((UV-vec2(.5))*2.0); ALBEDO=vec3(.045,.047,.039); ALPHA=.48*(1.-smoothstep(.15,1.0,r));}"
 material.shader=shader;node.material_override=material;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.hide();return node

func set_radio_active(active:bool)->void:
 if radio_lamp:
  radio_lamp.emission_enabled=active
  radio_lamp.emission_energy_multiplier=1.5 if active else 0.0

func set_power(live:bool,night_darkness:float,local_circuit:=false)->void:
 powered=live;darkness=clampf(night_darkness,0.0,1.0)
 if court_light and not local_circuit:court_light.light_energy=(.27+darkness*.82) if powered else 0.0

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
   "battery":
    if not is_instance_valid(battery_tray) or not ResourceLoader.exists("res://assets/jobs/guard/battery-r29.glb"):return
    base=battery_tray;model="battery-r29"
  var parent:=Node3D.new();parent.name=key.capitalize()+"Stock"
  base.add_child(parent);shelves[key]=parent
  for i in {"tea":10,"coffee":5,"food":5,"ammo":20,"battery":3}[key]:
   var at:=Vector3.ZERO
   match key:
    "tea":at=Vector3(-.108+float(i%5)*.054,.009,-.035+.067*float(i/5))
    "coffee":at=Vector3(-.124+i*.062,.009,0)
    "food":at=FOOD_AT+Vector3((i%2)*.091,0,float(i/2)*.086)
    "battery":at=Vector3(-.042+.042*i,.012,0.)
    "ammo":at=Vector3(-.113+float(i%5)*.049,.011,-.078+float(i/5)*.048)
   var unit:=_mount(model,parent,at)
   _mark_room(unit)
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
 _rebuild("battery",clampi(int(stock.get("battery",0)),0,3))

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

func _project_water(n:Vector3)->void:
 if water_projection_normal==n:return
 water_projection_normal=n
 water_projection_builds+=1
 water_levels.resize(water_points.size())
 for i in water_points.size():water_levels[i]=water_points[i].dot(n)
 water_levels.sort()
 water_poly_dots.clear()
 water_poly_limits.clear()
 for poly:PackedVector3Array in water_sides:
  var dots:=PackedFloat64Array();dots.resize(poly.size())
  var lo:=INF;var hi:=-INF
  for i in poly.size():
   var dot:=poly[i].dot(n);dots[i]=dot
   lo=minf(lo,dot);hi=maxf(hi,dot)
  water_poly_dots.append(dots)
  water_poly_limits.append(Vector2(lo,hi))

func _render_water()->void:
 water_pending=false
 if water_points.is_empty() or not water_mesh or water_amount<=.01:return
 var n:=water_normal.normalized()
 _project_water(n)
 var samples:=water_levels
 var index:=clampf(water_amount/5000.,0.,1.)*float(samples.size()-1)
 var level:=lerpf(samples[int(index)],samples[mini(int(index)+1,samples.size()-1)],index-floorf(index))
 if water_amount>=4999.9:level=samples[-1]+.016
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var cut:=PackedVector3Array()
 for k in water_sides.size():
  var bounds:=water_poly_limits[k]
  if bounds.x>level:continue
  var poly:=water_sides[k]
  var clip:=poly
  if bounds.y>level:
   clip=PackedVector3Array()
   var dots:=water_poly_dots[k]
   for i in poly.size():
    var a:=poly[i];var b:=poly[(i+1)%poly.size()]
    var da:=dots[i]-level;var db:=dots[(i+1)%poly.size()]-level
    if da<=0.:clip.append(a)
    if (da<=0.)!=(db<=0.):
     var x:=a.lerp(b,da/(da-db));clip.append(x);cut.append(x)
  for j in range(1,clip.size()-1):
   st.add_vertex(clip[0]);st.add_vertex(clip[j]);st.add_vertex(clip[j+1])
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
 water_geometry_builds+=1

func _water_tick(dt:float)->void:
 if not water_mesh or not water_mesh.visible:return
 var up:=jug.global_basis.inverse()*Vector3.UP
 water_slopes=water_slopes*exp(-dt*5.0)+(water_prev-up)*.8
 water_prev=up
 var next:Vector3=(up+water_slopes*.30).normalized()
 water_timer+=dt
 if water_timer>=.065 and next.distance_to(water_normal)>.003:
  water_timer=0.;water_normal=next
  # The refill Tween changes the amount at the end of this same frame.
  # Submit one final surface for that exact orientation and fill, not two
  # meshes (the first is never displayed). If no amount update occurred,
  # the deferred fallback still submits the slosh geometry before drawing.
  if running_refill and pour.visible:
   if not water_pending:
    water_pending=true
    _flush_water.call_deferred()
  else:_render_water()

func _flush_water()->void:
 if water_pending:_render_water()

func camera_pose(key:String)->Transform3D:
 var k:Array=POSE.get(key,POSE.door)
 return Transform3D(Basis.looking_at(k[1]-k[0],Vector3.UP),k[0])

func camera_fov(key:String)->float:
 return float(POSE.get(key,POSE.door)[2])

func hit(c:Camera3D,at:Vector2)->String:
 var points:Dictionary={"phone":PHONE_AT+Vector3.UP*.062,"water":JUG_AT+Vector3.UP*.160,
 "tea":CAB_AT+Vector3(0,.32,.11),"coffee":CAB_AT+Vector3(0,.10,.11),
 "battery":BATTERY_AT+Vector3.UP*.04,"ammo":AMMO_AT+Vector3(0,.046,.138),"food":FOOD_AT+Vector3(.05,.024,.052),
 "radio":RADIO_FACE,
 "door":DOOR_FACE}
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
 a.bus=outside_audio_bus if key in ["vehicle","knock"] or key.begins_with("step_") else &"SFX"
 a.global_position=to_global(p);a.stream=stream;a.volume_db=db;a.pitch_scale=1.0;a.play()

## A separate voice follows the physical radio, rather than a pooled player
## that unrelated prop foley can steal during a transmission.
static func pick_radio(watch_seed:int,wave_begin:float,previous:int)->int:
 var sample_hash:=hash(["thrashers-nasa-preview",watch_seed,wave_begin])
 var index:=posmod(sample_hash,RADIO_DISPATCH.size() if previous<0 else RADIO_DISPATCH.size()-1)
 if previous>=0 and index>=previous:index+=1
 return index

# Mount the physical dispatch voice together with the other foley nodes.
# The stream is still selected per real dispatch; no audio starts while loading.
func _prepare_radio_voice()->void:
 if is_instance_valid(radio_voice) or not is_instance_valid(radio):return
 radio_voice=AudioStreamPlayer3D.new()
 radio_voice.name="ThrashersDispatch"
 radio_voice.unit_size=1.5
 radio_voice.max_distance=9.
 radio_voice.volume_db=-5.
 if AudioServer.get_bus_index(&"SFX")>=0:radio_voice.bus=&"SFX"
 radio.add_child(radio_voice)

func play_radio_warning(watch_seed:int,wave_begin:float)->void:
 var index:=pick_radio(watch_seed,wave_begin,last_radio_index)
 last_radio_index=index
 var stream:AudioStream=RADIO_DISPATCH[index]
 _prepare_radio_voice()
 if not is_instance_valid(radio_voice):return
 radio_voice.stream=stream
 if not mute.is_valid() or not bool(mute.call()):radio_voice.play()
 set_radio_active(true)
 var transmission:=_tween("radio_tx")
 transmission.tween_interval(stream.get_length())
 transmission.tween_callback(set_radio_active.bind(false))

func animate_action(action:String)->void:
 if not is_instance_valid(jug):return
 if action=="close":
  last_inspect=""
  _set_stock_visibility()
  if not running_refill:
   var jug_moved:=jug_foley_raised or jug.position.distance_to(JUG_AT)>.005
   jug_foley_raised=false
   var lowered:=_tween("jug")
   lowered.tween_property(jug,"position",JUG_AT,.42)
   lowered.parallel().tween_property(jug,"rotation",Vector3(0,-.22,0),.42)
   if jug_moved:lowered.parallel().tween_callback(play_interaction.bind("jug_set",JUG_AT,-13.)).set_delay(.42)
  var cabinet_was_open:=cabinet_foley_open
  var cabinet_moving:=absf(cabinet_door.rotation.y)>.005
  cabinet_foley_open=false
  if cabinet_was_open:hinge_start("cabinet",false,CAB_AT,-13.)
  var cabinet_close:=_tween("cab")
  cabinet_close.tween_property(cabinet_door,"rotation:y",0.0,.38)
  cabinet_close.parallel().tween_property(tea_lid,"rotation:x",0.0,.36)
  cabinet_close.parallel().tween_property(coffee_lid,"rotation:x",0.0,.36)
  cabinet_close.parallel().tween_property(tea_box,"position:z",-.004,.40)
  cabinet_close.parallel().tween_property(coffee_box,"position:z",-.004,.40)
  if cabinet_moving or cabinet_was_open:cabinet_close.parallel().tween_callback(hinge_contact.bind("cabinet",CAB_AT,-12.)).set_delay(.38)
  var drawer_moved:=drawer_foley_open or drawer.position.distance_to(AMMO_AT)>.005
  drawer_foley_open=false
  if drawer_moved:play_interaction("drawer_close_move",AMMO_AT,-12.)
  var d:=_tween("drawer");d.tween_property(drawer,"position",AMMO_AT,.35)
  if drawer_moved:d.parallel().tween_callback(play_interaction.bind("drawer_contact",AMMO_AT,-10.)).set_delay(.35)
  _lower_phone()
  return
 last_inspect=action
 _set_stock_visibility()
 match action:
  "water":
   if running_refill:return
   if not jug_foley_raised:play_interaction("jug_move",JUG_AT,-13.)
   jug_foley_raised=true
   var u:=_tween("jug");u.tween_property(jug,"position",JUG_AT+Vector3(-.095,.272,.018),.72)
   u.parallel().tween_property(jug,"rotation",Vector3(.12,-.50,.17),.72)
  "refill":_refill()
  "tea","coffee":
   if not cabinet_foley_open:
    cabinet_foley_open=true;hinge_start("cabinet",true,CAB_AT,-12.)
   var u:=_tween("cab")
   u.tween_property(cabinet_door,"rotation:y",-1.60,.55)
   u.parallel().tween_property(tea_lid,"rotation:x",-1.02,.54)
   u.parallel().tween_property(coffee_lid,"rotation:x",-1.12,.54)
   var selected_box:Node3D=tea_box if action=="tea" else coffee_box
   u.parallel().tween_property(selected_box,"position:z",.080,.52)
   u.tween_callback(func():_sound("packet",CAB_AT))
  "ammo":
   if not drawer_foley_open:play_interaction("drawer_open",AMMO_AT,-11.)
   drawer_foley_open=true
   _tween("drawer").tween_property(drawer,"position",AMMO_AT+Vector3(0,0,.404),.52)
  "phone","phone_answer":
   if not phone_foley_raised:_sound("pickup",PHONE_AT)
   phone_foley_raised=true
   var u:=_tween("phone")
   u.tween_property(handset,"position",Vector3(-.034,.201,.015),.37)
   u.parallel().tween_property(handset,"rotation:z",-.44,.37)
   if action=="phone":
    u.tween_callback(func():_sound("dial",PHONE_AT))
    u.tween_property(dial,"rotation:y",-.93,.20)
    u.tween_property(dial,"rotation:y",0.0,.32)
  "phone_hangup":_lower_phone()
  "feed":
   _sound("can",FOOD_AT)
   can_show.position=FOOD_AT+Vector3(-.025,.26,.02);can_show.show()
   var lid:=_node3d(can_show,"CanLid")
   if lid:lid.rotation.x=0.
   var u:=_tween("feeding")
   if lid:u.tween_property(lid,"rotation:x",-1.65,.53)
   # Carry the can over the unoccupied aisle, not through the chair.
   u.tween_property(can_show,"position",Vector3(1.86,.63,-1.47),.32)
   u.tween_property(can_show,"position",feeding.position+Vector3(0,.19,.01),.61)
   u.parallel().tween_property(can_show,"rotation:z",1.20,.61)
   u.tween_callback(func():feeding.show())
   u.tween_interval(.68)
   u.tween_callback(func():can_show.hide();can_show.rotation=Vector3.ZERO)
   u.tween_interval(3.0);u.tween_callback(func():feeding.hide())
  "door_open","bag":
   _door(true)
  "door_close":_door(false)
  "knock":_sound("knock",DOOR_AT,-4.)
  "reload":_sound("latch",AMMO_AT,-8.0)

func _refill()->void:
 running_refill=true
 if not jug_foley_raised:play_interaction("jug_move",JUG_AT,-13.)
 jug_foley_raised=true
 var u:=_tween("jug")
 # Handless inspection: remove the molded cap, then aim into the now
 # inward-facing kettle spout (the lid is not a pretend open sink).
 var goal:=KETTLE_FILL+Vector3(-.347,.243,0)
 if is_instance_valid(cap) and cap.get_parent()==jug:
  cap.reparent(self,true)
  var cap_centre:=cap.get_aabb().get_center()
  var coaster:=Vector3(1.331,.826,-3.912)-cap.basis*cap_centre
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
 u.parallel().tween_callback(func():jug_foley_raised=false;play_interaction("jug_set",JUG_AT,-13.)).set_delay(.60)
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
 if not is_instance_valid(pour) or not pour.visible:return
 var run:ImmediateMesh=pour.mesh
 run.clear_surfaces();run.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 var start:=to_local(jug.to_global(Vector3(0,.352,0)))
 var target:=KETTLE_FILL
 for i in range(14):
  var a:=float(i)/14.;var b:=float(i+1)/14.
  var s:=start.lerp(target,a)+Vector3(0,.028*sin(a*PI),.003*sin(a*7.+clock*8.))
  var q:=start.lerp(target,b)+Vector3(0,.028*sin(b*PI),.003*sin(b*7.+clock*8.))
  var r:=lerpf(.0085,.0047,a)*(1.+.11*sin(clock*15.+a*14.))
  for j in range(7):
   var u:=TAU*float(j)/7.;var v:=TAU*float(j+1)/7.
   var l:=Vector3(cos(u)*r,0,sin(u)*r);var m:=Vector3(cos(v)*r,0,sin(v)*r)
   run.surface_add_vertex(s+l);run.surface_add_vertex(s+m);run.surface_add_vertex(q+l)
   run.surface_add_vertex(q+l);run.surface_add_vertex(s+m);run.surface_add_vertex(q+m)
 run.surface_end()

func _sync_rear_environment()->void:
 if not is_instance_valid(rear_extensions) or not is_instance_valid(door):return
 var wanted:bool=rear_environment_enabled and (walk_outside or door_goal<-.001 or absf(door.rotation.y)>.012)
 if rear_extensions.visible!=wanted:rear_extensions.visible=wanted

func set_door_peek(enabled:bool)->void:
 if door_peek==enabled:return
 door_peek=enabled
 if courier_motion:courier_motion.reset_stance()
 _door(prior_door)

func set_walk_door(open:bool)->void:
 if walk_door_open==open:return
 walk_door_open=open
 _door(prior_door)

func set_dog_door(open:bool)->void:
 if dog_door_open==open:return
 dog_door_open=open
 _door(prior_door)

func _door(open:bool)->void:
 prior_door=open
 var target:=-1.73 if open or walk_door_open or dog_door_open else -1.64 if door_peek else 0.
 if is_equal_approx(door_goal,target):return
 door_goal=target
 _sync_rear_environment()
 hinge_start("rear_door",target<door.rotation.y,DOOR_AT+Vector3(.4,1.,0.),-9.)
 var move:=_tween("door")
 move.tween_property(door,"rotation:y",target,.61)
 if is_zero_approx(target):move.tween_callback(hinge_contact.bind("rear_door",DOOR_AT+Vector3(.4,1.,0.),-7.))

func _bag_units(items:Dictionary)->void:
 var sig:=""
 var ids:=["diesel","food"] if depot_fuel else ["water","tea","coffee","food","ammo","battery"]
 for key in ids:sig+="%s:%s;"%[key,items.get(key,items.get("water_ml",0) if key=="water" else 0)]
 if bag_sig==sig:return
 bag_sig=sig;bag_stock=items.duplicate()
 if bag_items.get_child_count()>0:
  for part:Node in bag_items.get_children():
   var bits:=String(part.name).split("_");var key:String=bits[0];var index:=int(bits[1]);part.visible=index<=int(items.get(key,0))
  return
 for key in ids:
  var count:=int(items.get(key,items.get("water_ml",0) if key=="water" else 0))
  var cap_count:int={"diesel":1,"water":1,"tea":10,"coffee":5,"food":5,"ammo":20,"battery":3}[key]
  for i in clampi(count,0,cap_count):
   var unit:Node3D
   match key:
    "diesel":
     unit=depot_fuel.instantiate() as Node3D
     bag_items.add_child(unit);unit.position=Vector3(-.239,.034,-.107)
    "water":
     unit=_mount("jug",bag_items,Vector3(-.271,.105,-.188));unit.rotation.x=PI/2
    "tea":unit=_mount("tea_packet",bag_items,Vector3(-.065+.090*float(i%5),.028,-.091+.060*float(i/5)))
    "coffee":unit=_mount("coffee_packet",bag_items,Vector3(-.076+.093*i,.028,-.206))
    "food":unit=_mount("can",bag_items,Vector3(-.063+.094*i,.027,.103))
    "battery":
     if ResourceLoader.exists("res://assets/jobs/guard/battery-r29.glb"):unit=_mount("battery-r29",bag_items,Vector3(.375,.027,-.145+.034*float(i)))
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
 bag.scale=Vector3.ONE;bag.rotation=Vector3(0,PI,0);bag.position=CARRY_FRONT

func _placed_bag()->void:
 if bag.get_parent()!=self:bag.reparent(self,true)
 bag.scale=Vector3.ONE
 var u:=_tween("bag")
 u.tween_interval(.62)
 u.tween_callback(func():_sound("zip",PRESENT_BAG,-7.0);bag_items.show())
 u.tween_property(bag_lid,"rotation:x",-1.63,.57)

func show_delivery(phase:String,items:Dictionary={},progress:float=-1.0)->void:
 if not is_instance_valid(courier):return
 stage_progress=progress
 if phase=="open" and (phase!=delivery_phase or items!=bag_stock):_bag_units(items)
 if phase==delivery_phase:return
 phase_from=courier.position;phase_start=clock;delivery_phase=phase
 last_step=-1
 match phase:
  "idle":
   courier.hide();car.hide();bag_items.hide();_door(false);set_vehicle_gate_aperture(0.)
  "approach":
   courier.hide();car.show();_carry_bag()
   set_vehicle_gate_aperture(0.);car.rotation.y=PI;car.position=_car_entry();prior_car_pos=car.position;courier.position=CAR_EXIT;courier.rotation.y=0.0
   if car_door:car_door.rotation.y=0.
   if courier_motion:courier_motion.reset_stance()
   gait_distance=0.
   _sound("vehicle",CAR_STOP,-9.0)
  "knock":
   set_vehicle_gate_aperture(0.);car.show();car.position=CAR_STOP;courier.show();courier.position=_courier_doorstep();courier.rotation.y=0.0
   _door(false)
   if courier_motion:courier_motion.reset_stance()
   bag_lid.rotation.x=0.;bag_lid.scale=Vector3.ONE;bag_items.hide();last_knock=-7.;threshold_breath=0.
   _carry_bag()
   bag.position=CARRY_SIDE;bag.rotation.y=PI/2
  "open":
   set_vehicle_gate_aperture(0.);car.show();car.position=CAR_STOP;courier.show();courier.rotation.y=0.0
   _door(true)
   if courier_motion:courier_motion.reset_stance()
   _placed_bag()
  "leave":
   bag_items.hide();_door(false)
   _tween("bag").tween_property(bag_lid,"rotation:x",0.,.26)
   if bag.get_parent()!=courier:bag.reparent(courier,true)
   held_from=bag.position;held_yaw=bag.rotation.y;leaving_yaw=courier.rotation.y
   if courier_motion:courier_motion.reset_stance()

func gait_metrics()->Dictionary:
 if not courier_motion:return {}
 var result:Dictionary=courier_motion.metrics()
 result["unreachable_by_phase"]=grip_error_by_phase.duplicate()
 return result

func knock_surface_world()->Vector3:
 return door.to_global(Vector3(.432,1.10,.041))

func _courier_doorstep()->Vector3:
 return MARK.lerp(PEEK_MARK,smoothstep(0.,1.,keeper_at_peek))


func _step(s:bool)->void:
 if not s:return
 last_step+=1
 _sound("step_%d"%(last_step%3),courier.position,-13.)

func _process(dt:float)->void:
 if is_instance_valid(radio_voice) and radio_voice.playing and mute.is_valid() and bool(mute.call()):radio_voice.stop()
 _sync_rear_environment()
 clock+=dt
 if not is_instance_valid(courier):return
 var e:=clock-phase_start
 var prior_peek:=keeper_at_peek
 keeper_at_peek=move_toward(keeper_at_peek,1. if door_peek else 0.,dt/.40)
 _stream()
 _water_tick(dt)
 if contact_shadow:
  if contact_shadow.visible!=courier.visible:contact_shadow.visible=courier.visible
  if courier.visible:contact_shadow.position=Vector3(courier.position.x,.032,courier.position.z)
 if vehicle_shadow:
  if vehicle_shadow.visible!=car.visible:vehicle_shadow.visible=car.visible
  if car.visible:
   vehicle_shadow.position=Vector3(car.position.x,.023,car.position.z);vehicle_shadow.rotation.y=car.rotation.y
 if courier_motion:courier_motion.max_wrist_goal_error=0.
 match delivery_phase:
  "approach":
   var tick:=stage_progress*8.0 if stage_progress>=0.0 else e
   var gated:=is_instance_valid(vehicle_gate_north)
   var stop_time:=2.77 if gated else 2.20
   var walk_time:=3.70 if gated else 3.31
   var f:=clampf((tick-.64)/(stop_time-.64),0.,1.) if gated else clampf(tick/2.2,0.,1.)
   if gated:
    # Gate visibly opens first and remains fully clear until entire van
    # (including its bumper) has driven through the fixed jamb.
    set_vehicle_gate_aperture(smoothstep(0.,.59,tick)*(1.-smoothstep(2.40,3.04,tick)))
   car.position=_car_entry().lerp(CAR_STOP,smoothstep(0.,1.,f))
   _wheel_motion()
   if car_door:car_door.rotation.y=1.05*sin(PI*clampf((tick-(stop_time-.20))/1.50,0.,1.))
   courier.visible=tick>=stop_time
   var from_seat:=CAR_STOP+Vector3(-.30,.016,-.26)
   var dismount:=clampf((tick-stop_time)/(walk_time-stop_time),0.,1.)
   var a:=clampf((tick-walk_time)/(7.68-walk_time),0.,1.) if gated else clampf((tick-3.31)/4.21,0.,1.)
   var progress:=a*a*(3.-2.*a)
   var doorstep:=_courier_doorstep()
   courier.position=from_seat.lerp(CAR_EXIT,dismount) if tick<walk_time else CAR_EXIT.lerp(doorstep,progress)
   var d:=doorstep-CAR_EXIT
   courier.rotation.y=atan2(-d.x,-d.z) if a<.94 else lerp_angle(atan2(-d.x,-d.z),0.0,(a-.94)/.06)
   if courier_motion:
    var side:=smoothstep(.72,.99,a)
    if tick<walk_time:courier_motion.dismount(dismount)
    else:
     gait_distance=progress*d.length()
     _step(courier_motion.walk(gait_distance,smoothstep(0.,.10,a)*(1.-smoothstep(.92,1.,a))))
    bag.position=Vector3(0,lerpf(.69,.847,dismount),lerpf(.15,-.448,dismount)) if tick<3.31 else CARRY_FRONT.lerp(CARRY_SIDE,side)
    bag.position.y+=.010*cos(gait_distance/courier_motion.STRIDE*TAU*2.)*(1.-side)
    bag.rotation=Vector3(0,lerpf(PI,PI/2,side),.020*sin(gait_distance/courier_motion.STRIDE*TAU)*(1.-side))
    courier_motion.carry(bag,0.,side)
  "knock":
   var here:=_courier_doorstep()
   var crossing:=not is_equal_approx(keeper_at_peek,prior_peek)
   threshold_breath+=courier.position.distance_to(here)
   courier.position=here
   bag.position=CARRY_SIDE
   var can_knock:=not door_peek and keeper_at_peek<.01 and absf(door.rotation.y)<.13
   if courier_motion:
    if crossing:
     var blend:=sin(PI*keeper_at_peek)
     courier_motion.walk(threshold_breath,blend,-1. if door_peek else 1.)
     courier_motion.carry(bag,0.,1.)
    elif can_knock:courier_motion.knock(e,bag,knock_surface_world())
    else:courier_motion.greet(e,bag)
   var beat:=int(e/4.35)
   if can_knock and fposmod(e,4.35)>=.22 and last_knock<float(beat):
    last_knock=float(beat);_sound("knock",to_local(knock_surface_world()),-2.)
  "open":
   var q:=clampf(e/.82,0.,1.)
   var h:=smoothstep(0.,1.,q)
   courier.position=phase_from.lerp(PRESENT_MARK,h)
   var lift:=smoothstep(.09,.70,q)
   var rise:=Vector3(lerpf(CARRY_SIDE.x,CARRY_FRONT.x,lift),lerpf(CARRY_SIDE.y,CARRY_FRONT.y,lift)+.033*sin(PI*lift),lerpf(CARRY_SIDE.z,CARRY_FRONT.z,lift))
   var settle:=smoothstep(.67,1.,q)
   bag.position=(courier.position+rise).lerp(PRESENT_BAG,settle)
   bag.rotation=Vector3(0,lerpf(PI/2,PI,lift),0)
   if courier_motion:
    if q<1.:
     _step(courier_motion.walk(phase_from.distance_to(PRESENT_MARK)*h,smoothstep(0.,.10,q)*(1.-smoothstep(.91,1.,q)),-1.,settle))
    else:courier_motion.stand(clock,-.08,1.)
    courier_motion.carry(bag,lift,1.-lift)
  "leave":
   var tick:=stage_progress*6.0 if stage_progress>=0.0 else e
   var target:=CAR_EXIT
   var f:=clampf((tick-.47)/3.13,0.,1.)
   courier.position=phase_from.lerp(target,smoothstep(0.,1.,f))
   var d:=target-phase_from
   var turn:=smoothstep(.18,.58,tick)
   var pickup:=smoothstep(0.,.47,tick)
   courier.rotation.y=lerp_angle(leaving_yaw,atan2(-d.x,-d.z),turn)
   bag.position=held_from.lerp(CARRY_FRONT,pickup)
   bag.rotation=Vector3(0,lerp_angle(held_yaw,PI,pickup),0)
   if courier_motion:
    if tick<.47:courier_motion.stand(clock,-.08,1.-pickup)
    else:_step(courier_motion.walk(smoothstep(0.,1.,f)*d.length(),smoothstep(0.,.10,f)*(1.-smoothstep(.93,1.,f))))
    courier_motion.carry(bag,1.-smoothstep(.34,.47,tick))
   if tick>=3.55:
    if car_door:car_door.rotation.y=1.05*sin(PI*clampf((tick-3.55)/1.,0.,1.))
    courier.position=target.lerp(CAR_STOP+Vector3(-.30,.016,-.26),clampf((tick-3.55)/.85,0.,1.));courier.visible=tick<4.4
    if courier_motion:
     var q:=1.-clampf((tick-3.55)/.85,0.,1.)
     courier_motion.dismount(q)
     bag.position.y=lerpf(.69,.847,q);bag.position.z=lerpf(.15,-.448,q)
     courier_motion.carry(bag)
   var gated:=is_instance_valid(vehicle_gate_north)
   if gated:
    set_vehicle_gate_aperture(smoothstep(3.43,4.35,tick)*(1.-smoothstep(5.58,6.,tick)))
   if tick>=4.5:
    var arrive_outside:=5.76 if gated else 6.
    car.position=CAR_STOP.lerp(_car_entry(),smoothstep(0.,1.,clampf((tick-4.5)/(arrive_outside-4.5),0.,1.)));_wheel_motion()
    if tick>=6.0:car.hide()

 if courier_motion and courier.visible:
  grip_error_by_phase[delivery_phase]=maxf(grip_error_by_phase.get(delivery_phase,0.),courier_motion.max_wrist_goal_error)

func _wheel_motion()->void:
 var dist:=car.position.distance_to(prior_car_pos)
 for wheel in car_wheels:wheel.rotation.z-=dist/.32
 prior_car_pos=car.position
