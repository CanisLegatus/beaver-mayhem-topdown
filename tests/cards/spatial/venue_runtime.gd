extends SceneTree
# Contract test of two distinct 3D locations, independent world transforms,
# one persistent campaign profile and the actual production host.
const Host=preload("res://scripts/cards/shared/host.gd")
const Store=preload("res://scripts/cards/shared/store.gd")
const Surface=preload("res://scripts/cards/spatial/surface_3d.gd")
const Layout=preload("res://scripts/cards/spatial/layout_3d.gd")
var checks:=0
var failures:=0
var store:Dictionary
var location_scene:Node3D
var table_surface:Node3D
var book_anchor:Node3D
var camera:Camera3D
var ui:Control
func ck(value:bool,label:String)->void:
 checks+=1
 if not value:failures+=1;printerr("FAIL SPATIAL VENUE ",label)
func _initialize()->void:_test.call_deferred()
func mount(key:String,extent:Vector2,pose:Transform3D)->Control:
 location_scene=Node3D.new();root.add_child(location_scene);location_scene.transform=pose
 table_surface=Surface.new();location_scene.add_child(table_surface)
 book_anchor=Node3D.new();location_scene.add_child(book_anchor)
 camera=Camera3D.new();location_scene.add_child(camera)
 camera.position=Vector3(0.,maxf(extent.x,extent.y)*1.15,extent.y*.68)
 camera.look_at(location_scene.global_position,location_scene.global_basis.y);camera.current=true
 ui=Host.new();ui.setup(store,key,"solo")
 ui.attach_spatial(table_surface,book_anchor,camera,extent,Vector2(.44,.32))
 root.add_child(ui);ui.size=Vector2(960,540)
 return ui
func wait_game()->bool:
 var deadline:=Time.get_ticks_msec()+8000
 while ui._page!="game" and Time.get_ticks_msec()<deadline:await process_frame
 return ui._page=="game"
func dispose()->void:
 ui.suspend();ui.queue_free();location_scene.queue_free()
 await process_frame;await process_frame
func _test()->void:
 root.size=Vector2i(960,540);store=Store.fresh()
 var one:=Vector2(1.42,.84)
 var two:=Vector2(2.1,1.27)
 var a:=Transform3D(Basis.IDENTITY,Vector3(1,1,-2))
 var b:=Transform3D(Basis(Vector3.UP,1.17),Vector3(-8,2,5))
 mount("house:desk",one,a);await process_frame
 ck(ui.catalog.games.size()==10,"home can choose solo games with no guard dependencies")
 ui.catalog.chosen.emit("freecell","classic","solvable")
 ck(await wait_game(),"home creates certified FreeCell asynchronously")
 if ui._page!="game":quit(1);return
 await create_timer(.8).timeout
 ck(table_surface.find_children("*","MeshInstance3D",true,false).size()>0,"real 3D meshes exist under tabletop")
 ck(ui.panel.find_children("*","Control",true,false).filter(func(n):return n.get_script()!=null and String(n.get_script().resource_path).ends_with("card_board.gd")).is_empty(),"no 2D game-board in spatial mode")
 var view:Dictionary=ui.session.observe(0)
 var actions:Array=view.actions
 ck(not actions.is_empty(),"real legal move list")
 ui.panel.action_requested.emit(actions[0]);await process_frame
 ck(ui.session.data.moves==1,"one real validated move")
 var saved_home:Dictionary=ui.session.snapshot()
 ui.panel.book_requested.emit("freecell");await create_timer(.62).timeout
 ck(ui._page=="book" and is_instance_valid(ui._physical_book),"real book opens during physical game")
 if is_instance_valid(ui._physical_book):
  var book:Node3D=ui._physical_book
  ck(book.find_children("*","MeshInstance3D",true,false).size()>0,"book has physical mesh")
  ck(book.is_inspecting(),"new physical book opens into closed inspection")
  book.inspect_drag(Vector2(70.,-28.));await create_timer(.2).timeout
  book.open_from_inspection();await create_timer(.8).timeout
  ck(not book.is_inspecting(),"explicit open reveals the physical pages")
  var page:int=book.page_index
  book.next_page();await create_timer(.8).timeout
  ck(book.page_index!=page,"physical book turns a page")
  book.toggle_bookmark();await process_frame
  ui._return_book();await process_frame
  ck(ui._page=="game" and ui.session.data.state==saved_home.state,"closing book restores same rules state")
 await dispose()
 mount("inn:table",two,b);await process_frame
 ck(ui._page=="catalog","second table's independent slot empty")
 ui.catalog.chosen.emit("klondike","draw1","random")
 ck(await wait_game(),"different three-dimensional venue opens own game")
 if ui._page!="game":quit(1);return
 ck(ui.session.data.game=="klondike" and ui.session.data.id!=saved_home.id,"distinct game and session identity")
 await create_timer(.8).timeout
 ck(table_surface.find_children("*","MeshInstance3D",true,false).size()>0,"second differently rotated venue has cards")
 ck(camera.global_position.distance_to(b.origin)>1.,"different physical viewpoint")
 var saved_inn:Dictionary=ui.session.snapshot()
 await dispose()
 store=Store.restore(bytes_to_var(var_to_bytes(store)))
 mount("house:desk",one,a);await process_frame
 ck(ui._page=="game" and ui.session.data.state==saved_home.state,"home resumes exact state after save/restore")
 await dispose()
 mount("inn:table",two,b);await process_frame
 ck(ui._page=="game" and ui.session.data.state==saved_inn.state,"inn separately resumes exact state")
 ck(store.slots.size()==2,"no venue state collision")
 ck(not store.reading.is_empty(),"book progress shared independently of location")
 await dispose()
 print("SPATIAL TWO LOCATIONS ",checks-failures,"/",checks)
 quit(int(failures>0))
