extends SceneTree
# Offline Blender glTF -> four compressed portable native mesh banks.
func _initialize()->void:
 var args:=OS.get_cmdline_user_args()
 if args.size()!=1:quit(2);return
 var fail:=0
 for group in ["vessels","produce","packages","cooked"]:
  var state:=GLTFState.new()
  var doc:=GLTFDocument.new()
  var result:=doc.append_from_file(args[0].path_join(group+".glb"),state)
  if result!=OK:push_error(group+": "+error_string(result));fail+=1;continue
  var imported:=doc.generate_scene(state)
  var bank:=Node3D.new();bank.name="KitchenStock"
  var meshes:Dictionary={}
  for n in imported.find_children("*","MeshInstance3D",true,false):
   var mesh:Mesh=n.mesh
   if mesh==null:fail+=1;continue
   # GLTF uses shared materials, but a compatibility import can leave the
   # attribute untoggled. Explicitly enable the baked linear vertex pigment.
   for surface in mesh.get_surface_count():
    var material:=mesh.surface_get_material(surface) as StandardMaterial3D
    if material!=null:
     material.vertex_color_use_as_albedo=true
     material.vertex_color_is_srgb=false
   var id:=String(n.name)
   var tris:=mesh.get_faces().size()/3
   if tris<24 or mesh.get_surface_count()>4:push_error("Asset budget "+id);fail+=1
   print("BAKED ",id," ",tris," triangles ",mesh.get_surface_count()," surfaces ",mesh.get_aabb())
   meshes[id]=mesh
  bank.set_meta("stock_meshes",meshes)
  var native:=PackedScene.new()
  if native.pack(bank)!=OK or ResourceSaver.save(native,"res://assets/interior_craft/kitchen_stock_"+group+".scn",ResourceSaver.FLAG_COMPRESS)!=OK:fail+=1
  bank.free();imported.free()
  print("BANK ",group," assets=",meshes.size())
 quit(1 if fail else 0)
