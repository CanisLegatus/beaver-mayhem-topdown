extends SceneTree
const Card=preload("res://scripts/cards/spatial/card_visual_3d.gd")
func _initialize()->void:
	call_deferred("_test")
func _test()->void:
	Card.warm()
	assert(Card._cache.size()==53)
	for face in range(53):
		var verts: Array=Card._cache[face].surface_get_arrays(0)
		for k in range(verts[Mesh.ARRAY_VERTEX].size()):
			var p:Vector3=verts[Mesh.ARRAY_VERTEX][k]
			var uv:Vector2=verts[Mesh.ARRAY_TEX_UV][k]*2048.
			var tile:int=face if p.y>0.0025 else 52
			assert(floori(uv.x/192.)==tile%8 and floori(uv.y/256.)==floori(tile/8.))
			assert(verts[Mesh.ARRAY_NORMAL][k].y>0.99 if p.y>0.0025 else verts[Mesh.ARRAY_NORMAL][k].y<-.99)
	var deck=Node3D.new()
	root.add_child(deck)
	for id in range(104):
		var c=Card.make(id,id%52,false)
		deck.add_child(c)
		var m:MeshInstance3D=c.get_child(0)
		var aabb=m.get_aabb()
		assert(absf(aabb.size.x-1.)<.001 and absf(aabb.size.z-1.4)<.001 and absf(aabb.size.y-.005)<.001)
		assert(aabb.position.y>=-.00001)
		assert(aabb.size.y*.079 < .00055)
		assert(m.mesh.get_surface_count()==2)
		assert(m.mesh.surface_get_material(0)==Card._print)
		if id>=52: assert(m.mesh==Card._cache[id%52])
		assert(c.get_child_count()==1)
		c.highlight(true)
		assert(m.get_surface_override_material(1)==Card._selected)
		c.highlight(false)
		assert(m.get_surface_override_material(1)==null)
		c.bind(id,id%52,true)
		assert(m.mesh==Card._cache[52])
	var dummy=Card.make(-1,-1,true)
	deck.add_child(dummy)
	assert(dummy.get_child(0).mesh==Card._cache[52])
	print("104 physical cards, 53 shared meshes, 2 shared materials + highlight, no duplicate viewport or Label3D")
	quit()
