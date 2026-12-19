extends MultiMeshInstance3D
## Short decorative arc over the center car, in its own local space. One
## bounded batch, no lights, colliders, shadows, or continuous particle solver.
const COUNT:=9
const HANG:=.24
const INTERVAL_FROM:=3.7
const INTERVAL_TO:=7.4
const RADIUS:=11.
const GOLD:=Color("ffc86d")
const WHITE:=Color("fff1c8")
const DYING:=Color("df864a")

var rng:=RandomNumberGenerator.new()
var wait:=2.1
var age:=-1.
var count:=0
var vectors:=PackedVector3Array()
var start_points:=PackedVector3Array()
var lifetimes:=PackedFloat32Array()

func _ready()->void:
 # Exact free space between both exposed wire tips, authored in Sculta.
 position=Vector3(2.477,2.38,.727)
 var next:=MultiMesh.new()
 var core:=PrismMesh.new()
 core.size=Vector3.ONE
 var paint:=StandardMaterial3D.new()
 paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 paint.vertex_color_use_as_albedo=true
 core.material=paint
 next.mesh=core
 next.transform_format=MultiMesh.TRANSFORM_3D
 next.use_colors=true
 next.instance_count=COUNT
 next.visible_instance_count=0
 multimesh=next
 custom_aabb=AABB(Vector3(-.72,-.9,-.72),Vector3(1.44,1.08,1.44))
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 extra_cull_margin=.15
 # A fixed seed makes regression capture reproducible across route changes.
 rng.seed=8174

func _process(dt:float)->void:
 if age<0.:
  wait-=dt
  if wait>0.:return
  wait=rng.randf_range(INTERVAL_FROM,INTERVAL_TO)
  var eye:=get_viewport().get_camera_3d()
  if eye==null or not is_visible_in_tree() or not eye.is_position_in_frustum(global_position) or eye.global_position.distance_squared_to(global_position)>RADIUS*RADIUS:return
  _begin_burst()
 else:
  age+=dt
 if age>=HANG or not is_visible_in_tree():
  age=-1.
  multimesh.visible_instance_count=0
  return
 _pose_sparks()

func _begin_burst()->void:
 age=0.
 count=rng.randi_range(5,COUNT)
 vectors.resize(count);lifetimes.resize(count);start_points.resize(count)
 for i in count:
  vectors[i]=Vector3(rng.randf_range(-1.35,1.35),rng.randf_range(-.85,-.10),rng.randf_range(-1.30,1.30))
  lifetimes[i]=rng.randf_range(.10,HANG)
  start_points[i]=Vector3(rng.randf_range(-.04,.04),rng.randf_range(-.015,.034),rng.randf_range(-.03,.026))

func _pose_sparks()->void:
 var active:=0
 for i in count:
  var life:=lifetimes[i]
  var t:=age/life
  if t>=1.:continue
  var drift:=vectors[i]
  var tangent:=(drift+Vector3.DOWN*age*10.).normalized()
  var across:=tangent.cross(Vector3.RIGHT).normalized()
  var depth:=across.cross(tangent).normalized()
  var basis:=Basis(across*.019*(1.-t)+across*.004,tangent*(.032+(.16-.09*t)*(1.-t)),depth*.012)
  var tip:=start_points[i]+drift*age+Vector3.DOWN*6.2*age*age
  multimesh.set_instance_transform(active,Transform3D(basis,tip))
  multimesh.set_instance_color(active,WHITE.lerp(GOLD,clampf(t*2.,0.,1.)).lerp(DYING,t*t))
  active+=1
 multimesh.visible_instance_count=active
