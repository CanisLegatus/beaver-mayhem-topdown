extends SceneTree
const Game=preload("res://scripts/game.gd")
const Sign=preload("res://scripts/interiors/storefront_sign.gd")
const City=preload("res://scripts/strategy/civilian_life.gd")
var checks:=0
var failures:=0
var game
func _initialize()->void:_run.call_deferred()
func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL storefront: ",what)
func _capture(name:String)->void:
 if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--capture"):return
 await process_frame;await RenderingServer.frame_post_draw
 var shot:=root.get_texture().get_image()
 if shot!=null and not shot.is_empty():shot.save_png("/tmp/beaver-"+name+".png")
func _run()->void:
 root.size=Vector2i(1050,590)
 game=Game.new();root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume();game.sound.muted=true
 var city=game.level.model.civilians
 var state=game.strategy.state
 var selected:Dictionary={};var staff:Dictionary={}
 for b:Dictionary in city.service_posts.values():
  var p:Dictionary=city.staff_at(b.id)
  if p.is_empty() or p.id==game.keeper.case_id or b.type!="shop":continue
  if not city.usable(p.home_building):continue
  if city.home_point(p).distance_to(city.work_point(p))>750.0:continue
  var explicit:Dictionary=game.building_portals.resolve(game.level,b.id)
  if explicit.is_empty():
   game.level.stream_at(city.door(b),true)
   explicit=game.building_portals.resolve(game.level,b.id)
  if not explicit.is_empty():
   selected=explicit;staff=p;break
 _check(not selected.is_empty(),"real seed has a separately visitable generated shop")
 if selected.is_empty():quit(1);return
 var door:Vector2=city.door(city.buildings[selected.id])
 game.player.position=selected.approach
 game.level.stream_at(game.player.position,true)
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 game.external_action_age=0.0
 state.time=City.CLOSE-City.OPEN-4.0
 staff.position=city.work_point(staff);staff.cell=Vector2i(staff.position/800);staff.fleeing=false
 var actor
 for c in game.level.loaded.values():
  for n in c.npcs:
   if n.case_id==staff.id:actor=n;break
 if not is_instance_valid(actor):
  game.strategy.update_civilians()
  for c in game.level.loaded.values():
   for n in c.npcs:
    if n.case_id==staff.id:actor=n;break
 _check(is_instance_valid(actor),"same persistent merchant materialized at the shop")
 if not is_instance_valid(actor):quit(1);return
 actor.position=staff.position
 var sign_=Sign.new();sign_.setup(game);game.world.add_child(sign_)
 sign_._process(.3)
 _check(city.storefront(selected.id,state).ready and sign_.board.state=="open","visible outdoor sign shows open")
 game.enter_building()
 await process_frame
 _check(game.mode=="building" and game.separated.status.text.contains("Открыто"),"real enter action opens room with live hours")
 _check(game.building_occupants(game.active_portal).any(func(p):return p.id==staff.id),"real vendor is present at the open counter")
 state.time=City.CLOSE-City.OPEN+.01
 game.separated._refresh_people()
 _check(game.separated.status.text.contains("Закрыто") and game.separated.status.text.contains("09:00"),"counter flips to closed while player is still inside")
 _check(not game.building_occupants(game.active_portal).any(func(p):return p.id==staff.id),"closed storefront never presents seller as available")
 game.separated.request_exit()
 await process_frame;await process_frame
 _check(game.mode=="playing","exited onto same real storefront")
 _check(is_instance_valid(actor) and actor.case_id==staff.id,"closing does not despawn a seller the player can see")
 if not is_instance_valid(actor):quit(1);return
 sign_._process(.3)
 var start:Vector2=actor.position
 var nearest:=start.distance_to(door)
 var walked:=0.0;var straight:=start.distance_to(city.home_point(staff))
 var exited:=false
 var start_inside:bool=city.building_at(start).get("id","")==selected.id
 for i in range(350):
  var before:Vector2=actor.position
  actor._civilian_step(.05)
  walked+=before.distance_to(actor.position)
  nearest=minf(nearest,actor.position.distance_to(door))
  exited=exited or city.building_at(actor.position).get("id","")!=selected.id
  if exited and nearest<15.0 and actor.position.distance_to(city.home_point(staff))<straight-60.0:break
 _check(sign_.board.state=="closed" and actor.case_id==staff.id,"closed sign appears while same actor leaves")
 _check(start_inside and exited and walked>55.0 and nearest<45.0 and actor.position.distance_to(city.home_point(staff))<straight-35.0,"observed continuous walk through real doorway toward home")
 print("start inside ",start_inside," exited ",exited," last position ",actor.position," vs door ",door)
 print("Storefront walk %.2f u, door %.2f u, started %.2f u from home; now %.2f u."%[walked,nearest,straight,actor.position.distance_to(city.home_point(staff))])
 if OS.get_cmdline_user_args().has("--capture"):
  var beside:Vector2=door+Vector2(-56,35)
  if not game.level.blocked(beside,19.0):game.player.position=beside
  game.camera.reset_smoothing();game.camera.force_update_scroll()
  for i in range(35):actor._civilian_step(.05)
  sign_._process(.3)
 await _capture("closed-shop-merchant-departs")
 var night=City.DAY-City.OPEN-8.0
 state.time=night
 _check(not city.service_spawn_allowed(staff,state,-INF) and game.strategy.resident_spawn(staff,true,[]).is_equal_approx(Vector2.INF),"offscreen night shop does not invent a returning actor")
 _check(city.counter_open(City.DAY),"next morning hours reopen")
 _check(city.service_spawn_allowed(staff,state,state.time-3.0),"recent pedestrian can keep same identity across loaded chunks")
 game.queue_free();await process_frame
 print("Storefront hours: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
