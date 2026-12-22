extends RefCounted
## Canonical material identity uses the packer's signature of ALL PBR properties, samplers and images;
## materials that merely share a label or look similar are never coalesced.
var manifest:Dictionary={}
var pool:Dictionary={};var textures:Dictionary={}
var source_root:="";var seen:=0;var reused:=0;var bound:=0;var invalid:=false
func setup(folder:String)->void:
	var path:=folder.get_base_dir().path_join("materials.json")
	if source_root==path:return
	source_root=path;manifest={};pool.clear();textures.clear();seen=0;reused=0;bound=0;invalid=false
	if not FileAccess.file_exists(path):return # Original embedded GLBs remain a valid baseline.
	var fi:=FileAccess.open(path,FileAccess.READ);var raw=JSON.parse_string(fi.get_as_text())
	if raw is Dictionary and raw.has("rooms") and raw.has("materials"):manifest=raw
	else:invalid=true;push_error("Malformed station material signature manifest")
func bind(root:Node3D,folder:String,id:String,state:GLTFState)->void:
	setup(folder)
	if manifest.is_empty():return
	var signatures:Array=manifest.rooms.get(folder.get_file()+"/"+id+".glb",[])
	var old:=state.get_materials()
	if old.size()!=signatures.size():invalid=true;push_error("Unexpected GLTF material count: "+id);return
	var replacements:Dictionary={}
	for i in signatures.size():
		var m:=old[i] as Material;var key:String=signatures[i];seen+=1
		if not m:invalid=true;push_error("Absent GLTF material");return
		if not pool.has(key):
			pool[key]=m
			# The present kit is albedo-only, with roughness, emission and metal as parameters.
			# Never substitute non-albedo maps if a future kit adds multiple texture slots.
			var meta:Dictionary=manifest.materials[key]
			if m is BaseMaterial3D and meta.images.size()==1:
				var bm:=m as BaseMaterial3D;var albedo:=bm.albedo_texture;var tk:String=meta.images[0]
				if albedo!=null:
					if textures.has(tk):bm.albedo_texture=textures[tk]
					else:textures[tk]=albedo
		else:reused+=1
		replacements[m.get_instance_id()]=pool[key]
	var nodes:Array[Node]=[root]
	while not nodes.is_empty():
		var n:Node=nodes.pop_back()
		for q in n.get_children():nodes.append(q)
		if not n is MeshInstance3D:continue
		var mesh:Mesh=(n as MeshInstance3D).mesh
		if not mesh is ArrayMesh:continue
		for i in mesh.get_surface_count():
			var m:Material=mesh.surface_get_material(i)
			if not m:continue
			if not replacements.has(m.get_instance_id()):invalid=true;push_error("Unmapped mesh surface "+id);continue
			(mesh as ArrayMesh).surface_set_material(i,replacements[m.get_instance_id()]);bound+=1
