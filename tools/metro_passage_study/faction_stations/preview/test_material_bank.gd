extends SceneTree
const Fixture:=preload("res://fixture.gd")
func _initialize():call_deferred("run")
func run():
	var f:=Fixture.new();root.add_child(f);f.install(OS.get_environment("RUIN_MODELS"));var k=f.material_bank
	var bad:=0;var n:=0;var live:Dictionary={};var imgs:Dictionary={};var surface_count:=0;var mats_with_text:=0
	var stack:Array[Node]=[f]
	while not stack.is_empty():
		var p:Node=stack.pop_back()
		for c in p.get_children():stack.append(c)
		if p is MeshInstance3D and p.mesh:
			for i in p.mesh.get_surface_count():
				var m=p.mesh.surface_get_material(i);n+=1
				if not m:bad+=1;continue
				surface_count+=1;live[m.get_instance_id()]=1
				if m is BaseMaterial3D and m.albedo_texture:
					imgs[m.albedo_texture.get_instance_id()]=1;mats_with_text+=1
	n+=4
	if f.failed or k.invalid or k.manifest.is_empty():bad+=1
	if k.reused<35:bad+=1
	if live.size()!=k.pool.size() or k.pool.size()>k.manifest.materials.size():bad+=1
	if imgs.size()>k.manifest.images.size() or mats_with_text!=surface_count:bad+=1
	print("MATERIAL BANK ",n-bad,"/",n," source_materials=",k.seen," reused=",k.reused," real_materials=",live.size()," real_textures=",imgs.size()," visible_surfaces=",surface_count," failures=",bad)
	f.queue_free();await physics_frame;quit(1 if bad else 0)
