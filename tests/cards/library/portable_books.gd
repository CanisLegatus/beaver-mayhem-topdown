extends SceneTree
const Bag=preload("res://scripts/systems/inventory.gd")
const Cat=preload("res://scripts/books/catalog.gd")
const Manuals=preload("res://scripts/jobs/manual.gd")
const Reader=preload("res://scripts/books/portable_reader.gd")
class Owner extends RefCounted:
 var player:Node=Node.new()
 var damage_level:=0
 var rate_level:=0
class ModelPlayer extends Node:
 var max_hp=100
# Send actual portable Control's touch events, never call a hidden button.
func touch(reader:Control,at:Vector2,pressed:bool)->void:
 var e:=InputEventScreenTouch.new();e.index=0;e.position=at;e.pressed=pressed;reader._gui_input(e)
func drag(reader:Control,at:Vector2,relative:Vector2)->void:
 var e:=InputEventScreenDrag.new();e.index=0;e.position=at;e.relative=relative;reader._gui_input(e)
func tap(reader:Control,at:Vector2)->void:
 touch(reader,at,true);touch(reader,at,false)
func local_point(reader:Control,p:Vector2)->Vector2:
 return p*reader.size/Vector2(reader.viewport.size)
func open_by_touch(reader:Control)->void:
 reader._fit(true)
 var center:=local_point(reader,reader._physical_rect().get_center())
 assert(reader.book.hit_book(reader._screen_point(center)))
 tap(reader,center)
func dismiss_down(reader:Control)->void:
 var outside:=Vector2(3.,reader.size.y*.32)
 assert(reader.book.book_hit(reader._screen_point(outside))=="outside")
 touch(reader,outside,true);drag(reader,outside+Vector2(0,90),Vector2(0,90));touch(reader,outside+Vector2(0,90),false)
func _initialize()->void:
 call_deferred("_test")
func _test()->void:
 root.size=Vector2i(960,540)
 await process_frame
 var owner:=Owner.new();owner.player.free();owner.player=ModelPlayer.new()
 var bag:=Bag.new();bag.setup(owner)
 assert(Cat.CARD_IDS.size()==18)
 for id in Cat.CARD_IDS:
  assert(Cat.ITEMS.has(Cat.item_for_card(id)))
  assert(Cat.ITEMS[Cat.item_for_card(id)].purchase_only)
  assert(bag.take_card_book(id))
  assert(bag.owns_card_book(id))
  assert(not bag.take_card_book(id))
 assert(not bag.take_card_book("not-a-real-book"))
 assert(bag.take_book("b.ledger"))
 bag.mark_book("b.ledger",2)
 bag.set_card_book_progress({"font_px":24,"books":{"klondike":{"chapter":"rules","page":1,"sub":2,"marks":["walkthrough:0"]}}})
 var save:Dictionary=bag.snapshot()
 var restored:=Bag.new();restored.setup(owner);restored.restore(save)
 assert(restored.book_marks.size()==19 and restored.book_page("b.ledger")==2)
 assert(restored.card_book_progress().books.klondike.sub==2)
 assert(restored.card_book_progress().books.klondike.marks==["walkthrough:0"])
 var read:=Reader.new()
 read.setup("b.cards.klondike",Cat.ITEMS["b.cards.klondike"].title,Cat.pages("b.cards.klondike"),0,restored.card_book_progress())
 root.add_child(read)
 read.progress_changed.connect(restored.set_card_book_progress)
 await process_frame
 assert(is_instance_valid(read.book) and read.book.is_inspecting() and not read._reading)
 assert(read.find_children("*","Button",true,false).is_empty())
 # A vertical drag in the body rotates pitch rather than closing.
 read._fit(true)
 var c:=local_point(read,read._physical_rect().get_center())
 var original_pitch:float=read.book.get("_pitch")
 touch(read,c,true);drag(read,c+Vector2(0,30),Vector2(0,30));touch(read,c+Vector2(0,30),false)
 assert(read.book.is_inspecting() and not is_equal_approx(original_pitch,float(read.book.get("_pitch"))))
 open_by_touch(read)
 await create_timer(.65).timeout
 assert(read._reading and read.find_children("*","Button",true,false).is_empty())
 read._fit(true)
 var bounds:Rect2=read._physical_rect()
 print("OPEN LANDSCAPE bounds=",bounds.size/Vector2(read.viewport.size))
 assert(bounds.size.y/float(read.viewport.size.y)>.82)
 assert(bounds.position.y>=0. and bounds.end.y<=float(read.viewport.size.y))
 # Swipe from inside right leaf to left, then deliberately down outside.
 var old_page:int=read.book.page_index
 var start:=local_point(read,bounds.get_center()+Vector2(bounds.size.x*.25,0))
 touch(read,start,true);drag(read,start-Vector2(90,0),Vector2(-90,0));touch(read,start-Vector2(90,0),false)
 await create_timer(.7).timeout
 assert(read.book.page_index>old_page)
 dismiss_down(read);await create_timer(.65).timeout
 assert(read.book.is_inspecting())
 open_by_touch(read);await create_timer(.65).timeout
 assert(read._reading)
 read.book.toggle_bookmark()
 assert(restored.card_book_progress().books.has("klondike"))
 read.queue_free();await process_frame
 var lore:=Reader.new()
 lore.setup("b.ledger",Cat.ITEMS["b.ledger"].title,Cat.pages("b.ledger"),2,restored.card_book_progress())
 root.add_child(lore)
 lore.progress_changed.connect(restored.set_card_book_progress)
 await process_frame
 assert(is_instance_valid(lore.book) and lore.book.is_inspecting() and lore.page_index==2)
 open_by_touch(lore)
 await create_timer(.65).timeout
 assert(lore._reading)
 lore.book.toggle_bookmark()
 assert(restored.card_book_progress().books.has("b.ledger"))
 assert(restored.card_book_progress().books.has("klondike"))
 lore.queue_free();await process_frame
 var job=Manuals.volume("guard",3,restored.card_book_progress())
 assert(job!=null)
 job.progress_changed.connect(restored.set_card_book_progress)
 root.add_child(job);await process_frame
 assert(job.book.is_inspecting() and job.page_index==3)
 open_by_touch(job);await create_timer(.65).timeout
 assert(job._reading and restored.card_book_progress().books.has("job_guard"))
 root.size=Vector2i(390,720);await create_timer(.2).timeout
 job._fit(true);var portrait:Rect2=job._physical_rect();assert(portrait.size.x/float(job.viewport.size.x)>.86 and portrait.position.x>=0. and portrait.end.x<=float(job.viewport.size.x))
 dismiss_down(job);await create_timer(.65).timeout
 assert(job.book.is_inspecting())
 var closed_result:Array=[];job.closed.connect(func(page):closed_result.append(page))
 dismiss_down(job);assert(closed_result.size()==1)
 print("18 inventory items; unique acquisition; cards/lore/manual same physical reader; no buttons, tap and swipe, body pitch, large bounds, portrait fit, close and put-away; old page and canonical bookmarks preserved")
 owner.player.free();quit()
