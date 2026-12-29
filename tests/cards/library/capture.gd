extends SceneTree
# Captures the real library with descriptors from the actual rules modules.
const Registry=preload("res://scripts/cards/shared/registry.gd")
const Catalog=preload("res://scripts/cards/library/catalog.gd")
const Reader=preload("res://scripts/cards/library/reader.gd")
const Face=preload("res://scripts/cards/shared/card_face.gd")
func _initialize()->void:
	call_deferred("_capture")
func shot(file:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var output:=OS.get_environment("CARD_SCREENSHOTS")
	if output.is_empty(): output="user://"
	img.save_png(output.path_join(file))
func _capture()->void:
	var descriptors:=Registry.descriptors()
	if descriptors.size()!=17:
		printerr("Capture requires all 17 registered games, observed ",descriptors.size())
		quit(1)
		return
	var c:=Catalog.new()
	root.add_child(c)
	c.setup(descriptors)
	await shot("library-shelf.png")
	c._detail(descriptors[0])
	await shot("library-catalog-detail.png")
	c.queue_free()
	await process_frame
	var r:=Reader.new()
	root.add_child(r)
	r.setup({},Face.make)
	if not r.open("encyclopedia","tricks"):
		quit(1)
		return
	await shot("library-annotated-page.png")
	root.size=Vector2i(390,720)
	await create_timer(.15).timeout
	await shot("library-reader-portrait.png")
	print("Saved four Godot gameplay component captures")
	quit()

