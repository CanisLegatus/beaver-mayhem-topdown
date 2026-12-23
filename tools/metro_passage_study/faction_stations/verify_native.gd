extends SceneTree
const ROOT:="res://assets/metro/production"
var scenes:=0;var bad:=0;var surfaces:=0;var tris:=0;var materials:Dictionary={};var textures:Dictionary={}
func _initialize()->void:
	for style in ["beaver","redneck","spacex","outcast","neutral"]:
		var paths:=[]
		for tier in ["near","far"]:
			var dir:=ROOT.path_join(style).path_join(tier);var names:=DirAccess.get_files_at(dir);var scene_names:Array=[]
			for file in names:
				if not file.ends_with(".scn"):continue
				scene_names.append(file);var path:=dir.path_join(file);var ps:=load(path) as PackedScene
				if ps==null:bad+=1;push_error("Bad scene "+path);continue
				var mesh_count:=0;var n:=ps.instantiate();var stack:Array[Node]=[n]
				while not stack.is_empty():
					var q:=stack.pop_back() as Node
					for c in q.get_children():stack.append(c)
					if not q is MeshInstance3D:continue
					mesh_count+=1;var mesh=q.mesh
					for i in mesh.get_surface_count():
						var ma:=mesh.surface_get_material(i) as BaseMaterial3D
						if ma==null or not ma.resource_path.begins_with(ROOT+"/pbr/") or ma.albedo_texture==null or not ma.albedo_texture.resource_path.begins_with(ROOT+"/pbr/"):
							bad+=1;push_error("Embedded or missing material "+path);continue
						materials[ma.resource_path]=1;textures[ma.albedo_texture.resource_path]=1;surfaces+=1;tris+=mesh.surface_get_array_index_len(i)/3
				if mesh_count==0:bad+=1;push_error("No authored model "+path)
				n.free();scenes+=1
			for key in ["entry","shaft","platform","facilities","bridge","city","city_jamb","interchange","interchange_west","galleryjoint","galleryjoint_east","galleryjoint_west","shutter_east","shutter_west","direct","direct_shutter","direct_cover","leafpublic","leafcubicle","leafjanitor"]:
				if not key+".scn" in scene_names:bad+=1;push_error("Missing asset "+style+"/"+tier+"/"+key)
			if style=="neutral" and (not "passagedress.scn" in scene_names or not "passagedress_west.scn" in scene_names):bad+=1
			paths.append(scene_names)
		if paths[0]!=paths[1]:bad+=1;push_error("Mismatched tiers "+style)
		var f:=FileAccess.open(ROOT.path_join(style).path_join("lights.json"),FileAccess.READ)
		if not f:bad+=1
		else:
			var plan=JSON.parse_string(f.get_as_text());if not plan is Dictionary or plan.get("lights",[]).is_empty():bad+=1
	print("NATIVE REOPEN ",scenes," scenes, ",surfaces," surfaces, ",tris," tris, ",materials.size()," shared materials, ",textures.size()," shared textures; errors ",bad)
	quit(0 if bad==0 and scenes==204 else 1)
