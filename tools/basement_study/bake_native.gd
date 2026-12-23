extends SceneTree
# Pack the authored, Hullyeah-merged GLB stage as self-contained native scenes.
func _initialize()->void:
 var args:=OS.get_cmdline_user_args()
 if args.size()!=2:push_error("pass GLB input folder and native output res path");quit(2);return
 var source:=args[0];var dest:=args[1]
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dest))
 var failures:=0
 for filename in DirAccess.get_files_at(source):
  if not filename.ends_with(".glb"):continue
  var style:=filename.get_basename()
  var state:=GLTFState.new();var doc:=GLTFDocument.new()
  if doc.append_from_file(source.path_join(style+".glb"),state)!=OK:failures+=1;continue
  var scene:=doc.generate_scene(state)
  if scene==null:failures+=1;continue
  var nodes:Array[Node]=[scene]
  while not nodes.is_empty():
   var n:Node=nodes.pop_back()
   if n!=scene:n.owner=scene
   for c in n.get_children():nodes.append(c)
  # Keep the original material UVs, convert texture storage to compact portable
  # lossy buffers at bake time (no runtime model or image import).
  for material in state.get_materials():
   if not material is BaseMaterial3D or material.albedo_texture==null:continue
   var old:Texture2D=material.albedo_texture
   var image:=old.get_image()
   if image.is_compressed():image.decompress()
   var tx:=PortableCompressedTexture2D.new();tx.keep_compressed_buffer=true
   tx.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.88)
   material.albedo_texture=tx
   if material.emission_texture==old:material.emission_texture=tx
  # The source document's baked materials/textures are embedded in the scene.
  var packed:=PackedScene.new();var path:=dest.path_join(style+".scn")
  if packed.pack(scene)!=OK or ResourceSaver.save(packed,path,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)!=OK:failures+=1
  var dependencies:=ResourceLoader.get_dependencies(path)
  print(style," deps=",dependencies," bytes=",FileAccess.get_file_as_bytes(path).size())
  if not dependencies.is_empty():failures+=1
  scene.free()
 quit(failures)
