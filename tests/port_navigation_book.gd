extends SceneTree
const Hub=preload("res://scripts/jobs/port_hub/lab.gd")
const Inventory=preload("res://scripts/systems/inventory.gd")
const Catalog=preload("res://scripts/books/catalog.gd")
const Library=preload("res://scripts/books/library.gd")
var checks:=0
var bad:=0
class Player:
 extends Node
 var max_hp=100
class Owner:
 extends Control
 var money=100.
 var inventory=Inventory.new()
 var player=Player.new()
class City:
 extends RefCounted
 var territories:Dictionary={"zone-3-3":{"stock":19.0,"supplied":true}}
func _initialize():run.call_deferred()
func verify(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL NAVIGATION: ",msg)
func wait(s:float)->void:
 await create_timer(s,false,true).timeout
func button(n:Node,prefix:String)->Button:
 for c in n.get_children():
  if c is Button and c.text.begins_with(prefix):return c
  var b=button(c,prefix)
  if b:return b
 return null
func run()->void:
 var owner=Owner.new();owner.size=Vector2(960,540);root.add_child(owner);owner.add_child(owner.player);owner.inventory.setup(owner)
 var library=Library.new();library.setup(owner.inventory,true);owner.add_child(library);await process_frame
 verify(not library.actions.has(Catalog.NAVIGATION),"paid-only volume cannot be taken from home shelf")
 library.queue_free()
 var hub=Hub.new();owner.add_child(hub);hub.bind_campaign(owner,City.new(),"zone-3-3");hub.begin(owner,owner)
 await wait(.25)
 hub._trade("gear")
 var purchase:=button(hub.pane,"Купить · Основы мореплавания")
 verify(purchase!=null,"book sold by gear UI")
 owner.money=4.;purchase.pressed.emit()
 verify(not owner.inventory.owns_book(Catalog.NAVIGATION) and owner.money==4.,"insufficient funds rejected")
 owner.money=100.;purchase=button(hub.pane,"Купить · Основы мореплавания");purchase.pressed.emit()
 verify(owner.money==76. and owner.inventory.owns_book(Catalog.NAVIGATION),"one wallet debit and real inventory ownership")
 verify(not hub._buy_navigation() and owner.money==76.,"repeat purchase rejected")
 var read:=button(hub.pane,"Читать · Основы мореплавания")
 verify(read!=null,"existing copy read action is exposed")
 read.pressed.emit();await wait(.15)
 verify(is_instance_valid(hub.marine_reader) and hub.marine_reader.pages.size()==12 and hub.paused_nav,"real reader mounted with 12 pages and movement suspended")
 hub.marine_reader.open_book();await wait(1.0);hub.marine_reader.request_turn(1);await wait(1.2)
 verify(hub.marine_reader.page_index>0 and owner.inventory.book_page(Catalog.NAVIGATION)>0,"reader page turn writes inventory bookmark")
 hub.marine_reader.close_reader();await wait(.2)
 verify(not is_instance_valid(hub.marine_reader) and not hub.paused_nav,"close returns to gear and resumes movement")
 var snap=owner.inventory.snapshot();var restored=Inventory.new();restored.setup(owner);restored.restore(snap)
 verify(restored.owns_book(Catalog.NAVIGATION) and restored.book_page(Catalog.NAVIGATION)>0,"real inventory snapshot/restore round-trip")
 owner.inventory=restored
 var bag=Library.new();bag.setup(restored,false,Catalog.NAVIGATION);owner.add_child(bag);await process_frame
 verify(bag.actions.has(Catalog.NAVIGATION),"owned volume appears in normal inventory library")
 bag.queue_free();owner.queue_free();await process_frame
 print("PORT_NAVIGATION_BOOK %d/%d"%[checks-bad,checks]);quit(bad)
