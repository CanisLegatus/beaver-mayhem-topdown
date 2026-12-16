extends SceneTree

const Game=preload("res://scripts/game.gd")
var game
var checks:=0
var failures:=0

func _initialize()->void:_run.call_deferred()

func check(value:bool,description:String)->void:
 checks+=1
 if not value:
  failures+=1
  printerr("FAIL indoor pursuit: ",description)

func _right_stick(aim:Vector2)->void:
 var center:Vector2=game.view.hud.get_global_transform_with_canvas()*game.view.hud.stick_home(true)
 var press:=InputEventScreenTouch.new()
 press.index=22;press.position=center;press.pressed=true
 root.push_input(press,true)
 var drag:=InputEventScreenDrag.new()
 drag.index=22;drag.position=center+aim*49.;drag.relative=aim*49.
 root.push_input(drag,true)
 await physics_frame;await physics_frame
 press.position=drag.position;press.pressed=false
 root.push_input(press,true)

func _run()->void:
 game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,1);game.resume();game.sound.muted=true;game.set_immortal(true)
 var at:Vector2=game.level.home_site.door
 game.player.position=at
 game.level.stream_at(at,true)
 game.camera.reset_smoothing()
 game.camera.force_update_scroll()
 await physics_frame;await process_frame
 game.camera.force_update_scroll()
 var from:=Vector2.INF
 for angle:float in [.5,.85,1.15,1.57,2.1,2.5,2.8]:
  var trial:=at+Vector2.from_angle(angle)*142.0
  if game._door_pursuit_segment(trial,at,15.0) and game._visible_before_entry(at,trial):
   from=trial;break
 check(from.is_finite(),"build an actual line of approach to the home")
 if not from.is_finite():quit(1);return
 var enemy=game.create_enemy("beaver",from)
 enemy.faction="bandits";enemy.set_physics_process(false)
 var neutral=game.create_enemy("beaver",from+Vector2(0.0,35.0))
 neutral.faction="neutral";neutral.set_physics_process(false)
 game.proximity_frame=-1
 var capture:=DisplayServer.get_name()!="headless" and "--capture" in OS.get_cmdline_user_args()
 if capture:
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("/tmp/beaver-pursuit-before.png")
 game.interact()
 check(game.mode=="home" and game.doorway_pursuit.pending_count()>=1,"actual home action seeds local pursuit")
 if game.mode!="home" or game.indoor_entrance.is_empty():quit(1);return
 check(game.world.process_mode==Node.PROCESS_MODE_DISABLED,"outdoor AI is still paused")
 var hp:int=game.player.hp
 game._advance_doorway_pursuit(.10)
 check(not game.indoor_pursuers_active() and game.player.hp==hp and enemy.position.is_equal_approx(from),"no instant enemy teleport or hit")
 for i in 160:
  game._advance_doorway_pursuit(1.0/60.0)
  if game.indoor_pursuers_active():break
 check(game.indoor_pursuers_active() and enemy.position.distance_to(at)<=12.2,"same visible hostile reaches doorstep, appears inside without cloning world actor")
 check(game.indoor_encounter!=null and game.indoor_encounter.occupants().size()==1 and neutral.position.distance_to(from+Vector2(0.0,35.0))<.01,"neutral does not join")
 check(game.player.hp==hp,"arrival alone causes no damage")
 if capture and game.indoor_pursuers_active():
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("/tmp/beaver-pursuit-inside.png")
 if game.indoor_pursuers_active():
  var target:Vector2=game.indoor_encounter.occupants()[0]
  var room:Control=game.home_room
  var screen:Vector2=room.get_global_transform_with_canvas()*room.room_view*target
  var old_hp:int=enemy.hp
  var click:=InputEventMouseButton.new()
  click.position=screen;click.button_index=MOUSE_BUTTON_LEFT
  click.pressed=true;root.push_input(click,true)
  click.pressed=false;root.push_input(click,true)
  for _i in range(25):
   if enemy.hp<old_hp:break
   await physics_frame
  check(enemy.hp==old_hp-44,"mouse pulse sends a physical log into the same actor")
  # The same actor remains authoritative across physical native misses and
  # hits by the right stick. Zero ammo is not fabricated in the test.
  while game.player.cooldown>0.0:await physics_frame
  old_hp=enemy.hp
  var toward:Vector2=room.avatar.direction_to(game.indoor_encounter.occupants()[0])
  await _right_stick(-toward)
  check(game.player.cooldown>0. and enemy.hp==old_hp,"native touch aimed away spends the same cycle without damaging the actor")
  while game.player.cooldown>0.0:await physics_frame
  if game.indoor_pursuers_active():
   toward=room.avatar.direction_to(game.indoor_encounter.occupants()[0])
   await _right_stick(toward)
   for _i in range(24):
    if enemy.dead:break
    await physics_frame
   check(enemy.hp==0 and enemy.dead,"native touch correct aim launches the same lethal physical log")
   check(game.indoor_encounter.occupants().is_empty(),"only original actor removed on loss")
  else:check(false,"actor must survive the initial touch miss")
 game._close_home()
 check(game.mode=="playing" and not game.indoor_pursuers_active() and game.doorway_pursuit.entrance_id.is_empty(),"exit cleans up indoor presence, exterior resumes")
 check(is_instance_valid(enemy) and enemy.is_inside_tree(),"source actor still exists once, no extra actor on exit")
 game.queue_free();await process_frame
 print("Indoor pursuit playthrough: %d checks, %d failures."%[checks,failures])
 quit(1 if failures else 0)
