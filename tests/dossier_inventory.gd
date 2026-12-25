extends SceneTree
# Fast focused UI contract. Heavy integration lives in unified_equipment,
# unified_3d and books_home with a real campaign.
const Model=preload("res://scripts/systems/inventory.gd")
const Equipment=preload("res://scripts/equipment/kit.gd")
const Screen=preload("res://scripts/dossier/inventory.gd")

class Actor extends Node:
 var hp:=50
 var max_hp:=100
 var dead:=false
 var position:=Vector2.ZERO
 func _sync_kit():pass
 func queue_redraw():pass

class Sound extends RefCounted:
 var cue:=""
 func play_sfx(key:String):cue=key

class Game extends Node:
 var equipment=Equipment.new()
 var inventory=Model.new()
 var money:=253
 var damage_level:=1
 var rate_level:=0
 var mode:="inventory"
 var player
 var sound=Sound.new()
 var book:=""
 var previous_room:=""
 func _ready():
  player=Actor.new();add_child(player)
  inventory.setup(self)
 func resume():mode="playing"
 func shared_3d_field_room():return null
 func update_hud():pass
 func burst(_p,_c,_n):pass
 func change_kit(_which):pass
 func _open_book(id:String):book=id

class View extends Control:
 var game
 var dossier_state:Dictionary={}
 var body:Control
 func open_dossier(key:String):
  assert(key=="inventory")
  if is_instance_valid(body):remove_child(body);body.queue_free()
  body=Control.new();body.size=Vector2(904,354);add_child(body)
  Screen.build(self,body)

var failures:=0
var checks:=0
func _initialize():run.call_deferred()
func check(ok:bool,what:String):
 checks+=1
 if not ok:failures+=1;printerr("FAIL ",what)
func _find(view:View,n:String):return view.body.find_child(n,true,false)
func run():
 root.size=Vector2i(960,540)
 var g:=Game.new();root.add_child(g)
 var view:=View.new();view.game=g;root.add_child(view)
 var owned:=Screen.owned(g)
 check(owned.weapons.size()==11 and owned.weapons[0].id=="classic_log","owned stock weapons with primary")
 g.inventory.weapons.furnace=0
 check(Screen.owned(g).weapons.size()==10,"unowned weapon removed")
 g.inventory.weapons.furnace=1
 view.open_dossier("inventory");await process_frame
 check(_find(view,"InventorySlot_4")!=null,"all quick slots visible")
 check(_find(view,"InventoryItem_furnace")!=null,"owned relic visible")
 _find(view,"InventoryItem_furnace").pressed.emit()
 _find(view,"InventorySlot_2").pressed.emit()
 check(g.equipment.quick[1]==9 and g.inventory.owns_weapon(9),"assign item without consuming")
 _find(view,"InventoryTab_books").pressed.emit()
 check(_find(view,"InventoryReadBook")==null,"empty library no active read")
 g.inventory.take_book("censer");g.inventory.mark_book("censer",3)
 view.open_dossier("inventory");await process_frame
 check(_find(view,"InventoryItem_censer")!=null and _find(view,"InventoryItem_thimble")==null,"only carried books")
 var read:Button=_find(view,"InventoryReadBook")
 check(read.text=="Продолжить чтение","bookmark action")
 read.pressed.emit();check(g.book=="censer","single canonical reader action")
 g.inventory.counts.speed=2
 _find(view,"InventoryTab_supplies").pressed.emit()
 check(_find(view,"InventoryItem_speed")!=null and _find(view,"InventoryItem_heal")==null,"consumables reflect actual quantities")
 _find(view,"InventoryItem_speed").pressed.emit()
 _find(view,"InventoryUse").pressed.emit()
 check(g.mode=="playing" and g.inventory.counts.speed==1 and g.inventory.boost==20. and g.sound.cue=="use_item","consume via inventory API and resume")
 g.mode="inventory";g.inventory.counts.heal=1;g.player.hp=100
 view.open_dossier("inventory");_find(view,"InventoryItem_heal").pressed.emit()
 check(_find(view,"InventoryUse").disabled,"healthy actor cannot waste a medkit")
 g.player.hp=50;view.open_dossier("inventory")
 _find(view,"InventoryUse").pressed.emit()
 check(g.player.hp==100 and g.inventory.counts.heal==0,"medkit restores actual HP and consumes exactly one")
 # Worst-case text for all entries, with the same rooted canvas scaling
 # as 16:9 desktop and wider Android viewport. No unbounded text rectangles.
 for id:String in preload("res://scripts/books/catalog.gd").ORDER:
  g.inventory.take_book(id)
 for id:String in Model.ITEMS:
  if id in ["armor","damage","rate"]:continue
  g.inventory.counts[id]=1
 g.inventory.armor=4;g.rate_level=4
 g.equipment.quick.assign([2,4,8,9])
 for extent:Vector2i in [Vector2i(960,540),Vector2i(2048,921)]:
  root.size=extent
  for cat:String in ["weapons","supplies","books"]:
   for row:Dictionary in Screen.owned(g)[cat]:
    view.dossier_state["inventory.category"]=cat
    view.dossier_state["inventory.item."+cat]=row.id
    view.open_dossier("inventory");await process_frame
    var title:Label=_find(view,"InventoryDetailTitle")
    var note:Label=_find(view,"InventoryDetailNote")
    check(title.size.x<=363.1 and note.size.x<=368.1,"contained text "+cat+" "+row.id)
    check(title.get_line_count()*title.get_line_height()<=title.size.y and note.get_line_count()*note.get_line_height()<=note.size.y,"all detail lines visible "+cat+" "+row.id)
    if cat=="weapons":
     for slot:int in range(1,5):
      var b:Button=_find(view,"InventorySlot_%d"%slot)
      var label:Label=b.find_child("InventorySlotName",true,false)
      check(label.size.x<=108.1 and label.position.x+label.size.x<=b.size.x and label.get_line_count()<=2 and label.get_line_count()*label.get_line_height()<=label.size.y,"contained complete slot name "+str(slot))
 view.queue_free();g.queue_free();await process_frame
 print("Inventory dossier ",checks-failures,"/",checks)
 quit(1 if failures else 0)
