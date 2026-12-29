extends Node3D
## Dressing lives inside the compact booth; no obstacle or glass in the yard sightlines.
const Glass=preload("res://scripts/jobs/guard_window_glass.gdshader")
const ZHUCHKA_HIGH:="res://assets/jobs/guard/zhuchka-rigged.glb"
const ZHUCHKA_LOW:="res://assets/jobs/guard/zhuchka-rigged-low.glb"
const ZhuchkaMotion=preload("res://scripts/jobs/zhuchka_motion.gd")
const ReleaseFace=preload("res://scripts/jobs/zhuchka_release_face.gd")
const GuardDogLight=preload("res://scripts/jobs/guard_dog_light.gd")
const RigidBatches=preload("res://scripts/jobs/guard_rigid_batches.gd")
const BEDDING_AT:=Vector3(2.10,-.014,-1.35)
const BED_AT:=BEDDING_AT+Vector3.UP*.042
const Bedding=preload("res://assets/jobs/guard/zhuchka-bed-bowl.glb")
const Dressing=preload("res://assets/jobs/guard/keeper-furnishings-r11.glb")
const SwitchLever=preload("res://assets/jobs/guard/keeper-switch-lever.glb")
const Portals=preload("res://scripts/jobs/guard_portals.gd")
var portals:Node3D
var glass:ShaderMaterial
var bulb:StandardMaterial3D
var console_tip:StandardMaterial3D
var off_marker:Node3D
var fur_profile:=0
var fur_reduced:=false
const FurSettings=preload("res://scripts/systems/guard_fur_settings.gd")
const FUR_NAMES:=["Шерсть: авто","Шерсть: низкая","Шерсть: высокая"]
var fill:OmniLight3D
var rear_fill:OmniLight3D
const INTERIOR_LIGHT_LAYER:=1<<17
var ceiling_fill:OmniLight3D
var ceiling_bulb:StandardMaterial3D
var ceiling_fixture:Node3D
var task_fixture:Node3D
var task_bulb:StandardMaterial3D
var keeper_details:Node3D
var wall_lamp:OmniLight3D
var wall_bulb:StandardMaterial3D
var porch_bulb:StandardMaterial3D
var ceiling_powered:=true
var _lamp_initialized:=false
var _lamp_mask:=-1
var _lamp_darkness:=INF

func mark_room(root:Node)->void:
 if not is_instance_valid(root):return
 # Static radio grille and cabinet metal share the original rigid parent;
 # the radio jewel and actual cabinet hinge/pull interactions stay separate.
 if root.name in ["radio-r11","cabinet-r11"]:RigidBatches.install(root,RigidBatches.ROOM_NAMES)
 if root is VisualInstance3D:root.layers=(root.layers&~1)|INTERIOR_LIGHT_LAYER
 for child:Node in root.get_children():mark_room(child)

func setup_keeper_details(set_mesh:Node3D)->void:
 var asset:=load("res://assets/jobs/guard/keeper-dressing-r12.glb") as PackedScene
 keeper_details=asset.instantiate() as Node3D
 keeper_details.name="KeeperLivedInDetails";add_child(keeper_details)
 var wall_glass:=keeper_details.find_child("WallLampGlass",true,false) as MeshInstance3D
 if wall_glass:
  wall_bulb=wall_glass.get_active_material(0).duplicate() as StandardMaterial3D
  wall_bulb.emission_enabled=true;wall_bulb.emission=Color("#ffc47c")
  wall_glass.set_surface_override_material(0,wall_bulb)
 var porch_glass:=set_mesh.find_child("PorchLens",true,false) as MeshInstance3D
 if porch_glass:
  porch_bulb=porch_glass.get_active_material(0).duplicate() as StandardMaterial3D
  porch_bulb.emission_enabled=true;porch_bulb.emission=Color("#ffc47a")
  porch_glass.set_surface_override_material(0,porch_bulb)
 wall_lamp=OmniLight3D.new();wall_lamp.name="FrontDoorWarmWallLamp"
 wall_lamp.position=Vector3(-1.38,1.82,-4.08)
 wall_lamp.omni_range=2.25;wall_lamp.omni_attenuation=1.15
 wall_lamp.light_color=Color("#ffd39d");wall_lamp.light_specular=.24
 wall_lamp.light_cull_mask=INTERIOR_LIGHT_LAYER;wall_lamp.shadow_enabled=false
 add_child(wall_lamp)

