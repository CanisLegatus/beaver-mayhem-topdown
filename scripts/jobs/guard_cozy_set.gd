extends Node3D
## Dressing lives inside the compact booth; no obstacle or glass in the yard sightlines.
const Glass=preload("res://scripts/jobs/guard_window_glass.gdshader")
const ZHUCHKA_HIGH:="res://assets/jobs/guard/zhuchka-rigged.glb"
const ZHUCHKA_LOW:="res://assets/jobs/guard/zhuchka-rigged-low.glb"
const ZhuchkaMotion=preload("res://scripts/jobs/zhuchka_motion.gd")
const ReleaseFace=preload("res://scripts/jobs/zhuchka_release_face.gd")
const GuardDogLight=preload("res://scripts/jobs/guard_dog_light.gd")
const BEDDING_AT:=Vector3(-.92,-.014,-1.988)
const BED_AT:=BEDDING_AT+Vector3.UP*.042
const Bedding=preload("res://assets/jobs/guard/zhuchka-bed-bowl.glb")
const Dressing=preload("res://assets/jobs/guard/keeper-dressing.glb")
const SwitchLever=preload("res://assets/jobs/guard/keeper-switch-lever.glb")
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
var ceiling_powered:=true

func mark_room(root:Node)->void:
 if not is_instance_valid(root):return
 if root is VisualInstance3D:root.layers|=INTERIOR_LIGHT_LAYER
 for child:Node in root.get_children():mark_room(child)

func setup_ceiling()->void:
 var asset:=load("res://assets/jobs/guard/keeper-ceiling-lamp.glb") as PackedScene
 ceiling_fixture=asset.instantiate() as Node3D
 ceiling_fixture.name="EnamelCeilingPlafon"
 add_child(ceiling_fixture);ceiling_fixture.position=Vector3(-.05,2.046,-2.62)
 var shade_bulb:=ceiling_fixture.find_child("MilkGlassBulb",true,false) as MeshInstance3D
 if shade_bulb:
  ceiling_bulb=shade_bulb.get_active_material(0).duplicate() as StandardMaterial3D
  ceiling_bulb.emission_enabled=true;ceiling_bulb.emission=Color("#ffce88")
  shade_bulb.set_surface_override_material(0,ceiling_bulb)
 ceiling_fill=OmniLight3D.new();ceiling_fill.name="WarmPlafon"
 ceiling_fill.position=Vector3(-.05,1.81,-2.62)
 ceiling_fill.light_color=Color("#ffe0ac");ceiling_fill.omni_range=3.0
 ceiling_fill.omni_attenuation=.72;ceiling_fill.light_specular=.22
 ceiling_fill.shadow_enabled=false
 ceiling_fill.light_cull_mask=INTERIOR_LIGHT_LAYER
 add_child(ceiling_fill)

var dog_light:Node3D
var dog:Node3D
var release_face:Node3D

func _plaque(text:String,at:Vector3,tint:Color,pixel:float)->Label3D:
 var l:=Label3D.new();l.position=at;l.rotation_degrees.y=90.0
 l.text=text;l.pixel_size=pixel;l.font_size=42;l.outline_size=0;l.modulate=tint
 l.alpha_cut=Label3D.ALPHA_CUT_DISCARD
 add_child(l);return l

