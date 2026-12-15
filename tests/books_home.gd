extends SceneTree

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
 house.book_button.pressed.emit()
 _check(not game.inventory.owns_book(id) and not house.book_button.visible,"no book generated from afar")
 house.avatar=at_shelf
 await process_frame;await process_frame
 _check(house.book_button.visible and house.book_button.text=="Взять книгу","take action appears by the bookcase")
 house.book_button.pressed.emit()
 await process_frame;await process_frame
 _check(game.inventory.owns_book(id) and house.book_button.text=="Читать книгу","tale physically acquired in the inventory")
 house.book_button.pressed.emit()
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
 _check(game.inventory.book_page(id)==1,"physical turn updates the bookmark")
 reader.close_reader()
 await process_frame;await process_frame
 _check(game.mode=="home" and not house.suspended and house.visible,"close restores home")
 _check(Save.new().save_game(game,SLOT)==OK,"save owned book and current page")
 game.home_room.avatar=game.home_room.cell_center(preload("res://scripts/home/state.gd").ENTRY)
 game.home_room.interact()
 _check(game.mode=="playing","exit through the porch")
 _check(Save.new().load_game(game,SLOT)==OK and game.inventory.owns_book(id) and game.inventory.book_page(id)==1,"loading restores the portable book and bookmark")
 game.player.position+=Vector2(256,0)
 game.view.inventory_panel()
 var read_button:Button
 for child in game.view.panel.get_children():
  if child is Button and child.text.contains("Сказ о Замшеле"):read_button=child;break
 _check(read_button!=null,"book listed in outdoor inventory")
 if read_button==null:
  DirAccess.remove_absolute(SLOT);quit(1);return
 read_button.pressed.emit()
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
