extends SceneTree
const ActivityAwait=preload("res://tests/activity_await.gd")
const Game=preload("res://scripts/game.gd")
const Rules=preload("res://scripts/twenty_one/rules.gd")
const Layout=preload("res://scripts/home/state.gd")
var checks:=0
var errors:=0
var game

func _initialize()->void:
 call_deferred("_run")

func check(ok:bool,detail:String)->void:
 checks+=1
 if not ok:errors+=1;printerr("FAIL 21: ",detail)

func until(p:Callable,seconds:=6.0)->bool:
 var end:=Time.get_ticks_msec()+int(seconds*1000)
 while Time.get_ticks_msec()<end and not p.call():await create_timer(.02).timeout
 return p.call()

func seed_for(target:String)->int:
 var rng:=RandomNumberGenerator.new()
 for seed_value in range(500):
  rng.seed=seed_value
  var deck:=Rules.shuffled(rng)
  var player:Array[int]=[deck.pop_back()]
  var dealer:Array[int]=[deck.pop_back()]
  player.append(deck.pop_back());dealer.append(deck.pop_back())
  if target=="bust":
   if Rules.total(player)<21:
    player.append(deck.pop_back())
    if Rules.total(player)>21:return seed_value
  else:
   if Rules.total(player)>21:continue
   while Rules.total(dealer)<int(Rules.DEALERS[0].stand):dealer.append(deck.pop_back())
   if Rules.outcome(player,dealer)==target:return seed_value
 return -1

func _run()->void:
 var rng:=RandomNumberGenerator.new();rng.seed=21
 var first:=Rules.shuffled(rng)
 var unique:Dictionary={}
 for card in first:unique[card]=true
 check(unique.size()==36 and first.size()==36,"all 36 cards exactly once")
 rng.seed=21
 check(first==Rules.shuffled(rng),"seeded test fixture can replay honest shuffle")
 check(Rules.total([5,6,7,8])==20 and Rules.total([8,17])==21,"face values and golden 21")
 check(not Rules.valid_wager(4,100,0) and not Rules.valid_wager(20,10,1) and Rules.valid_wager(50,50,2),"minimum and wallet applied per dealer")
 game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,1)
 game.resume()
 game.sound.muted=true
 game.player.position=game.level.home_site.door
 game.level.stream_at(game.player.position,true)
 await physics_frame;await physics_frame
 game.interact()
 var house=game.home_room
 if house==null:check(false,"home entrance");quit(1);return
 check(house.twenty_one_room_title()=="МАСТЕРСКАЯ","21 defaults to workshop")
 var old:=Vector2(house.twenty_one_interaction_point())
 check(old.is_finite() and house._can_step(old),"usable default seat")
 house.enter_editor()
 house._tap(house.twenty_one_item.cell)
 house._rotate_item()
 house._tap(Vector2i(12,6))
 house.leave_editor()
 check(house.twenty_one_room_title()=="ГОСТИНАЯ","editor moves the real 21 table")
 house.avatar=old
 check(not house._twenty_one_near(),"old room no longer opens 21")
 var copy:=Layout.new()
 copy.restore(house.state.snapshot())
 check(copy.snapshot()==house.state.snapshot(),"table position and rotation persist with normal furniture")
 var seat:Vector2=house.twenty_one_interaction_point()
 house.avatar=seat;house.last_clear=seat;house._place_view(0)
 var frozen:float=game.elapsed
 house.interact()
 await ActivityAwait.mounted(game,"twenty_one_room")
 var room=game.twenty_one_room
 if room==null:check(false,"actual house interaction opens 21");quit(1);return
 check(game.mode=="twenty_one" and house.suspended and game.world.process_mode==Node.PROCESS_MODE_DISABLED,"outdoor world remains paused")
 check(await until(func():return room.phase=="lobby"),"first-person transition completes")
 check(room.stage.camera is Camera3D and not house.visible and room.sub.own_world_3d,"true 3D board in a separate viewport")
 check(room.start_button.disabled and game.money==0,"no money blocks dealing")
 room.start()
 check(room.phase=="lobby" and room.deck.is_empty(),"start validates wallet even without button")
 game.money=100
 room._dealer_changed(2)
 check(int(room.stake.value)==50 and room.stage.dealer_art.texture!=null,"selected dealer has own minimum and sprite")
 room._dealer_changed(0)
 for value in ["win","draw","loss","bust"]:
  var seed_value:=seed_for(value)
  check(seed_value>=0,"seed for "+value)
  room.rng.seed=seed_value
  var before:int=game.money
  room.start()
  check(room.held==5 and game.money==before-5,"escrow debited once: "+value)
  check(await until(func():return room.phase=="player"),"two hands dealt: "+value)
  check(room.deck.size()==32 and room.player.size()==2 and room.dealer.size()==2 and not room.dealer_visible,"other hand hidden; same real deck")
  check(room.stage.dealer_cards.size()==2 and room.stage.player_cards.size()==2,"four real 3D card meshes")
  if value=="bust":room.hit()
  else:room.stand()
  check(await until(func():return room.phase=="done"),"round settled: "+value)
  var expected:=before+5 if value=="win" else (before if value=="draw" else before-5)
  check(game.money==expected and room.held==0,"wallet settles "+value)
  room._settle("win")
  check(game.money==expected,"cannot pay twice")
  room._return_to_lobby()
 var bank:int=game.money
 room.start()
 room.cancel()
 check(room.exit_prompt.visible and room.held==5 and game.twenty_one_room==room,"forfeit requires confirmation")
 room.exit_prompt.confirmed.emit()
 check(await until(func():return game.twenty_one_room==null),"exit tears down 3D session")
 check(game.money==bank-5 and house.avatar.is_equal_approx(seat) and house.visible and game.mode=="home","forfeit then reappear at same table")
 check(game.elapsed==frozen,"outdoor simulation did not tick")
 root.remove_child(game);game.queue_free()
 await process_frame
 print("Twenty-one home: %d checks, %d failures"%[checks,errors])
 quit(1 if errors>0 else 0)
