extends "res://tests/guard_collision_perf.gd"

func measure(walker,label:String,start:Vector3,direction:Vector3,open:bool)->void:
 if open:
  var physical_fingerprints:Array[int]=[]
  var old_fingerprints:Array[int]=[]
  var mismatches:=0
  for c:CollisionShape3D in table.space.find_children("*","CollisionShape3D",true,false):
   if c.get_parent().collision_layer!=walker.MASK or c.get_parent().name!="WalkCollision":continue
   var owner_mesh:MeshInstance3D=c.get_parent().get_parent() as MeshInstance3D
   if not owner_mesh or not c.shape is ConcavePolygonShape3D:
    mismatches+=1
    continue
   # Compare within the same scene: auto-generated node names/IDs and
   # animated gate angles need not be identical between independent runs.
   var current:PackedVector3Array=c.shape.get_faces()
   var original:PackedVector3Array=owner_mesh.mesh.get_faces()
   if original.is_empty():
    mismatches+=1
    continue
   var old_shape:=owner_mesh.mesh.create_trimesh_shape()
   var expected:PackedVector3Array=old_shape.get_faces()
   if not c.shape.backface_collision or current!=expected:mismatches+=1
   physical_fingerprints.append(hash(current))
   old_fingerprints.append(hash(expected))
  physical_fingerprints.sort()
  old_fingerprints.sort()
  check(not old_fingerprints.is_empty() and physical_fingerprints==old_fingerprints and mismatches==0,"all optimized colliders match original triangles including winding")
  var empty_mesh:=ArrayMesh.new()
  check(empty_mesh.create_trimesh_shape()==null,"empty mesh remains nonphysical")
  var arrays:=[]
  arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.ZERO,Vector3.ONE])
  empty_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES,arrays)
  check(empty_mesh.create_trimesh_shape()==null,"line-only mesh remains nonphysical")
  print("R24_SHAPES actual=",hash(physical_fingerprints)," reference=",hash(old_fingerprints)," compared=",old_fingerprints.size()," mismatches=",mismatches)
 await super.measure(walker,label,start,direction,open)
