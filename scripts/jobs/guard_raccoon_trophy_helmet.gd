extends RefCounted
## Reuse the authored fabric/composite response helmet on the measured
## quadruped skull, not on the animal root. Rest-space attachment follows its
## existing head bone during sniffing, climbing and running.
const MODEL=preload("res://assets/jobs/guard/raccoon/response/response-helmet.glb")

static func attach(skin:Node3D)->Node3D:
 var rigs:=skin.find_children("*","Skeleton3D",true,false)
 if rigs.is_empty():return null
 var rig:=rigs.front() as Skeleton3D
 var head:=rig.find_bone("head")
 if head<0:return null
 var existing:=rig.get_node_or_null("TrophyHelmetBone") as BoneAttachment3D
 if is_instance_valid(existing):return existing
 var anchor:=BoneAttachment3D.new();anchor.name="TrophyHelmetBone";anchor.bone_name="head";rig.add_child(anchor)
 var helmet:=MODEL.instantiate() as Node3D
 anchor.add_child(helmet)
 # Authored helmet's forward is +X; the raccoon rig rests facing +Z.
 # Width ~24cm, rim at y=.35m and skull centered at z=.29m.
 var fit:=Transform3D(Basis(Vector3.UP,-PI*.5).scaled(Vector3.ONE*.61),Vector3(0.,.177,.290))
 helmet.transform=rig.get_bone_global_rest(head).affine_inverse()*fit
 for mesh:MeshInstance3D in helmet.find_children("*","MeshInstance3D",true,false):
  mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 anchor.hide()
 return anchor
