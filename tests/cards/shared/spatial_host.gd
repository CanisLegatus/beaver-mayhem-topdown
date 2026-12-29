extends SceneTree
const Host=preload("res://scripts/cards/shared/host.gd")
const Store=preload("res://scripts/cards/shared/store.gd")
const Surface=preload("res://scripts/cards/spatial/surface_3d.gd")
var n=0
var bad=0
func ck(value:bool,text:String):
 n+=1
 if not value:bad+=1;printerr("FAIL physical host ",text)
func _initialize():run.call_deferred()
func run():
 root.size=Vector2i(1280,720)
 var scene=Node3D.new();root.add_child(scene)
 var surface=Surface.new();scene.add_child(surface)
 var book=Node3D.new();scene.add_child(book)
 var cam=Camera3D.new();scene.add_child(cam);cam.position=Vector3(0,1.8,1.2);cam.look_at(Vector3.ZERO);cam.current=true
 var data=Store.fresh();var h=Host.new();h.setup(data,"house","solo")
 h.attach_spatial(surface,book,cam,Vector2(1.6,1.1),Vector2(.6,.4))
 root.add_child(h);h.size=Vector2(1280,720)
 await process_frame
 h._start_async("freecell","classic","random",13,0)
 var t=Time.get_ticks_msec()
 while h._page!="game" and Time.get_ticks_msec()-t<5000:await process_frame
 ck(h._page=="game","async provider");if h._page!="game":quit(1);return
 ck(h.panel.board==surface and surface.visible and h.mouse_filter==Control.MOUSE_FILTER_IGNORE,"only physical board, transparent host")
 var acts:Array=h.session.observe(0).actions
 surface.action_requested.emit(acts[0])
 ck(h.session.data.moves==1,"physical signal through real host")
 h.panel.book_requested.emit("freecell")
 await process_frame
 ck(h._page=="book" and is_instance_valid(h._physical_book) and not surface.visible,"3D book replaces board")
 if is_instance_valid(h._physical_book):
  await create_timer(.55).timeout
  h._physical_book.next_page();await create_timer(.8).timeout
  ck(h._physical_book.page_index>0,"physical page turns")
 h._return_book();await process_frame
 ck(h._page=="game" and h.session.data.moves==1 and surface.visible and not is_instance_valid(h._physical_book),"restored game and removed book")
 h.suspend();h.queue_free();await process_frame;ck(not surface.visible,"close removes cards")
 var library=Host.new();library.setup(data,"other_venue","library");library.attach_spatial(null,book,cam,Vector2.ONE,Vector2(.6,.4))
 root.add_child(library);library.size=Vector2(1280,720);await process_frame
 library._show_book("freecell","catalog");await process_frame
 ck(library._page=="book" and is_instance_valid(library._physical_book),"library venue without a card surface")
 library.queue_free();await process_frame
 print("SPATIAL HOST ",n-bad,"/",n);quit(int(bad>0))
