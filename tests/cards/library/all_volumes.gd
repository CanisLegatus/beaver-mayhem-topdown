extends SceneTree
# Run only in the integrated checkout; no sample books or fake card rendering.
const Reader=preload("res://scripts/cards/library/reader.gd")
const Catalog=preload("res://scripts/cards/library/catalog.gd")
const Card=preload("res://scripts/cards/shared/card_face.gd")
const Registry=preload("res://scripts/cards/shared/registry.gd")
func _initialize()->void:
	call_deferred("_test")
func _test()->void:
	var info:=Registry.descriptors()
	if info.size()!=17:
		printerr("missing provider descriptors: ",info.size())
		quit(1)
		return
	var c:=Catalog.new()
	root.add_child(c)
	c.setup(info,{},true)
	if c.grid.get_child_count()!=18:
		quit(1)
		return
	var model=load("res://assets/cards/book_covers/card_library.glb")
	if not model is PackedScene:
		printerr("Missing authored 3D bookshelf")
		quit(1)
		return
	var rack=model.instantiate()
	root.add_child(rack)
	var surfaces=0
	for m in rack.find_children("*","MeshInstance3D",true,false):
		surfaces+=m.mesh.get_surface_count()
	if surfaces!=4:
		printerr("Unexpected shelf materials ",surfaces)
		quit(1)
		return
	rack.queue_free()
	c.queue_free()
	var r:=Reader.new()
	root.add_child(r)
	r.setup({},Card.make)
	var count:=0
	var diagrams:=0
	var actual_cards:=0
	var ids:Array=info.map(func(x):return x.id)
	ids.append("encyclopedia")
	for id in ids:
		if not r.open(id):
			printerr("Cannot open: ",id)
			quit(1)
			return
		for i in range(r.index.size()):
			r.goto_page(i)
			count+=1
			for e in r.index[i].content.get("examples",[]):
				diagrams+=1
				for z in e.zones:
					actual_cards+=z.cards.size()
			await process_frame
	print("17 real game descriptors; 18/18 books; ",count," pages; ",diagrams," diagrams; ",actual_cards," rendered cards; ",surfaces," rack materials")
	quit()