func setup_ceiling()->void:
 var asset:=load("res://assets/jobs/guard/keeper-caged-plafon-r11.glb") as PackedScene
 ceiling_fixture=asset.instantiate() as Node3D
 ceiling_fixture.name="EnamelCeilingPlafon"
 add_child(ceiling_fixture);ceiling_fixture.position=Vector3(-.05,2.445,-2.62)
 var shade_bulb:=ceiling_fixture.find_child("MilkGlassBulb",true,false) as MeshInstance3D
 if shade_bulb:
  ceiling_bulb=shade_bulb.get_active_material(0).duplicate() as StandardMaterial3D
  ceiling_bulb.emission_enabled=true;ceiling_bulb.emission=Color("#ffce88")
  shade_bulb.set_surface_override_material(0,ceiling_bulb)
 ceiling_fill=OmniLight3D.new();ceiling_fill.name="WarmPlafon"
 ceiling_fill.position=Vector3(-.05,2.148,-2.62)
 ceiling_fill.light_color=Color("#ffe0ac");ceiling_fill.omni_range=4.4
 ceiling_fill.omni_attenuation=.87;ceiling_fill.light_specular=.22
 ceiling_fill.shadow_enabled=false
 ceiling_fill.light_cull_mask=INTERIOR_LIGHT_LAYER
 add_child(ceiling_fill)
 var task:=load("res://assets/jobs/guard/keeper-anglepoise-r11.glb") as PackedScene
 task_fixture=task.instantiate() as Node3D
 task_fixture.name="WorkshopAnglepoise"
 add_child(task_fixture);task_fixture.position=Vector3(.66,.80,-4.20)
 var task_glass:=task_fixture.find_child("DeskGlassBulb",true,false) as MeshInstance3D
 if task_glass:
  task_bulb=task_glass.get_active_material(0).duplicate() as StandardMaterial3D
  task_bulb.emission_enabled=true;task_bulb.emission=Color("#ffd099")
  task_glass.set_surface_override_material(0,task_bulb)

var dog_light:Node3D
var dog:Node3D
var release_face:Node3D

func _plaque(text:String,at:Vector3,tint:Color,pixel:float)->Label3D:
 var l:=Label3D.new();l.position=at;l.rotation_degrees.y=90.0
 l.text=text;l.pixel_size=pixel;l.font_size=42;l.outline_size=0;l.modulate=tint
 l.alpha_cut=Label3D.ALPHA_CUT_DISCARD
 add_child(l);return l

func setup(set_mesh:Node3D,low_quality:bool)->void:
 _lamp_initialized=false
 glass=ShaderMaterial.new();glass.shader=Glass
 portals=Portals.new();portals.name="PhysicalCabinPortals";set_mesh.add_child(portals);portals.setup(set_mesh,glass)
 add_child(Dressing.instantiate())
 # New authored utility dressing already contains its fittings. Retain
 # actual interactable switch and existing functional dog/bed below.
 off_marker=SwitchLever.instantiate() as Node3D
 off_marker.name="SwitchLever"
 off_marker.position=Vector3(-2.576,1.103,-2.66)
 off_marker.rotation.y=PI*.5
 add_child(off_marker)
 var lever:=off_marker.find_child("keeper-switch-lever",true,false) as MeshInstance3D
 if lever:
  console_tip=lever.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
  console_tip.emission_enabled=true
  console_tip.emission=Color("#f7b264")
  lever.set_surface_override_material(0,console_tip)
 dog=ZhuchkaMotion.new();dog.name="Zhuchka"
 dog.position=BED_AT;dog.rotation.y=PI
 var bedding:=Bedding.instantiate() as Node3D
 bedding.name="ZhuchkaBedding"
 bedding.position=BEDDING_AT;bedding.rotation.y=PI
 add_child(bedding)
 add_child(dog)
 var model_data:=load(ZHUCHKA_LOW if low_quality else ZHUCHKA_HIGH) as PackedScene
 var model:=model_data.instantiate() as Node3D
 dog.add_child(model)
 var sk:Skeleton3D=model.find_children("*","Skeleton3D",true,false).front()
 if dog.configure(sk,low_quality):
  dog.set_pose(&"lying")
  release_face=ReleaseFace.new();dog.add_child(release_face)
  var sash:MeshInstance3D=portals.panes[0]
  release_face.setup(sk,model,low_quality,sash,Vector3(.66,1.058,-4.10))
  dog.visual_face=release_face
 dog_light=GuardDogLight.new();add_child(dog_light);dog_light.setup(dog,low_quality,BED_AT)
 fur_reduced=low_quality
 fur_profile=FurSettings.read()
 _update_fur()
 # One small reflected pool; not shadow-casting, and too short to light the yard.
 fill=OmniLight3D.new();fill.name="BouncedDeskLight"
 fill.position=Vector3(.66,1.058,-4.10);fill.omni_range=1.28;fill.light_color=Color("#efcfad")
 fill.light_energy=.45 if not low_quality else .37
 fill.light_cull_mask=INTERIOR_LIGHT_LAYER;fill.shadow_enabled=false
 add_child(fill)
 rear_fill=OmniLight3D.new();rear_fill.name="TimberCeilingBounce"
 rear_fill.position=Vector3(.02,1.94,-1.62);rear_fill.omni_range=3.2
 rear_fill.omni_attenuation=.9;rear_fill.light_color=Color("#ffdfbb");rear_fill.light_energy=.45
 rear_fill.light_cull_mask=INTERIOR_LIGHT_LAYER
 rear_fill.light_specular=.15;rear_fill.shadow_enabled=false;add_child(rear_fill)
 setup_ceiling();setup_keeper_details(set_mesh)
 preload("res://scripts/jobs/guard_room_isolation.gd").split(set_mesh)
 mark_room(self)
 # The dog can leave the booth; it still accepts outdoor illumination.
 for mesh:MeshInstance3D in dog.find_children("*","MeshInstance3D",true,false):mesh.layers|=1

 set_lamp(false,0.35,true,false,false)

