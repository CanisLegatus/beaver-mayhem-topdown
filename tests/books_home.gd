extends SceneTree
const FieldTap=preload("res://tests/field_hud_tap.gd")
const ActivityAwait=preload("res://tests/activity_await.gd")

const BookCatalog=preload("res://scripts/books/catalog.gd")
const Game=preload("res://scripts/game.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const SLOT="user://family-books-qa.dat"
var total:=0
var failed:=0

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,message:String)->void:
 total+=1
 if not ok:
  failed+=1
  printerr("FAIL books home: ",message)

func _run()->void:
 var id:=BookCatalog.FIRST
 var manuscript:=FileAccess.get_file_as_string(BookCatalog.ITEMS[id].file)
 var pages:=BookCatalog.pages(id)
 _check(pages.size()>3 and "".join(pages)==manuscript,"pages preserve the entire edited manuscript")
 _check(BookCatalog.ORDER.slice(0,3)==["zamshel","censer","thimble"] and BookCatalog.ORDER.size()==BookCatalog.ITEMS.size(),"original three author volumes retained and all new volumes indexed")
 for volume:String in BookCatalog.ORDER:
  var source:=FileAccess.get_file_as_string(BookCatalog.ITEMS[volume].file)
  _check(source.length()>(1200 if volume in ["zamshel","censer","thimble"] else 0) and "".join(BookCatalog.pages(volume))==source,"every volume has its own complete paginated story")

 _check(manuscript.contains("хозяйские места") and manuscript.contains("первые двадцать монет") and manuscript.contains("это были газы"),"author's anchors remain")
 var game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,1)
 game.resume()
 game.sound.muted=true
 game.player.position=game.level.home_site.door
 game.level.stream_at(game.player.position,true)
 await physics_frame;await physics_frame
 game.interact()
 if game.home_room==null:
  _check(false,"real house entry");quit(1);return
 var house=game.home_room
 var at_shelf:Vector2=house.bookshelf_interaction_point()
 _check(at_shelf.is_finite() and house.shelf_items.size()==1,"real movable bookcase, reachable from the floor")
 house.avatar=house.cell_center(Vector2i(9,8))
 await process_frame;await process_frame
 var action:Button=game.view.hud.interact
 _check(not game.inventory.owns_book(id) and game.book_library==null and not (action.visible and action.tooltip_text=="Книжная полка"),"the shared HUD cannot open the bookcase from afar")
 house.avatar=at_shelf
 await process_frame;await process_frame
 _check(action.is_visible_in_tree() and action.tooltip_text=="Книжная полка" and not house.book_button.visible,"the shared HUD exposes the only bookcase action by the shelf")
 await FieldTap.tap(action)
 var shelf:Control=game.book_library
 _check(shelf!=null and game.mode=="book_library" and shelf.actions.size()==preload("res://scripts/books/catalog.gd").ORDER.size(),"all authored volumes are selectable on the real bookcase")
 if shelf==null:
  quit(1);return
 shelf.actions[id].pressed.emit()
 shelf.actions["censer"].pressed.emit()
 _check(game.inventory.owns_book(id) and game.inventory.owns_book("censer") and not game.inventory.owns_book("thimble"),"each copy moves into a separate inventory slot")
 shelf.actions[id].pressed.emit()
 await ActivityAwait.mounted(game,"book_reader")
 var reader=game.book_reader
 if reader==null:
  _check(false,"reader opens at home");quit(1);return
 _check(game.mode=="reading" and house.suspended and not house.visible,"home remains suspended while inspecting the book")
 reader.open_book()
 await create_timer(0.9).timeout
 reader.request_turn(1)
 var deadline:=Time.get_ticks_msec()+3000
 while game.inventory.book_page(id)!=1 and Time.get_ticks_msec()<deadline:
  await create_timer(0.02).timeout
 _check(game.inventory.book_page(id)==1 and game.inventory.book_page("censer")==0,"physical turn updates that book’s bookmark only")
 reader.close_reader()
 await process_frame;await process_frame
 _check(game.mode=="book_library" and game.book_library.selection==id and house.suspended,"close restores selected library volume")
 game.book_library.cancel()
 await process_frame;await process_frame
 _check(game.mode=="home" and not house.suspended and house.visible,"closing library restores home")
 _check(Save.new().save_game(game,SLOT)==OK,"save owned book and current page")
 game.home_room.avatar=game.home_room.cell_center(preload("res://scripts/home/state.gd").ENTRY)
 game.home_room.interact()
 _check(game.mode=="playing","exit through the porch")
 _check(Save.new().load_game(game,SLOT)==OK and game.inventory.owns_book(id) and game.inventory.book_page(id)==1,"loading restores the portable book and bookmark")
 game.player.position+=Vector2(256,0)
 game.view.inventory_panel()
 var books:Button=game.view.panel.find_child("InventoryTab_books",true,false)
 _check(is_instance_valid(books),"book tab visible in outdoor inventory")
 if not is_instance_valid(books):
  DirAccess.remove_absolute(SLOT);quit(1);return
 await FieldTap.tap(books)
 var carried:Control=game.view.panel.find_child("InventoryDossier",true,false)
 _check(is_instance_valid(carried) and carried.find_child("InventoryItem_"+id,true,false)!=null and carried.find_child("InventoryItem_censer",true,false)!=null and carried.find_child("InventoryItem_thimble",true,false)==null,"traveling inventory shows only the picked-up volumes")
 var read_button:Button=game.view.panel.find_child("InventoryReadBook",true,false)
 if not is_instance_valid(read_button):
  DirAccess.remove_absolute(SLOT);quit(1);return
 await FieldTap.tap(read_button)
 await ActivityAwait.mounted(game,"book_reader")
 _check(game.mode=="reading" and game.book_reader!=null and not game.simulating(),"read away from the shelf")
 if game.book_reader==null:
  DirAccess.remove_absolute(SLOT);quit(1);return
 _check(game.book_reader.page_index==1,"reopens at bookmark")
 game.book_reader.close_reader()
 await process_frame;await process_frame
 _check(game.mode=="inventory" and game.book_reader==null,"close returns to the outdoor inventory")
 DirAccess.remove_absolute(SLOT)
 game.queue_free()
 await process_frame
 print("Books through the house and inventory: %d checks, %d failures."%[total,failed])
 quit(1 if failed>0 else 0)
