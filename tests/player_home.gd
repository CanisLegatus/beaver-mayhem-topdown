extends SceneTree

const Game=preload("res://scripts/game.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const Catalog=preload("res://scripts/home/catalog.gd")
const Layout=preload("res://scripts/home/state.gd")
const Data=preload("res://scripts/world/world_data.gd")
const Exterior=preload("res://scripts/home/exterior.gd")
const FILE:="user://player-home-check.dat"
var tests:=0
var failures:=0
var game

func _initialize()->void:
 call_deferred("_run")

func check(ok:bool, description:String)->void:
 tests+=1
 if not ok:failures+=1;printerr("FAIL home: "+description)

func walk(room, cell:Vector2i)->bool:
 room.walking_to=room.cell_center(cell)
 for step in range(160):room._process(1.0/60)
 return room.avatar.distance_to(room.cell_center(cell))<=6

func _run()->void:
 game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,1)
 game.resume()
 game.sound.muted=true
 var sites:Dictionary={}
 for gen in [1,6,8]:
  for seed_value in [7,11,22,42,45]:
   var model=Data.new()
   model.generate(seed_value,gen)
   var site:=Exterior.find_site(model)
   check(not site.is_empty() and model.owner_at(site.cell)=="beaver" and not model.flooded(site.rect),"safe beaver site %d / %d"%[gen,seed_value])
   check(not site.is_empty() and site==Exterior.find_site(model,site),"plot replay/load stable %d / %d"%[gen,seed_value])
   if not site.is_empty():sites[site.door]=true
 check(sites.size()>=10,"seed variations create different house locations")
 for table in [Catalog.ITEMS,Catalog.FLOORS]:
  for entry in table.values():check(ResourceLoader.exists(entry.art),"catalog art for "+entry.title)
 var migrated=Layout.new()
 migrated.restore({"placed":[
  {"id":"stove","cell":Vector2i(2,2),"rot":0},
  {"id":"bed","cell":Vector2i(2,9),"rot":0},
  {"id":"chair","cell":Vector2i(16,3),"rot":0},
  {"id":"computer","cell":Vector2i(18,2),"rot":0},
  {"id":"table","cell":Vector2i(10,3),"rot":1},
  {"id":"fridge_cream","cell":Vector2i(4,2),"rot":0}
 ],"stock":{"rug_teal":2},"floors":{0:"jade",1:"walnut"}})
 check(migrated.placed.size()==6 and migrated.stock.get("rug_teal")==2,"migration preserves all furniture and spare stock")
 check(migrated.floors=={0:"jade",1:"walnut"} and migrated.snapshot().layout==2,"migration preserves room floor IDs")
 for entry in migrated.placed:
  check(Layout.room_index(entry.cell) in [0,1,2,3],"known former-room furniture migrated to a functional room")
 check(Layout.unobstructed(migrated.placed),"migrated room remains traversable")
 var again=Layout.new()
 again.restore(migrated.snapshot())
 check(again.snapshot()==migrated.snapshot(),"saved new layout remains identical through round trip")
 check(not Layout.connects(Vector2i(13,3),Vector2i(14,3)) and Layout.connects(Vector2i(13,4),Vector2i(14,4)),"in-world office walls and door use same graph")
 check(Layout.ROOMS[1].size()==3 and not Layout.is_walkable(Vector2i(20,10)),"asymmetric footprint has actual cutouts")
 var site:Dictionary=game.level.home_site
 check(not site.is_empty(),"world actually has an exterior")
 game.player.position=site.door
 game.level.stream_at(site.door,true)
 await physics_frame
 await physics_frame
 check(game.can_enter_home(),"front door accessible and interactable")
 var outside:Vector2=game.player.position
 game.interact()
 var room=game.home_room
 if room==null:
  check(false,"actual E route opens house");quit(1);return
 check(game.mode=="home" and not game.simulating() and game.world.process_mode==Node.PROCESS_MODE_DISABLED,"world processing stopped")
 check(game.home_state.placed.size()==4 and game.home_state.stock.is_empty(),"four starter items only")
 var clock0:float=game.strategy.state.time
 var frame_time0:float=game.elapsed
 await create_timer(.48).timeout
 check(game.strategy.state.time==clock0 and game.elapsed==frame_time0 and game.player.position==outside,"strategic and local clocks and outside avatar frozen")
 room.set_process(false)
 check(walk(room,Vector2i(10,7)),"walk from porch through hall into living room")
 check(walk(room,Vector2i(5,7)) and walk(room,Vector2i(10,7)),"walk across the open kitchen threshold")
 check(walk(room,Vector2i(10,4)),"walk north through living room")
 check(walk(room,Vector2i(16,4)),"walk into office through side door")
 room.interact()
 var shop=game.home_shop
 if shop==null:
  check(false,"physical computer opens shop");quit(1);return
 check(room.suspended and not room.visible,"monitor consumes home input")
 game.money=250
 shop.select_product("fridge_cream")
 check(shop.purchase("fridge_cream") and game.money==110 and game.home_state.stock.get("fridge_cream")==1,"actual transaction charges and gives a fridge")
 check(not shop.purchase("fridge_red") and game.money==110,"no purchase without enough cash")
 shop.show_floors(true)
 check(shop.purchase("jade") and game.home_state.stock.get("jade")==1 and game.money==72,"floor purchase uses same real balance")
 shop.edit_requested.emit()
 check(game.home_shop==null and room.editing and room.visible and not room.suspended,"editor opened from computer")
 room.select_item("fridge_cream")
 room._tap(Vector2i(7,6))
 check(game.home_state.stock.get("fridge_cream")==1,"door obstruction rejected without stock loss")
 var phantom:=InputEventMouseButton.new()
 phantom.device=InputEvent.DEVICE_ID_EMULATION;phantom.pressed=true;phantom.button_index=MOUSE_BUTTON_LEFT
 phantom.position=room.cell_center(Vector2i(3,7))
 room._gui_input(phantom)
 check(game.home_state.stock.get("fridge_cream")==1,"emulated mouse cannot double-trigger a native touch placement")
 var touch:=InputEventScreenTouch.new()
 touch.index=3;touch.pressed=true;touch.position=phantom.position;room._gui_input(touch)
 var release:=InputEventScreenTouch.new()
 release.index=3;release.pressed=false;release.position=touch.position;room._gui_input(release)
 check(not game.home_state.stock.has("fridge_cream") and room._occupied(Vector2i(3,7))>=0,"fridge placed from bought stock")
 room._tap(Vector2i(3,7))
 room._tap(Vector2i(3,6))
 check(room._occupied(Vector2i(3,6))>=0 and room._occupied(Vector2i(3,7))<0,"move already placed furniture")
 room.select_floor("jade")
 room._tap(Vector2i(3,8))
 check(game.home_state.floors.get(0)=="jade","replace flooring only in chosen room")
 var expected:Dictionary=game.home_state.snapshot()
 check(Save.new().save_game(game,FILE)==OK,"saving inside succeeds")
 game.home_back()
 check(not room.editing and game.mode=="home","Back closes editor without resuming outside")
 check(walk(room,Vector2i(10,4)) and walk(room,Vector2i(10,8)) and walk(room,Layout.ENTRY),"walk back to porch")
 room.interact()
 check(game.mode=="playing" and game.player.position==outside and game.simulating(),"return through same door and resume simulation")
 await create_timer(.12).timeout
 check(game.elapsed>frame_time0,"local clock resumes after exit")
 check(Save.new().load_game(game,FILE)==OK,"reload house save")
 check(game.home_state.snapshot()==expected and game.level.home_site==site and game.money==72,"plot, items, floor, wallet persist")
 var f=FileAccess.open(FILE,FileAccess.READ)
 var old:Dictionary=f.get_var(false);f.close()
 old.erase("home")
 f=FileAccess.open(FILE,FileAccess.WRITE);f.store_var(old);f.close()
 check(Save.new().load_game(game,FILE)==OK and game.home_state.placed.size()==4,"existing saves without home data get starter home")
 DirAccess.remove_absolute(FILE)
 root.remove_child(game);game.queue_free()
 await process_frame
 print("Player home: %d checks, %d failures"%[tests,failures])
 quit(1 if failures>0 else 0)
