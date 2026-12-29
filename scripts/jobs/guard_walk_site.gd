extends Node3D
## Two ordinary depot workers use the approved rigged full-body skin, not
## placeholder primitives or screen-facing cutouts. Clothes vary by material;
## footsteps are actual planted-contact events. No impact on the raid RNG.
const CourierArt=preload("res://assets/jobs/guard/supply/courier_rebound.glb")
const Motion=preload("res://scripts/jobs/guard_courier_motion.gd")
const Finish=preload("res://scripts/jobs/guard_yard_finish_r12.gd")
const Urban=preload("res://scripts/jobs/guard_urban_finish_r13.gd")
const FIELD_STEPS=[preload("res://assets/audio/street/step_stone_d.ogg"),preload("res://assets/audio/street/step_stone_e.ogg")]
var t
var art:Node3D
var district:Node3D
const WindowLights=preload("res://scripts/jobs/guard_neighborhood_lights.gd")
var window_lights:=WindowLights.new()
var actors:Array[Dictionary]=[]
var rng:=RandomNumberGenerator.new()
var age:=0.
var steps:=0
const DISTRICT_APERTURE_LO:=Vector3(-.92,1.10,-4.47)
const DISTRICT_APERTURE_HI:=Vector3(.92,1.94,-4.29)
func setup(table)->void:
 t=table;rng.seed=hash([t.night.seed,"pedestrian-ambience"])
 art=preload("res://assets/jobs/guard/keeper-walk-site.glb").instantiate();add_child(art)
 # Old static open-stop rear leaves no longer exist in a connected fence.
 # Before collision bake, remove their real meshes and keep original jambs.
 for old:MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
  if String(old.name).begins_with("Rear double gate leaves open"):old.free()
 Finish.apply(art)
 if is_instance_valid(t.supply) and is_instance_valid(t.supply.props):
  Finish.rear(t.supply.props)
  Urban.apply(t.supply.props.rear_extensions)
  Urban.apply(t.supply.props.court_backdrop_model)
  t.yard.register_rear_lights(t.supply.props)
 # Beyond the physical perimeter only: static, independently culled
 # neighborhood batches. No shadow-caster cost or collision bake outside
 # the established walkable yard, and no new local lights or postprocess.
 district=load("res://assets/jobs/guard/r13/keeper-neighborhood-r13.glb").instantiate()
 district.name="LayeredNeighborhood";add_child(district)
 Finish.district(district)
 Urban.apply(district)
 for mesh:MeshInstance3D in district.find_children("*","MeshInstance3D",true,false):
  mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 window_lights.attach_district(district)

 # Two preloaded actors, each with a separate skeleton and animation state;
 # resources/geometry/textures are shared by both and the courier.
 for i in 2:
  var holder:=Node3D.new();holder.name="CivilianPasser_%d"%i;add_child(holder);holder.hide()
  var skin:=CourierArt.instantiate() as Node3D
  holder.add_child(skin);skin.rotation.y=PI*.5
  var rigs:=skin.find_children("*","Skeleton3D",true,false)
  var motion=Motion.new();motion.setup(rigs.front())
  for mesh:MeshInstance3D in skin.find_children("*","MeshInstance3D",true,false) if DisplayServer.get_name()!="headless" else []:
   for j:int in mesh.mesh.get_surface_count():
    var material:=mesh.get_active_material(j) as StandardMaterial3D
    if not material:continue
    var name:=material.resource_name
    if name.contains("canvas") or name.contains("twill") or name.contains("ripstop") or name.contains("embroidery") or name.contains("Reflective"):
     var detail:=material.duplicate() as StandardMaterial3D
     var color:=Color("#89a2c2") if i==0 else Color("#c2a077")
     if name.contains("embroidery") or name.contains("Reflective"):color=Color("#66645c")
     detail.albedo_color=detail.albedo_color*color
     mesh.set_surface_override_material(j,detail)
  var voice:=AudioStreamPlayer3D.new();voice.unit_size=1.8;voice.max_distance=14.;voice.volume_db=-21.;voice.bus=t.sound.bed_bus if is_instance_valid(t.sound) else &"SFX";holder.add_child(voice)
  actors.append({"node":holder,"rig":motion,"audio":voice,"due":float(i)*7.+rng.randf_range(3.,7.),"travel":0.,"direction":1.,"speed":.9})
