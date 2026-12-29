extends Node3D
## Accepted anatomical face on the live dog's existing skeleton. The head anchor is
## skinned by the existing authored pose; eye controls never shrink an eyeball.
const Model=preload("res://assets/jobs/guard/zhuchka-release-face.glb")
const Blink=preload("res://scripts/jobs/zhuchka_blink.gd")
const Pair=preload("res://scripts/jobs/zhuchka_fixation.gd")
const Cornea=preload("res://scripts/jobs/zhuchka_cornea.gdshader")
const Sclera=preload("res://scripts/jobs/zhuchka_sclera.gdshader")
const Iris=preload("res://scripts/jobs/zhuchka_iris.gdshader")
const SkinShader=preload("res://scripts/jobs/zhuchka_face_skin.gdshader")
const HEAD_OFFSET:=Vector3(.250,.522349,-.026)
const LIMBUS_COLOR:=Color(.267,.156,.093)
const SHADE=Color("#100b09")
var head:MeshInstance3D
var model:Node3D
var rig:Skeleton3D
var head_index:=-1
var high_mesh:MeshInstance3D
var low_mesh:MeshInstance3D
var high_quality:=true
var window:MeshInstance3D
var desk:Vector3
var _lamp_on:=true
var _darkness:=.35
var _gaze_ready:=false
var _realized:=Vector3.ZERO
var last_target:=Vector3.ZERO
var eyes:Array[MeshInstance3D]=[]
var axes:Array[Vector3]=[]
var cap_materials:Array[ShaderMaterial]=[]
var _optics_initialized:=false
var _panel_pose:=Transform3D.IDENTITY
var _panel_half:=Vector2(INF,INF)
var _panel_submitted:=false
var _practical_center:=Vector3.INF
var _panel_radiance:=INF
var _practical_radiance:=INF
var face_materials:Array[ShaderMaterial]=[]
var trimmed_triangle_count:=0
var eye_error_deg:=0.
var closure:=0.

func setup(sk:Skeleton3D, old_model:Node3D, low:bool, sash:MeshInstance3D, lamp_world:Vector3)->void:
 rig=sk;head_index=rig.find_bone(&"head");high_quality=not low
 window=sash;desk=lamp_world
 name="AnatomicalFace"
 model=Model.instantiate();add_child(model)
 model.position=HEAD_OFFSET
 high_mesh=model.find_child("QHead",true,false) as MeshInstance3D
 low_mesh=model.find_child("QHeadLow",true,false) as MeshInstance3D
 high_mesh.visible=not low;low_mesh.visible=low
 head=low_mesh if low else high_mesh
 var transparent:=StandardMaterial3D.new()
 transparent.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 transparent.albedo_color=Color(1.,1.,1.,0.)
 for i in [0,1,4]:
  var src:=head.get_active_material(i) as BaseMaterial3D
  var mat:=ShaderMaterial.new();mat.shader=SkinShader
  mat.set_shader_parameter("strength",0.0 if i==0 else .78)
  mat.set_shader_parameter("albedo_map",src.albedo_texture);mat.set_shader_parameter("mr_map",src.roughness_texture)
  mat.set_shader_parameter("normal_map",src.normal_texture)
  mat.set_shader_parameter("vertex_tint",i!=0)
  mat.set_shader_parameter("head_deform",i==0)
  head.set_surface_override_material(i,mat)
  face_materials.append(mat)
 if low:
  for i in [3,6]:head.set_surface_override_material(i,transparent)
 for suffix in ["L","R"]:
  var eye:=model.find_child("Globe"+suffix,true,false) as MeshInstance3D
  var side:float=-1. if suffix=="L" else 1.
  eyes.append(eye);axes.append(Vector3(.95,0.,.312*side).normalized())
  var s:=ShaderMaterial.new();s.shader=Sclera;s.set_shader_parameter("side",side);eye.material_override=s
  var cap:=eye.find_child("OpticalCornea"+suffix,true,false) as MeshInstance3D
  var c:=ShaderMaterial.new();c.shader=Cornea;c.set_shader_parameter("side",side);c.set_shader_parameter("iris_limbus",LIMBUS_COLOR)
  cap.material_override=c;cap.lod_bias=8.
  cap_materials.append(c)
  _optics_initialized=false;_panel_submitted=false;_practical_center=Vector3.INF;_panel_radiance=INF;_practical_radiance=INF
  var a:=eye.find_child("Iris"+suffix,true,false) as MeshInstance3D
  var m:=ShaderMaterial.new();m.shader=Iris;m.set_shader_parameter("soft_brown_limbus",LIMBUS_COLOR);a.material_override=m
  var pupil:=eye.find_child("PupilCavity"+suffix,true,false) as MeshInstance3D
  var p:=StandardMaterial3D.new();p.albedo_color=SHADE;p.roughness=.98;p.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
  pupil.material_override=p
 for original:MeshInstance3D in old_model.find_children("*","MeshInstance3D",true,false):
  if original.name in [&"hounds_coat",&"FurDetail"]:_trim_legacy_head(original)
 _anchor()
 update_lighting(true,.35)

