extends Node3D
## Decorative game prop only; controls represent the three-symbol memory puzzle.
const BODY=preload("res://assets/jobs/guard/diagnostic_body.res")
const LID=preload("res://assets/jobs/guard/diagnostic_lid.res")
const LENS=preload("res://assets/jobs/guard/diagnostic_lens.res")
var hinge:Node3D
var lights:Array[StandardMaterial3D]=[]
var tint_cache:=-1
var motion:Tween
var open:=false

func setup()->void:
 position=Vector3(1.432,1.347,-3.596)
 rotation.y=-PI*.5
 _mesh(self,BODY,Vector3.ZERO)
 hinge=Node3D.new();hinge.position=Vector3(-.188,0,.074);add_child(hinge)
 _mesh(hinge,LID,Vector3.ZERO)
 for i in 3:
  var x:=-.103+float(i)*.103
  var lens:=_mesh(self,LENS,Vector3(x,.007,.067))
  var mat:=StandardMaterial3D.new()
  mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  lens.material_override=mat;lights.append(mat)
 set_lamps(0)

func look_pose()->Transform3D:
 var eye:=position+Vector3(-.57,0.,.236)
 return Transform3D(Basis.looking_at(position-eye,Vector3.UP),eye)

func _mesh(parent:Node3D,shape:Mesh,at:Vector3)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=shape;n.position=at
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(n)
 return n

func hit_key(camera:Camera3D,at:Vector2)->int:
 for i in 3:
  var key:=to_global(Vector3(-.103+float(i)*.103,-.066,.067))
  if not camera.is_position_behind(key) and camera.unproject_position(key).distance_to(at)<24.0:return i
 return -1

func set_lamps(mask:int)->void:
 if mask==tint_cache:return
 tint_cache=mask
 for i in lights.size():
  lights[i].albedo_color=Color("#b2ffdc") if mask & (1<<i) else Color("#294b49")

func _set_open_preview(value:bool)->void:
 hinge.rotation.y=deg_to_rad(-112.0) if value else 0.0

func set_open(value:bool)->void:
 if value==open:return
 open=value
 if is_instance_valid(motion):motion.kill()
 motion=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
 motion.tween_property(hinge,"rotation:y",deg_to_rad(-112.0) if value else 0.0,.42)