# Conservative single portal culling. Only an eye fully inside the authored
# closed booth can hide the *new* distant model. An open or moving door,
# movement/inspection tween, camera outdoors or near a wall always shows it.
# Expanded aperture corners and actual frustum planes provide a conservative
# reject: geometry visible through the true opening cannot be hidden.
func district_in_view()->bool:
 if not is_instance_valid(t) or not is_instance_valid(t.camera) or not is_instance_valid(t.supply):return true
 if t.has_meta("guard_warming") or t.view_in_motion:return true
 var cam:Camera3D=t.camera
 var eye:=cam.global_position
 if absf(eye.x)>2.58 or eye.y<.10 or eye.y>2.38 or eye.z< -4.28 or eye.z> -1.02:return true
 var props=t.supply.props
 if not is_instance_valid(props.door) or absf(props.door.rotation.y)>.003 or absf(props.door_goal)>.003:return true
 # The new open front service door can reveal the neighborhood too.
 var portals:Variant=t.cozy.get("portals") if is_instance_valid(t.cozy) else null
 if is_instance_valid(portals):
  var front:Variant=portals.get("front_door")
  if is_instance_valid(front) and absf(front.rotation.y)>.003:return true
 if cam.projection!=Camera3D.PROJECTION_PERSPECTIVE:return true
 # Conservative expanded AABB around the complete physical casement
 # (true aperture x ±.825, y 1.20..1.84, wall z=-4.4).
 # Reject only when every portal corner lies strictly outside ONE actual
 # camera clipping plane. Thus an aperture containing the frustum, partly
 # crossing the screen, or touching the screen edge will remain visible.
 var interior:=eye-cam.global_basis.z*(cam.near+(cam.far-cam.near)*.5)
 for plane:Plane in cam.get_frustum():
  var side:=1. if plane.distance_to(interior)>=0. else -1.
  var n:=plane.normal*side
  # The AABB support point maximizes the same signed distance as the
  # exhaustive eight-corner test, with the original float32 coordinates.
  var corner:=Vector3(DISTRICT_APERTURE_HI.x if n.x>=0. else DISTRICT_APERTURE_LO.x,
   DISTRICT_APERTURE_HI.y if n.y>=0. else DISTRICT_APERTURE_LO.y,
   DISTRICT_APERTURE_HI.z if n.z>=0. else DISTRICT_APERTURE_LO.z)
  if side*plane.distance_to(corner)<-.025:return false
 return true

func sync_district_visibility()->void:
 if not is_instance_valid(district):return
 var visible_now:=district_in_view()
 if district.visible!=visible_now:district.visible=visible_now

func _process(dt:float)->void:
 if not is_instance_valid(t) or t.night.finished or not t.is_visible_in_tree() or t.has_meta("guard_warming") or not t.is_processing():return
 # Independent physical pane programs; update only the visible district.
 if is_instance_valid(district) and district.visible:
  var sun_fraction:float=t.yard.civil_fraction(float(t.night.seconds))
  window_lights.observe(sun_fraction,1.-t.yard.darkness_at_fraction(sun_fraction))
 sync_district_visibility()
 age+=dt
 for row:Dictionary in actors:
  var node:Node3D=row.node
  var motion=row.rig
  if not node.visible:
   if age<row.due:continue
   # Two actual concealed endpoints behind opaque masonry gate screens.
   row.direction=1. if rng.randi_range(0,1)==0 else -1.
   row.speed=rng.randf_range(.85,1.24);row.travel=0.
   node.position=Vector3(-17.2*row.direction,.075,-19.35)
   node.rotation.y=-PI/2.*row.direction
   motion.reset_stance();node.show()
  var d:float=float(row.speed)*dt
  node.position.x+=d*float(row.direction);row.travel+=d
  if absf(node.position.x)>17.25:
   node.hide();row.due=age+rng.randf_range(7.,19.);continue
  # The same distance-driven contact solution as the approved courier, with
  # complementary free arm swing and no courier bag attached.
  var stepped:bool=motion.walk(float(row.travel))
  var cycle:=sin(float(row.travel)/Motion.STRIDE*TAU)
  motion._arm("L",Vector3(.04+.14*cycle,.71,-.322))
  motion._arm("R",Vector3(.04-.14*cycle,.71,.322))
  if stepped:
   steps+=1
   if node.global_position.distance_to(t.camera.global_position)<13. and is_instance_valid(t.sound) and t.sound._available():
    row.audio.stream=FIELD_STEPS[steps%2];row.audio.play()