func setup(set_mesh:Node3D,low_quality:bool)->void:
 var old:=set_mesh.find_child("keeper-window",true,false) as MeshInstance3D
 if old:
  # Tone down blown-out cream in the close eye-height shot, but retain
  # Sculta geometry, UVs and the real dimensions of both opened sashes.
  for i in old.mesh.get_surface_count():
   var source:=old.mesh.surface_get_material(i) as StandardMaterial3D
   if not source:continue
   var material:=source.duplicate() as StandardMaterial3D
   match source.resource_name:
    "cream":material.albedo_color=Color("#b09e7b");material.metallic=.0;material.roughness=.74
    "chrome":material.albedo_color=Color("#838887");material.metallic=.24;material.roughness=.59
    "faded":material.albedo_color=Color("#babfa4");material.roughness=.92
    "warm":bulb=material;bulb.emission_enabled=true;bulb.emission=Color("#ffb85c")
    _:continue
   old.set_surface_override_material(i,material)
 glass=ShaderMaterial.new();glass.shader=Glass
 for side:int in [-1,1]:
  var pane:=MeshInstance3D.new()
  pane.name="OpenGlassSash";var plane:=QuadMesh.new();plane.size=Vector2(.271,.532)
  pane.mesh=plane;pane.material_override=glass
  pane.position=Vector3(side*.417,1.500,-4.607)
  pane.rotation.y=signf(side)*atan2(.268,.058)
  pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(pane)
 add_child(Dressing.instantiate())
 preload("res://scripts/visual/interior_craft.gd").mount(self,"keepers_keypress",Vector3(-1.446,.9,-3.88),Vector3.ONE,PI*.5)
 _plaque("ГАЛЕТЫ",Vector3(-1.340,.786,-3.120),Color("#613d23"),.00029)
 _plaque("ГРАФИК\nДЕЖУРСТВ",Vector3(-1.453,1.073,-3.530),Color("#643529"),.00054)
 var hall_note:=_plaque("ПОЛИГОН № 4",Vector3(-.504,.956,-.990),Color("#643529"),.00061)
 hall_note.rotation_degrees.y=180.0
 off_marker=SwitchLever.instantiate() as Node3D
 off_marker.name="SwitchLever"
 off_marker.position=Vector3(-1.437,1.103,-3.397)
 add_child(off_marker)
 var lever:=off_marker.find_child("keeper-switch-lever",true,false) as MeshInstance3D
 if lever:
  console_tip=lever.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
  console_tip.emission_enabled=true
  console_tip.emission=Color("#f7b264")
  lever.set_surface_override_material(0,console_tip)
 dog=ZhuchkaMotion.new();dog.name="Zhuchka"
 dog.position=BED_AT
 var bedding:=Bedding.instantiate() as Node3D
 bedding.name="ZhuchkaBedding"
 bedding.position=BEDDING_AT
 add_child(bedding)
 add_child(dog)
 var model_data:=load(ZHUCHKA_LOW if low_quality else ZHUCHKA_HIGH) as PackedScene
 var model:=model_data.instantiate() as Node3D
 dog.add_child(model)
 var sk:Skeleton3D=model.find_children("*","Skeleton3D",true,false).front()
 if dog.configure(sk,low_quality):
  dog.set_pose(&"lying")
  release_face=ReleaseFace.new();dog.add_child(release_face)
  var sash:=find_child("OpenGlassSash",true,false) as MeshInstance3D
  release_face.setup(sk,model,low_quality,sash,Vector3(-.635,1.118,-4.08))
  dog.visual_face=release_face
 dog_light=GuardDogLight.new();add_child(dog_light);dog_light.setup(dog,low_quality,BED_AT)
 fur_reduced=low_quality
 fur_profile=FurSettings.read()
 _update_fur()
 # One small reflected pool; not shadow-casting, and too short to light the yard.
 fill=OmniLight3D.new();fill.name="BouncedDeskLight"
 fill.position=Vector3(-.255,.456,-3.481);fill.omni_range=.88;fill.light_color=Color("#efcfad")
 fill.light_energy=.45 if not low_quality else .37
 add_child(fill)
 rear_fill=OmniLight3D.new();rear_fill.name="TimberCeilingBounce"
 rear_fill.position=Vector3(.02,1.67,-1.62);rear_fill.omni_range=2.3
 rear_fill.omni_attenuation=.9;rear_fill.light_color=Color("#ffdfbb");rear_fill.light_energy=.45
 rear_fill.light_cull_mask=INTERIOR_LIGHT_LAYER
 rear_fill.light_specular=.15;rear_fill.shadow_enabled=false;add_child(rear_fill)
 setup_ceiling()
 mark_room(set_mesh);mark_room(self)

 set_lamp(true,0.35)

func set_lamp(enabled:bool,darkness:float,powered:=true)->void:
 ceiling_powered=enabled and powered
 if is_instance_valid(ceiling_fill):
  ceiling_fill.visible=ceiling_powered
  ceiling_fill.light_energy=lerpf(1.05,1.68,darkness) if ceiling_powered else 0.
 if ceiling_bulb:ceiling_bulb.emission_energy_multiplier=1.5 if ceiling_powered else 0.
 if is_instance_valid(rear_fill):
  rear_fill.visible=ceiling_powered
  rear_fill.light_energy=lerpf(.28,.65,darkness) if ceiling_powered else 0.
 if bulb:bulb.emission_energy_multiplier=1.3 if enabled else 0.0
 if console_tip:console_tip.emission_energy_multiplier=.86 if enabled else 0.
 off_marker.rotation.z=-.42 if enabled else .42
 fill.visible=enabled;fill.light_energy=lerpf(.20,.33,darkness)
 dog_light.update_value(enabled,darkness,powered)
 if is_instance_valid(release_face):release_face.update_lighting(enabled,darkness)
 glass.set_shader_parameter("desk_lamp",1.0 if enabled else 0.0)
 glass.set_shader_parameter("daylight",1.0-darkness)
 glass.set_shader_parameter("blackout",darkness if not powered else 0.0)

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
