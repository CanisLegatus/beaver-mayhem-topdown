extends Node3D
## Review project only. Faction shells have identical certified, unblocked door openings. No game script is edited.
const Door:=preload("res://hinged_leaf.gd")
const MAP:=[
	["wc",5.05,-4.35,1.18,2.2,"leafpublic"],["staff",5.05,.95,1.18,2.2,"leafpublic"],
	["cubicle_a",8.03,-6.15,.85,1.87,"leafcubicle"],["cubicle_b",8.03,-4.20,.85,1.87,"leafcubicle"],
	["janitor",8.75,2.35,.86,2.07,"leafjanitor"]]
var doors:Dictionary={}
var failed:=false
var prototypes:Dictionary={}
var material_bank:=preload("res://material_bank.gd").new()
var visuals:Dictionary={}
func import_model(folder:String,id:String)->Node3D:
	if not prototypes.has(id):
		var doc:=GLTFDocument.new();var st:=GLTFState.new()
		if doc.append_from_file(folder.path_join(id+".glb"),st)!=OK:failed=true;push_error("Missing native GLB "+id);return null
		prototypes[id]=doc.generate_scene(st)
		material_bank.bind(prototypes[id],folder,id,st)
		if material_bank.invalid:failed=true
	return prototypes[id].duplicate() as Node3D
func _exit_tree():
	for proto in prototypes.values():
		proto.free()
	prototypes.clear()
func wall(at:Vector3,size:Vector3)->void:
	var col:=CollisionShape3D.new();var b:=BoxShape3D.new();b.size=size;col.shape=b
	var body:=StaticBody3D.new();body.position=at;body.collision_layer=4;body.collision_mask=1;add_child(body);body.add_child(col)
func partition(x:float,lo:float,hi:float,height:float,keys:Array)->void:
	var cursor:=lo
	for key in keys:
		var d:Array=MAP[key]
		var a:float=d[2]-d[3]*.5;var b:float=d[2]+d[3]*.5
		if a-cursor>.005:wall(Vector3(x,height*.5,(a+cursor)*.5),Vector3(.085,height,a-cursor))
		if height>d[4]+.01:wall(Vector3(x,(height+d[4])*.5,d[2]),Vector3(.085,height-d[4],d[3]))
		cursor=b
	if hi-cursor>.005:wall(Vector3(x,height*.5,(hi+cursor)*.5),Vector3(.085,height,hi-cursor))
func install(folder:String,with_models:bool=true)->void:
	if with_models:
		for id in ["entry","shaft","platform","facilities","bridge","city","interchange"]:
			var n:=import_model(folder,id)
			if not n:continue
			add_child(n);visuals[id]=n
			if id in ["bridge","interchange"]:n.position.y=-6.4
		for layer in ["passagedress","galleryjoint"]:
			if FileAccess.file_exists(folder.path_join(layer+".glb")):
				var wear:=import_model(folder,layer)
				if wear:add_child(wear);visuals[layer]=wear
	partition(5.05,-7.68,4.03,3.85,[0,1])
	partition(8.03,-7.46,-3.15,1.99,[2,3])
	partition(8.75,1.58,3.87,2.53,[4])
	wall(Vector3(8.0,-.17,-1.7),Vector3(7,.32,12.6))
	for z in [-7.48,-1.34,3.88]:wall(Vector3(8.0,1.53,z),Vector3(5.9,3.07,.08))
	wall(Vector3(10.94,1.53,-1.70),Vector3(.08,3.07,11.50))
	for z in [-7.46,-5.17,-3.15]:wall(Vector3(9.49,1.04,z),Vector3(2.89,1.90,.075))
	wall(Vector3(9.84,1.25,1.58),Vector3(2.17,2.53,.08))
	for spec in MAP:
		var d:=Door.new();d.name=spec[0];add_child(d)
		if with_models:
			var leaf:=import_model(folder,spec[5])
			if leaf:d.add_child(leaf)
		d.install(Vector3(spec[1],0.,spec[2]-spec[3]*.5),spec[3],spec[4],.155 if str(spec[0]).begins_with("cubicle") else .035)
		doors[spec[0]]=d
func use_nearby(from:Vector3)->bool:
	var nearest:Node=null;var distance:=1.751
	for key in doors:
		var d:Node=doors[key];var h:Vector3=d.handle()
		if from.distance_to(h)<distance:
			distance=from.distance_to(h);nearest=d
	if not nearest:return false
	# A wall, other leaf or partition must not be interactable through. Ignore the target leaf itself.
	var q:=PhysicsRayQueryParameters3D.create(from,nearest.handle(),6,[nearest.get_rid()])
	if from.distance_to(nearest.handle())>.12 and not get_world_3d().direct_space_state.intersect_ray(q).is_empty():return false
	return nearest.interact(from)
