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
func _initialize()->void:
 call_deferred("_test")
func _test()->void:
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
 assert(not read._contents_button.visible and not read._bookmark_button.visible)
 assert(read.book.open_from_inspection())
 await create_timer(.65).timeout
 assert(read._reading and read._contents_button.visible and read._bookmark_button.visible)
 read.book.toggle_bookmark()
 assert(restored.card_book_progress().books.has("klondike"))
 read.queue_free();await process_frame
 var lore:=Reader.new()
 lore.setup("b.ledger",Cat.ITEMS["b.ledger"].title,Cat.pages("b.ledger"),2,restored.card_book_progress())
 root.add_child(lore)
 lore.progress_changed.connect(restored.set_card_book_progress)
 await process_frame
 assert(is_instance_valid(lore.book) and lore.book.is_inspecting() and lore.page_index==2)
 assert(lore.book.open_from_inspection())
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
 assert(job.book.open_from_inspection());await create_timer(.65).timeout
 assert(job._reading and restored.card_book_progress().books.has("job_guard"))
 print("18 inventory items; unique acquisition; card & lore same physical reader; old page preserved; canonical bookmarks survive snapshot")
 owner.player.free();quit()