func set_lamp(enabled:bool,darkness:float,powered:=true,room_enabled:=false,porch_enabled:=false)->void:
 ceiling_powered=room_enabled and powered
 enabled=enabled and powered
 var porch_on:=powered and porch_enabled
 var mask:=int(enabled)|(int(ceiling_powered)<<1)|(int(porch_on)<<2)
 var state_changed:=not _lamp_initialized or mask!=_lamp_mask
 if state_changed:
  if is_instance_valid(ceiling_fill):ceiling_fill.visible=ceiling_powered
  if ceiling_bulb:ceiling_bulb.emission_energy_multiplier=1.5 if ceiling_powered else 0.
  if task_bulb:task_bulb.emission_energy_multiplier=1.35 if enabled else 0.
  if wall_bulb:wall_bulb.emission_energy_multiplier=1.6 if ceiling_powered else 0.
  if porch_bulb:porch_bulb.emission_energy_multiplier=1.6 if porch_on else 0.
  if is_instance_valid(wall_lamp):wall_lamp.visible=ceiling_powered
  if is_instance_valid(rear_fill):rear_fill.visible=ceiling_powered
  if bulb:bulb.emission_energy_multiplier=1.3 if enabled else 0.0
  if console_tip:console_tip.emission_energy_multiplier=.86 if ceiling_powered else 0.
  off_marker.rotation=Vector3(-.42 if ceiling_powered else .42,PI*.5,0.)
  fill.visible=enabled
  glass.set_shader_parameter("desk_lamp",1.0 if enabled else 0.0)
 if state_changed or darkness!=_lamp_darkness:
  if is_instance_valid(ceiling_fill):ceiling_fill.light_energy=lerpf(1.30,1.75,darkness) if ceiling_powered else 0.
  if is_instance_valid(wall_lamp):wall_lamp.light_energy=lerpf(.55,1.03,darkness) if ceiling_powered else 0.
  if is_instance_valid(rear_fill):rear_fill.light_energy=lerpf(.27,.53,darkness) if ceiling_powered else 0.
  fill.light_energy=lerpf(.40,.64,darkness) if enabled else 0.
  glass.set_shader_parameter("daylight",1.0-darkness)
  glass.set_shader_parameter("blackout",darkness if not (enabled or ceiling_powered) else 0.0)
 _lamp_mask=mask;_lamp_darkness=darkness;_lamp_initialized=true
 # Pose/contact and moving sash/desk optical terms keep their own update
 # authority, even when the electrical and astronomical inputs are static.
 dog_light.update_value(enabled,darkness,enabled or ceiling_powered)
 if is_instance_valid(release_face):release_face.update_lighting(enabled,darkness)

func cycle_fur()->void:
 fur_profile=posmod(fur_profile+1,FUR_NAMES.size())
 _update_fur()
 FurSettings.write(fur_profile)

func fur_caption()->String:return FUR_NAMES[fur_profile]

func _update_fur()->void:
 var enabled:=fur_profile==2 or (fur_profile==0 and not fur_reduced)
 for node in dog.find_children("FurDetail*","MeshInstance3D",true,false):
  node.visible=enabled

func hit_dog(camera:Camera3D,at:Vector2)->bool:
 var target:=dog.global_position+Vector3(.085,.233,.02)
 if camera.is_position_behind(target):return false
 var center:=camera.unproject_position(target)
 var unit:=camera.unproject_position(dog.global_position+Vector3(.085,.390,.02))
 return at.distance_to(center)<maxf(48.0,center.distance_to(unit)*1.5)

func hit_switch(camera:Camera3D,at:Vector2)->bool:
 return at.distance_to(camera.unproject_position(off_marker.global_position))<25.0
