extends SceneTree
## Editor-time conversion of losslessly packed station models to native immutable PackedScene references.
## Runtime never invokes GLTF import or constructs geometry. The PBR material and texture resources are shared by content identity.
const DEST:="res://assets/metro/production"
var mats:Dictionary={}
var images:Dictionary={}
var failures:=0
var count:=0
func fail(msg:String)->void:
	failures+=1;push_error(msg)
func save_resource(r:Resource,path:String)->bool:
	if ResourceSaver.save(r,path,ResourceSaver.FLAG_CHANGE_PATH|ResourceSaver.FLAG_COMPRESS)!=OK:
		fail("Can't save "+path);return false
	r.take_over_path(path);return true
func bake(folder:String,faction:String,rel:String,manifest:Dictionary)->void:
	var input:=folder.path_join(rel);var d:=GLTFDocument.new();var s:=GLTFState.new()
	if d.append_from_file(input,s)!=OK:fail("GLTF import "+input);return
	var root:=d.generate_scene(s);if not root:fail("GLTF scene "+input);return
	var signatures:Array=manifest.rooms[rel];var native:=s.get_materials();if signatures.size()!=native.size():fail("material manifest mismatch "+input);root.free();return
	var repl:Dictionary={}
	for i in native.size():
		var original:Material=native[i];var key:String=signatures[i]
		if not mats.has(key):
			var m:=original as BaseMaterial3D;var tk:Array=manifest.materials[key].images
			if tk.size()!=1 or m==null or m.albedo_texture==null:fail("unrecognized PBR slots "+input);root.free();return
			var hash:String=tk[0];var tx:=m.albedo_texture
			if not images.has(hash):
				if not save_resource(tx,DEST.path_join("pbr/"+hash+".res")):root.free();return
				images[hash]=tx
			m.albedo_texture=images[hash]
			if m.emission_texture:m.emission_texture=images[hash]
			if not save_resource(m,DEST.path_join("pbr/material-"+key+".res")):root.free();return
			mats[key]=m
		repl[original.get_instance_id()]=mats[key]
	var nodes:Array[Node]=[root];var surfaces:=0;var triangles:=0
	while not nodes.is_empty():
		var n:=nodes.pop_back() as Node
		if n!=root:n.owner=root
		for q in n.get_children():nodes.append(q)
		if not n is MeshInstance3D:continue
		var mesh:Mesh=(n as MeshInstance3D).mesh
		if not mesh is ArrayMesh:fail("Unexpected non-mesh art "+input);continue
		for i in mesh.get_surface_count():
			var old:Material=mesh.surface_get_material(i)
			if not old or not repl.has(old.get_instance_id()):fail("Unmapped material "+input);continue
			var picked:Material=repl[old.get_instance_id()]
			if faction=="spacex" and rel.get_file()=="bridge.glb" and old.resource_name=="glow":
				var ribbon:=DEST.path_join("spacex/transfer_wayfinding.tres")
				if not ResourceLoader.exists(ribbon):fail("Missing supplied guide shader "+ribbon);continue
				picked=load(ribbon)
			(mesh as ArrayMesh).surface_set_material(i,picked);surfaces+=1
			triangles+=(mesh as ArrayMesh).surface_get_array_index_len(i)/3
	var p:=PackedScene.new();if p.pack(root)!=OK:fail("pack "+input);root.free();return
	var target:=DEST.path_join(faction).path_join(rel.get_basename()+".scn")
	if save_resource(p,target):count+=1;print("BAKE ",faction," ",rel," ",surfaces," surfaces ",triangles," tris")
	root.free()
func _initialize()->void:
	var args:=OS.get_cmdline_user_args();var source:=args[0] if not args.is_empty() else ProjectSettings.globalize_path("res://packed")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST.path_join("pbr")))
	for style in ["beaver","redneck","spacex","outcast","neutral"]:
		var folder:=source.path_join(style);var file:=FileAccess.open(folder.path_join("materials.json"),FileAccess.READ)
		if not file:fail("Missing manifest "+folder);continue
		var manifest:Dictionary=JSON.parse_string(file.get_as_text())
		for tier in ["near","far"]:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST.path_join(style).path_join(tier)))
		var res:=DirAccess.copy_absolute(folder.path_join("views.json"),ProjectSettings.globalize_path(DEST.path_join(style).path_join("lights.json")))
		if res!=OK:fail("light plan "+style)
		for rel in manifest.rooms:bake(folder,style,rel,manifest)
	print("NATIVE BAKE ",count," rooms ",mats.size()," shared materials ",images.size()," shared textures; errors ",failures)
	quit(0 if failures==0 else 1)
