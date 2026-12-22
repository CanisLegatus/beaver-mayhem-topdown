extends SceneTree
# Cold raw GLB import in the actual game engine without a display or .import cache.
func _initialize():
	var folder:=OS.get_environment("MODEL_DIR")
	if folder.is_empty():folder="models"
	var faults:=0
	var count:=0
	for style:String in ["beaver","redneck","spacex","outcast","neutral"]:
		for route:String in ["bridge","interchange","city"]:
			var d:=GLTFDocument.new()
			var s:=GLTFState.new()
			if d.append_from_file("res://%s/%s_%s.glb"%[folder,style,route],s)!=OK:
				faults+=1; continue
			var root3:=d.generate_scene(s)
			if not root3:
				faults+=1;continue
			var children:=root3.find_children("*","MeshInstance3D",true,false)
			if root3 is MeshInstance3D:children.append(root3)
			if children.size()!=1:faults+=1
			for c in children:
				var m:Mesh=c.mesh
				var surf:=m.get_surface_count()
				if surf!=(6 if style=="spacex" else 7):faults+=1
				var tri:=0
				for i in surf:
					tri+=m.surface_get_array_index_len(i)/3
					if m.surface_get_material(i)==null:faults+=1
				if tri<100:faults+=1
				print(style," ",route," tris=",tri," surfaces=",surf)
			root3.free()
			count+=1
	print("NATIVE GLB ",folder," ",count,"/15, errors=",faults)
	quit(0 if faults==0 and count==15 else 1)