func _trim_legacy_head(obj:MeshInstance3D)->void:
 if not obj.mesh is ArrayMesh:return
 var original:=obj.mesh as ArrayMesh
 # This single-surface asset was already cut at the neck in the direct
 # Blender G3 authoring step. Rebuilding an identical ArrayMesh here
 # discards the importer's LODs. Legacy coats/corrective fur still trim.
 if obj.name==&"hounds_coat" and original.get_surface_count()==1:
  var authored:=original.surface_get_material(0)
  if authored!=null and authored.resource_name=="zhuchka_blender_g3_direct_coat":
   # Keep the authored mobile close-up at the desk without forfeiting yard LOD.
   if not high_quality:obj.lod_bias=2.
   return
 var replacement:=ArrayMesh.new()
 for surface in range(original.get_surface_count()):
  var material:=original.surface_get_material(surface)
  var material_name:=material.resource_name.to_lower()
  var arrays:Array=original.surface_get_arrays(surface)
  var old_ids:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
  if old_ids.is_empty():continue
  # The old mouth/teeth are not a physical fit under the new jaw mesh. The
  # existing jaw, ear and tongue bones still drive behavior and body cues.
  if ["nose","iris","eyeglass","lid.","nostril","nasal_leather","whisker","muzzle_hair","tooth","tongue"].any(func(key:String):return material_name.contains(key)):
   trimmed_triangle_count+=old_ids.size()/3
   continue
  if material_name.begins_with("coat") or obj.name==&"FurDetail":
   var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
   var ids:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
   var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
   var keep:=PackedInt32Array()
   var stride:=ids.size()/vertices.size()
   for i in range(0,old_ids.size(),3):
    var a:int=old_ids[i];var b:int=old_ids[i+1];var c:int=old_ids[i+2]
    var center:Vector3=(vertices[a]+vertices[b]+vertices[c])/3.
    var owned:=0.
    var old_features:=0.
    for vi in [a,b,c]:
     for k in range(stride):
      var joint:int=ids[vi*stride+k]
      if joint>=5 and joint<=15:owned+=weights[vi*stride+k]
      if joint>=6 and joint<=15:old_features+=weights[vi*stride+k]
    if old_features>.52 or (center.x+center.y>.738 and owned>.66):
     trimmed_triangle_count+=1
     continue
    keep.append(a);keep.append(b);keep.append(c)
   if keep.is_empty():continue
   arrays[Mesh.ARRAY_INDEX]=keep
  var fmt:=original.surface_get_format(surface)
  replacement.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},fmt&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
  replacement.surface_set_material(replacement.get_surface_count()-1,material)
 if replacement.get_surface_count()>0:obj.mesh=replacement
 else:obj.hide()

func _ready()->void:
 _anchor()
 update_lighting(_lamp_on,_darkness)

func _anchor()->void:
 if not is_inside_tree() or not is_instance_valid(rig) or head_index<0:return
 var root_pose:=rig.get_bone_global_pose(head_index)*rig.get_bone_global_rest(head_index).affine_inverse()
 global_transform=rig.global_transform*root_pose

