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
 var old=h.session.snapshot()
 h.set_spatial_look(false);await process_frame
 ck(not h.panel.visible and not h.spatial_click(Vector2(640,360)) and surface.visible,"swipe away hides all HUD without moving physical cards")
 ck(h.session.data.state==old.state and h.session.data.moves==old.moves,"swipe preserves same cards")
 h.set_spatial_look(true);await process_frame
 ck(h.panel.visible and h.mouse_filter==Control.MOUSE_FILTER_IGNORE,"look back restores compact HUD")
 ck(h.panel.get_theme_stylebox("panel") is StyleBoxEmpty and not h.panel._command_popup.visible,"no persistent menu or opaque overlay")
 var acts:Array=h.session.observe(0).actions
 surface.action_requested.emit(acts[0])
 ck(h.session.data.moves==1,"physical signal through real host")
 h.panel.book_requested.emit("freecell")
 await process_frame
 ck(h._page=="book" and is_instance_valid(h._physical_book) and not surface.visible,"3D book replaces board")
 if is_instance_valid(h._physical_book):
  ck(h._physical_book.is_inspecting() and h._inspect_bar.visible and not h._read_bar.visible,"book initially closed, explicit open")
  ck(h.spatial_book_drag(Vector2(24,12)),"closed cover allows inspection drag")
  h._open_book_from_inspection()
  await create_timer(.65).timeout
  ck(not h._physical_book.is_inspecting() and h._read_bar.visible and not h.spatial_book_drag(Vector2(1,1)),"opened book no longer rotates")
  h._physical_book.next_page();await create_timer(.8).timeout
  ck(h._physical_book.page_index>0,"physical page turns")
  h._close_book_to_inspection();await create_timer(.65).timeout
  ck(h._physical_book.is_inspecting() and h._inspect_bar.visible,"close returns to inspecting cover")
 h._return_book();await process_frame
 ck(h._page=="game" and h.session.data.moves==1 and surface.visible and not is_instance_valid(h._physical_book),"restored game and removed book")
 h.suspend();h.queue_free();await process_frame;ck(not surface.visible,"close removes cards")
 var library=Host.new();library.setup(data,"other_venue","library");library.attach_spatial(null,book,cam,Vector2.ONE,Vector2(.6,.4))
 root.add_child(library);library.size=Vector2(1280,720);await process_frame
 var owned_books:Array=[]
 var canonical:Dictionary={"font_px":24,"books":{}}
 var writes:Array=[]
 library.set_book_take(func(id:String):owned_books.append(id);return true,func(id:String):return owned_books.has(id),func():return canonical.duplicate(true),func(progress:Dictionary):
  canonical.clear();canonical.merge(progress.duplicate(true));writes.append(progress.duplicate(true)))
 library._show_book("freecell","catalog");await process_frame
 ck(library._page=="book" and is_instance_valid(library._physical_book),"library venue without a card surface")
 ck(absf(library._physical_book.font_scale-1.2)<.01 and not writes.is_empty(),"inventory reading progress canonical and written at setup")
 if is_instance_valid(library._inspect_bar):
  for b in library._inspect_bar.get_children():
   if b is Button and b.text=="Взять":b.pressed.emit();break
 ck(owned_books==["freecell"] and library._page=="catalog","explicit take invokes provided real-inventory callback once")
 library._show_book("freecell","catalog");await process_frame
 var disabled_owned=false
 for b in library._inspect_bar.get_children():
  if b is Button and b.text=="В инвентаре":disabled_owned=b.disabled
 ck(disabled_owned,"already owned volume cannot be retaken")
 library.queue_free();await process_frame
 var poker=Host.new();poker.setup(data,"other_venue","multi");poker.attach_spatial(surface,book,cam,Vector2(1.6,1.1),Vector2(.6,.4))
 root.add_child(poker);poker.size=Vector2(1280,720);poker._start_async("holdem","standard","random",13,0)
 t=Time.get_ticks_msec()
 while poker._page!="game" and Time.get_ticks_msec()-t<5000:await process_frame
 while poker._page=="game" and not poker.session._human_turn() and Time.get_ticks_msec()-t<5000:await process_frame
 ck(poker._page=="game" and poker.panel._command_button.visible,"poker necessary commands accessible")
 if poker._page=="game":
  poker.panel._spatial_popup()
  ck(poker.panel._command_popup.visible and poker.panel.action_list.get_child_count()>0,"explicit popup contains real legal commands")
  poker.set_spatial_look(false)
  ck(not poker.panel._command_popup.visible and not poker.panel.visible,"looking away closes action popup")
  poker.set_spatial_look(true)
  ck(poker.panel.visible and not poker.panel._command_popup.visible,"return does not force popup")
 poker.suspend();poker.queue_free();await process_frame
 print("SPATIAL HOST ",n-bad,"/",n);quit(int(bad>0))
