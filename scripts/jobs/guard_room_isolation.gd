extends RefCounted
## Split authored shell/roof batches into their real interior polygons and
## exterior polygons. Preserve UVs, normals, materials and all source faces;
## only the render layer changes. Unshadowed yard practicals cannot illuminate
## the interior through the timber siding or ceiling.
const ROOM_LAYER:=1<<17

static func _relative(node:Node3D,root:Node3D)->Transform3D:
 var transform:=node.transform
 var next:=node.get_parent() as Node3D
 while is_instance_valid(next) and next!=root:
  transform=next.transform*transform
  next=next.get_parent() as Node3D
 return transform

static func _interior(c:Vector3,roof:bool)->bool:
 if absf(c.x)>2.625 or c.z< -4.375 or c.z> -.965:return false
 # Visible structural joists and exposed conduits live BELOW the ceiling
 # boards. Keep those genuine interior polygons on the same protected layer
 # rather than allowing unshadowed yard practicals through the roof.
 if roof:return c.y>=1.90 and c.y<=2.485
 return c.y>=-.025 and c.y<=2.485

# Authored 88 mm pine siding has visible inner faces at x=±2.652,
# front z=-4.402 and rear z=-.938. The old furniture-envelope test stops
# about 27 mm before those faces. Test the actual timber half-thickness,
# leaving the exterior faces and unrelated furnishings on their own layers.
static func _timber_interior(c:Vector3)->bool:
 return c.y>=.018 and c.y<=2.45 and absf(c.x)<=2.696 and c.z>=-4.446 and c.z<=-.894

static func split(root:Node3D,roof:=false)->void:
 for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  if not mesh.mesh is ArrayMesh:continue
  # The articulated leaves and panes have their own transforms/physics.
  if "DoorLeaf" in String(mesh.name) or "Window" in String(mesh.name) or "Sash" in String(mesh.name):continue
  if mesh.find_parent("*Hinge")!=null:continue
  var timber:=not roof and ("Cabin pine" in String(mesh.name) or String(mesh.name)=="GuardTimberCore")
  var core:=String(mesh.name)=="GuardTimberCore"
  # The inset backing remains inside the existing walk collision envelope.
  # It closes optical pinholes only; no extra microscopic physics contacts.
  if core:mesh.set_meta("guard_walk_collider",true)
  var xform:=_relative(mesh,root)
  var inside:=ArrayMesh.new()
  var outside:=ArrayMesh.new()
  for i in mesh.mesh.get_surface_count():
   var arrays:Array=mesh.mesh.surface_get_arrays(i)
   var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
   var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   if indices.is_empty():
    indices.resize(vertices.size())
    for k in vertices.size():indices[k]=k
   var inner_indices:=PackedInt32Array();var outer_indices:=PackedInt32Array()
   for k in range(0,indices.size(),3):
    var at:=xform*((vertices[indices[k]]+vertices[indices[k+1]]+vertices[indices[k+2]])/3.)
    if _interior(at,roof) or (timber and _timber_interior(at)):
     inner_indices.append(indices[k]);inner_indices.append(indices[k+1]);inner_indices.append(indices[k+2])
    else:
     outer_indices.append(indices[k]);outer_indices.append(indices[k+1]);outer_indices.append(indices[k+2])
   var material:=mesh.get_active_material(i)
   if not inner_indices.is_empty():
    var subset:=arrays.duplicate()
    subset[Mesh.ARRAY_INDEX]=inner_indices
    inside.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,subset)
    inside.surface_set_material(inside.get_surface_count()-1,material)
   if not outer_indices.is_empty():
    var subset:=arrays.duplicate()
    subset[Mesh.ARRAY_INDEX]=outer_indices
    outside.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,subset)
    outside.surface_set_material(outside.get_surface_count()-1,material)
  if inside.get_surface_count()==0:continue
  if outside.get_surface_count()==0:
   mesh.layers=(mesh.layers&~1)|ROOM_LAYER
   continue
  var inner:=MeshInstance3D.new()
  inner.name="RoomFaceOnly"
  inner.mesh=inside
  inner.layers=(mesh.layers&~1)|ROOM_LAYER
  inner.cast_shadow=mesh.cast_shadow
  if core:inner.set_meta("guard_walk_collider",true)
  mesh.mesh=outside
  mesh.layers=(mesh.layers&~ROOM_LAYER)|1
  mesh.add_child(inner)

