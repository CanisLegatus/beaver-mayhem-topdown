extends SceneTree
# Standard native resource references allow Godot to cache one material/texture for every prop.
# Tileable custom grain/steel is shared by all rooms; separate type/content-stamped jar labels.
func _initialize()->void:
 var args:=OS.get_cmdline_user_args()
 var src:=args[0];var dst:=args[1];var premade:Dictionary={};var fail:=0;var refs:=0;var samples:=0
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dst+"/surface"))
 for file in DirAccess.get_files_at(src):
  if not file.ends_with(".glb"):continue
  var state:=GLTFState.new();var doc:=GLTFDocument.new()
  if doc.append_from_file(src.path_join(file),state)!=OK:fail+=1;continue
  var root3:=doc.generate_scene(state)
  var nodes=[root3];var seen:Dictionary={}
  while not nodes.is_empty():
   var n:Node=nodes.pop_back()
   if n!=root3:n.owner=root3
   for c in n.get_children():nodes.append(c)
   if not n is MeshInstance3D or not n.mesh:continue
   n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   for i in n.mesh.get_surface_count():
    var m=n.mesh.surface_get_material(i) as StandardMaterial3D
    if not m or not m.albedo_texture:fail+=1;continue
    var key:String=m.resource_name
    if key.is_empty():fail+=1;continue
    if not premade.has(key):
     var path:String=dst+"/surface/"+key+".res"
     var image:Image=m.albedo_texture.get_image()
     if image.is_compressed():image.decompress()
     image.generate_mipmaps()
     samples+=image.get_width()*image.get_height()
     var tx:=PortableCompressedTexture2D.new();tx.keep_compressed_buffer=true
     tx.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.88)
     m.albedo_texture=tx;m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
     if ResourceSaver.save(m,path,ResourceSaver.FLAG_COMPRESS)!=OK:fail+=1
     premade[key]=load(path)
    n.mesh.surface_set_material(i,premade[key]);seen[key]=1;refs+=1
  var path:String=dst+"/"+file.get_basename()+".scn";var ps:=PackedScene.new()
  if ps.pack(root3)!=OK or ResourceSaver.save(ps,path,ResourceSaver.FLAG_COMPRESS)!=OK:fail+=1
  # Native scenes must ONLY reference the shared finish resources, never development GLBs.
  var deps:=ResourceLoader.get_dependencies(path)
  if deps.size()!=seen.size():fail+=1;printerr("dependency count mismatch ",file,seen.keys(),deps)
  for dep in deps:
   if not dep.contains("/interior_craft/surface/"):fail+=1;printerr("unexpected dependency ",dep)
  root3.free()
 print("Material bank: ",premade.size()," shared textures, ",refs," surface refs, ",samples," base texels; failures ",fail)
 quit(1 if fail else 0)
