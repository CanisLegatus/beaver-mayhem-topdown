extends RefCounted
const Books=preload("res://scripts/books/catalog.gd")
const ITEMS={
 "heal":{"name":"Full healing","description":"Restore all HP. Use when injured.","price":24,"limit":5,"shop":"tavern"},
 "speed":{"name":"Running tonic","description":"Run 45% faster for 20 seconds.","price":35,"limit":3,"shop":"tavern"},
 "resurrection":{"name":"Resurrection","description":"Rise after 5 seconds with 50% HP.","price":110,"limit":2,"shop":"workshop"},
 "armor":{"name":"Armor / +25 maximum HP","description":"Permanent +25 HP, up to four upgrades.","price":75,"limit":4,"shop":"workshop"},
 "damage":{"name":"Log damage +25%","description":"Upgrade the existing log weapon.","price":25,"limit":4,"shop":"armory"},
 "rate":{"name":"Fire rate +10%","description":"Upgrade the existing trigger.","price":30,"limit":4,"shop":"armory"}}
const BOOST_DURATION=20.0
const BOOST_MULTIPLIER=1.45
const ARMOR_HP=25
const REVIVE_TIME=5.0
const Kit=preload("res://scripts/equipment/kit.gd")
# Preserve availability of previously unlocked sandbox arsenal as ordinary inventory entries.
var weapons:Dictionary={}
func weapon_id(index:int)->String:return Kit.CLASSIC_ID if index==-1 else Kit.HELD[index]
func owns_weapon(index:int)->bool:return index>=-1 and index<Kit.ITEMS.size() and int(weapons.get(weapon_id(index),0))>0
func equip_weapon(index:int,slot:int)->bool:
 if not owns_weapon(index):return false
 var g=game.get_ref();g.change_kit("select")
 var ok:bool=g.equipment.assign_quick(slot,index)
 if ok and is_instance_valid(g.player):g.player._sync_kit();g.player.queue_redraw()
 return ok
var counts={"heal":0,"speed":0,"resurrection":0}
var book_marks:Dictionary={}
var armor=0
var boost=0.0
var reviving=0.0
var game
func setup(g):
 game=weakref(g);weapons.clear()
 for i in range(-1,Kit.ITEMS.size()):weapons[weapon_id(i)]=1
func quantity(item)->int:
 var g=game.get_ref()
 return armor if item=="armor" else g.damage_level if item=="damage" else g.rate_level if item=="rate" else counts.get(item,weapons.get(item,0))
func use(item)->bool:
 var g=game.get_ref()
 if (g.mode!="playing" and not (g.has_method("uses_shared_hud") and g.uses_shared_hud())) or g.player.dead or reviving>0 or counts.get(item,0)<=0:return false
 var field=g.shared_3d_field_room()
 if item=="heal":
  if is_instance_valid(field) and field.has_method("field_health"):
   if not field.has_method("field_heal") or not field.field_heal():return false
   counts[item]-=1;g.sound.play_sfx("use_item");g.update_hud();return true
  if g.player.hp>=g.player.max_hp:return false
  counts[item]-=1;g.player.hp=g.player.max_hp;g.burst(g.player.position,Color("93edb5"),20)
 elif item=="speed":
  if is_instance_valid(field):return false
  counts[item]-=1;boost=BOOST_DURATION
 else:return false
 g.sound.play_sfx("use_item")
 g.update_hud();return true
func lethal()->bool:
 var g=game.get_ref()
 if reviving>0:return true
 if counts.resurrection<=0:return false
 counts.resurrection-=1;reviving=REVIVE_TIME;g.controls.reset();g.player.velocity=Vector2.ZERO;g.player.state="Resurrecting";g.player.collision_layer=0;g.player.collision_mask=0
 return true
func advance(dt):
 var g=game.get_ref()
 boost=maxf(0,boost-dt)
 if reviving<=0:return
 reviving=maxf(0,reviving-dt);g.player.visual.rotation=PI/2;g.player._sync_kit()
 if reviving<=0:
  g.player.dead=false;g.player.hp=maxi(1,ceili(g.player.max_hp*.5));g.player.hit_grace=2;g.player.collision_layer=2;g.player.collision_mask=7;g.player.state="Idle";g.player.impacts.velocity=Vector2.ZERO;g.burst(g.player.position,Color("ffe6a1"),30);g.controls.reset()
func take_book(id:String)->bool:
 if not Books.ITEMS.has(id) or book_marks.has(id):return false
 book_marks[id]=0
 return true
func owns_book(id:String)->bool:return book_marks.has(id)
func book_page(id:String)->int:return int(book_marks.get(id,0))
func mark_book(id:String,page:int)->void:
 if owns_book(id):book_marks[id]=maxi(0,page)
func snapshot():return {"counts":counts.duplicate(),"weapons":weapons.duplicate(),"books":book_marks.duplicate(),"armor":armor,"boost":boost,"reviving":reviving}
func restore(data):
 var owned:Variant=data.get("weapons",null)
 if owned is Dictionary:
  for key in weapons:weapons[key]=clampi(int(owned.get(key,0)),0,1)
 book_marks.clear()
 var saved_books:Variant=data.get("books",{})
 if saved_books is Dictionary:
  for id:String in Books.ITEMS:
   if saved_books.get(id) is int:book_marks[id]=clampi(int(saved_books[id]),0,10000)
 for item in counts:counts[item]=clampi(int(data.get("counts",{}).get(item,0)),0,ITEMS[item].limit)
 armor=clampi(data.get("armor",0),0,ITEMS.armor.limit);boost=clampf(data.get("boost",0),0,BOOST_DURATION);reviving=clampf(data.get("reviving",0),0,REVIVE_TIME)
 var g=game.get_ref();g.player.max_hp=preload("res://scripts/balance.gd").PLAYER_HP+armor*ARMOR_HP
 if reviving>0:g.player.collision_layer=0;g.player.collision_mask=0
