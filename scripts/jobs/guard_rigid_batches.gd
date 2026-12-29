extends RefCounted
## Render-only instancing of repeated, byte-equal authored rigid meshes. No
## remeshing, shader changes, or cross-parent batches: original imported LODs,
## texture/normal data, animation pivots and collisions are preserved. For
## caster originals use their exact old shadows, not the aggregate mesh's AABB.
const ROOM_NAMES=["Grille burnished bronze","Hand burnished cabinet hardware"]
const COSTUME_NAMES=["Response textile navy","Graphite textile reinforcement","Hazard yellow flash stitching","Muted edge trim"]

static func _possible(node:MeshInstance3D,allow:Array)->bool:
 if node.mesh==null or node.mesh.get_surface_count()!=1 or node.skin!=null or not node.visible:return false
 if node.has_meta("guard_rigid_batch") or node.mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:return false
 var mat:=node.get_active_material(0) as StandardMaterial3D
 if mat==null or not mat.resource_name in allow or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.uv1_triplanar or mat.uv2_triplanar:return false
 if mat.albedo_texture!=null or mat.normal_enabled or mat.vertex_color_use_as_albedo or mat.next_pass!=null:return false
 var b:=node.transform.basis
 if b.determinant()<.999 or b.determinant()>1.001 or not b.get_scale().is_equal_approx(Vector3.ONE):return false
 var arrays:=node.mesh.surface_get_arrays(0)
 for i in [Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_CUSTOM2,Mesh.ARRAY_CUSTOM3,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
  if arrays[i]!=null:return false
 return true

static func _mark(root:Node3D,allow:Array,output:Array)->void:
 var groups:Dictionary={}
 for child:Node in root.get_children():
  if child is MeshInstance3D and _possible(child,allow):
   var m:MeshInstance3D=child
   var key:=str([m.get_active_material(0).get_instance_id(),m.mesh.surface_get_format(0),hash(m.mesh.surface_get_arrays(0)),m.layers,m.cast_shadow,m.gi_mode,m.lod_bias,m.visibility_range_begin,m.visibility_range_end,m.visibility_range_begin_margin,m.visibility_range_end_margin,m.visibility_range_fade_mode,m.extra_cull_margin,m.sorting_offset,m.sorting_use_aabb_center])
   if not groups.has(key):groups[key]=[]
   groups[key].append(m)
  elif child is Node3D and not child is MeshInstance3D:
   _mark(child,allow,output)
 for group:Array in groups.values():
  if group.size()<2:continue
  var first:MeshInstance3D=group[0]
  # Hash only selects candidates, never decides geometric equality.
  var original:=first.mesh.surface_get_arrays(0)
  var same:=true
  for source:MeshInstance3D in group:
   if source.mesh.surface_get_arrays(0)!=original or source.mesh.get_aabb()!=first.mesh.get_aabb():same=false;break
  if not same:continue
  var instances:=MultiMesh.new()
  instances.transform_format=MultiMesh.TRANSFORM_3D
  instances.mesh=first.mesh
  instances.instance_count=group.size()
  var transforms:Array[Transform3D]=[]
  var casts:Array[int]=[]
  for i in group.size():
   var source:MeshInstance3D=group[i]
   instances.set_instance_transform(i,source.transform)
   transforms.append(source.transform)
   casts.append(source.cast_shadow)
  var batch:=MultiMeshInstance3D.new()
  batch.name="RigidRenderInstances_"+str(output.size())
  batch.multimesh=instances
  batch.material_override=first.get_active_material(0)
  batch.layers=first.layers
  batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  batch.gi_mode=first.gi_mode
  batch.lod_bias=first.lod_bias
  batch.visibility_range_begin=first.visibility_range_begin
  batch.visibility_range_end=first.visibility_range_end
  batch.visibility_range_begin_margin=first.visibility_range_begin_margin
  batch.visibility_range_end_margin=first.visibility_range_end_margin
  batch.visibility_range_fade_mode=first.visibility_range_fade_mode
  batch.extra_cull_margin=first.extra_cull_margin
  batch.sorting_offset=first.sorting_offset
  batch.sorting_use_aabb_center=first.sorting_use_aabb_center
  batch.set_meta("guard_rigid_batch",true)
  root.add_child(batch)
  output.append({"batch":batch,"sources":group,"casts":casts,"transforms":transforms})

static func install(root:Node3D,allow:Array)->void:
 if not is_instance_valid(root) or root.has_meta("guard_rigid_batch_records") or "--guard-skip-rigid-install" in OS.get_cmdline_user_args():return
 var rows:Array=[]
 _mark(root,allow,rows)
 root.set_meta("guard_rigid_batch_records",rows)
 set_enabled(root,not "--guard-no-rigid-batches" in OS.get_cmdline_user_args())

static func set_enabled(root:Node3D,enabled:bool)->void:
 if not is_instance_valid(root):return
 for row:Dictionary in root.get_meta("guard_rigid_batch_records",[]):
  if is_instance_valid(row.batch):row.batch.visible=enabled
  for i:int in row.sources.size():
   var source:MeshInstance3D=row.sources[i]
   if not is_instance_valid(source):continue
   var original:int=row.casts[i]
   source.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if enabled and original!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else original
   source.visible=not enabled or original!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
