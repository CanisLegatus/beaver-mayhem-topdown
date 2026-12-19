extends SceneTree

const PREFIX:="res://assets/metro_consists/neutral"
const Parts=[["Pioneer",3,6208],["Service",2,6720],["Door",2,108],["Gangway",1,192]]

func _initialize()->void:_check.call_deferred()

func _check()->void:
 for part:Array in Parts:
  var mesh:=ResourceLoader.load(PREFIX+part[0]+".res") as ArrayMesh
  if mesh==null or mesh.get_surface_count()!=part[1]:
   push_error("Neutral mesh surface mismatch: "+part[0]);quit(1);return
  var triangles:=0
  for i in mesh.get_surface_count():
   var indices:PackedInt32Array=mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
   triangles+=indices.size()/3
  if triangles!=part[2]:
   push_error("Neutral mesh triangle mismatch: "+part[0]);quit(2);return
 var atlas:=ResourceLoader.load(PREFIX+".res") as PortableCompressedTexture2D
 if atlas==null or atlas.get_size()!=Vector2(1024,1024):
  push_error("Neutral atlas mismatch");quit(3);return
 var sparks:=preload("res://scripts/transit/metro_neutral_fault.gd").new()
 root.add_child(sparks);sparks.set_process(false)
 if not sparks.position.is_equal_approx(Vector3(2.477,2.38,.727)) or sparks.multimesh.visible_instance_count!=0 or sparks.get_child_count()!=0:
  push_error("Neutral spark anchor or idle budget mismatch");quit(4);return
 sparks._begin_burst();sparks._process(.01)
 if sparks.multimesh.visible_instance_count<5 or sparks.multimesh.visible_instance_count>9:
  push_error("Neutral spark burst budget mismatch");quit(5);return
 sparks._process(.25)
 if sparks.multimesh.visible_instance_count!=0:
  push_error("Neutral spark lifetime mismatch");quit(6);return
 print("PASS Neutral Sculta train: four ArrayMeshes / 23,408 triangles, 1024² atlas, anchored and bounded sparks.")
 quit(0)