func _joint_local_delta(bone:StringName)->Transform3D:
 var k:=rig.find_bone(bone)
 if k<0:return Transform3D.IDENTITY
 var basis_to_bust:Transform3D=model.global_transform.affine_inverse()*rig.global_transform
 var motion:=rig.get_bone_global_pose(k)*rig.get_bone_global_rest(k).affine_inverse()
 # Rest-space model points are the booth rig bind space minus HEAD_OFFSET.
 var bind:=Transform3D(Basis.IDENTITY,HEAD_OFFSET)
 return basis_to_bust*motion*bind

func drive(world_goal:Vector3,lid:float,dt:float)->void:
 if eyes.size()!=2:return
 _anchor()
 var forward:=model.global_basis.x.normalized()
 var center:Vector3=(eyes[0].global_position+eyes[1].global_position)*.5
 var raw:=world_goal-center
 if not raw.is_finite() or raw.length()<.015:raw=forward
 var goal:=center+raw.normalized()*maxf(.42,raw.length())
 if not _gaze_ready or dt<=0.:
  _realized=goal;_gaze_ready=true
 else:_realized=_realized.lerp(goal,1.-exp(-dt*13.0))
 var pivots:Array[Vector3]=[]
 var normals:Array[Vector3]=[]
 for i in 2:
  var eye:=eyes[i]
  var holder:=eye.get_parent() as Node3D
  pivots.append(eye.global_position);normals.append((holder.global_basis*axes[i]).normalized())
 last_target=Pair.safe_target(pivots,normals,_realized)
 eye_error_deg=0.
 for i in 2:
  var eye:=eyes[i];var holder:=eye.get_parent() as Node3D
  var v:Vector3=(holder.to_local(last_target)-eye.position).normalized()
  eye.quaternion=Quaternion(axes[i],v)
  eye_error_deg=maxf(eye_error_deg,rad_to_deg(v.angle_to(eye.quaternion*axes[i])))
 closure=clampf(lid,0.,1.);Blink.apply(head,closure)
 if not face_materials.is_empty():
  face_materials[0].set_shader_parameter("ear_left_pose",_joint_local_delta(&"ear_L"))
  face_materials[0].set_shader_parameter("ear_right_pose",_joint_local_delta(&"ear_R"))
  face_materials[0].set_shader_parameter("jaw_pose",_joint_local_delta(&"jaw"))

func update_lighting(lamp_on:bool,darkness:float)->void:
 _lamp_on=lamp_on;_darkness=darkness
 if not is_inside_tree():return
 var booth:=get_parent().get_parent() as Node3D
 var desk_world:=booth.to_global(desk) if is_instance_valid(booth) else desk
 if not _optics_initialized:
  for c in cap_materials:
   c.set_shader_parameter("panel_rgb",Vector3(.77,.85,1.))
   c.set_shader_parameter("practical_rgb",Vector3(1.,.72,.47))
   c.set_shader_parameter("practical_radius",.055)
  _optics_initialized=true
 if is_instance_valid(window):
  var pose:=window.global_transform
  var half:Vector2=(window.mesh as QuadMesh).size*.5
  if not _panel_submitted or pose!=_panel_pose or half!=_panel_half:
   var right:=pose.basis.x.normalized()
   var up:=pose.basis.y.normalized()
   for c in cap_materials:
    c.set_shader_parameter("panel_center",pose.origin)
    c.set_shader_parameter("panel_right",right)
    c.set_shader_parameter("panel_up",up)
    c.set_shader_parameter("panel_half",half)
   _panel_pose=pose;_panel_half=half;_panel_submitted=true
 var radiance:=lerpf(5.,1.6,darkness)
 var practical:=10. if lamp_on else 0.
 if desk_world!=_practical_center:
  for c in cap_materials:c.set_shader_parameter("practical_center",desk_world)
  _practical_center=desk_world
 if radiance!=_panel_radiance:
  for c in cap_materials:c.set_shader_parameter("panel_radiance",radiance)
  _panel_radiance=radiance
 if practical!=_practical_radiance:
  for c in cap_materials:c.set_shader_parameter("practical_radiance",practical)
  _practical_radiance=practical
