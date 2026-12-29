extends SceneTree
# Real rendered screenshots of the actual portable inventory reader; requires a GPU/display.
const Reader=preload("res://scripts/books/portable_reader.gd")
const Catalog=preload("res://scripts/books/catalog.gd")
const Manuals=preload("res://scripts/jobs/manual.gd")
func _initialize()->void:
 call_deferred("_capture")
func shot(name:String)->void:
 await process_frame
 await RenderingServer.frame_post_draw
 var output:=OS.get_environment("CARD_SCREENSHOTS")
 if output.is_empty():output="user://"
 var img:=root.get_texture().get_image()
 if img==null or img.is_empty():printerr("Real graphics capture unavailable");quit(1);return
 var err:=img.save_png(output.path_join(name+".png"))
 if err!=OK:printerr("Failed capture path: ",output);quit(1)
func opened(reader:Control)->void:
 reader._fit(true)
 var p:Vector2=reader._physical_rect().get_center()*reader.size/Vector2(reader.viewport.size)
 var down:=InputEventScreenTouch.new();down.index=0;down.position=p;down.pressed=true
 reader._gui_input(down)
 var up:=InputEventScreenTouch.new();up.index=0;up.position=p;up.pressed=false
 reader._gui_input(up)
 await create_timer(.8).timeout
 if not reader._reading:printerr("Gesture did not open genuine book");quit(1)
func _capture()->void:
 root.size=Vector2i(1280,720)
 var lore=Reader.new()
 lore.setup("zamshel",Catalog.ITEMS.zamshel.title,Catalog.pages("zamshel"),0,{})
 root.add_child(lore);await create_timer(.3).timeout
 await shot("portable-zamshel-closed")
 await opened(lore)
 await shot("portable-zamshel-open")
 lore.queue_free();await process_frame
 var card=Reader.new();card.setup("b.cards.klondike",Catalog.ITEMS["b.cards.klondike"].title,Catalog.pages("b.cards.klondike"),0,{"books":{"klondike":{"chapter":"rules","page":0}}})
 root.add_child(card);await create_timer(.3).timeout
 await opened(card);await shot("portable-card-rules")
 card.queue_free();await process_frame
 var job=Manuals.volume("guard",3)
 root.add_child(job);await create_timer(.3).timeout
 await opened(job);await shot("portable-guard-legacy")
 root.size=Vector2i(390,720);await create_timer(.35).timeout
 job._fit(true);await shot("portable-guard-portrait")
 print("Captured actual portable 3D reader in five poses")
 quit()
