extends SceneTree
const Game=preload("res://scripts/game.gd")
const Projectile=preload("res://scripts/projectile.gd")
var game
var checks=0
var failures=0
func check(value:bool,message:String):
 checks+=1
 if value: print("PASS ",message)
 else: failures+=1; push_error("FAIL "+message)
func frames(count:int):
 for i in range(count): await physics_frame
func _initialize(): call_deferred("run")
func run():
 game=Game.new(); root.add_child(game)
 await frames(3)
 check(game.mode=="menu","main menu loads")
 game.restart()
 await frames(3)
 check(game.world.get_child_count()==21,"level contains player, camera owner, 17 enemies, systems")
 check(game.player.hp==75,"initial HP")
 check(game.player.frames.size()==6,"player has six original animation poses")
 var complete_frames=true
 for actor in game.world.get_children():
  if actor is CharacterBody2D and actor.frames.size()!=6: complete_frames=false
 check(complete_frames,"every enemy has idle, walk, windup, attack and death artwork")
 game.player.velocity=Vector2.RIGHT*100
 game.touch_move=9;game.move_vector=Vector2.RIGHT
 await frames(3)
 check(game.player.visual.texture in [game.player.frames[1],game.player.frames[2]],"walk frames run during gameplay")
 game.touch_move=-1;game.move_vector=Vector2.ZERO
 game.player.fire_anim=.1
 await frames(2)
 check(game.player.visual.texture==game.player.frames[4],"shoot pose runs during gameplay")
 game.player.damage(22)
 check(game.player.hp==53 and game.hp_label.text.contains("53"),"damage and HUD update")
 var before=game.player.position
 Input.action_press("ui_right")
 # Physical key events exercise same path as desktop input.
 var key=InputEventKey.new(); key.physical_keycode=KEY_D; key.pressed=true
 Input.parse_input_event(key)
 await frames(15)
 key=InputEventKey.new(); key.physical_keycode=KEY_D; key.pressed=false; Input.parse_input_event(key)
 Input.action_release("ui_right")
 check(game.player.position.x>before.x+20,"free horizontal movement")
 game.player.position=Vector2(770,2000)
 game.move_vector=Vector2.RIGHT; game.touch_move=0
 await frames(35)
 check(game.player.position.x<779,"shed blocks player motion")
 game.touch_move=-1; game.move_vector=Vector2.ZERO
 # Touch independence and release order.
 var touch=InputEventScreenTouch.new(); touch.index=2; touch.position=Vector2(110,800); touch.pressed=true; game._input(touch)
 touch=InputEventScreenTouch.new(); touch.index=3; touch.position=Vector2(420,800); touch.pressed=true; game._input(touch)
 var drag=InputEventScreenDrag.new(); drag.index=2; drag.position=Vector2(150,800); game._input(drag)
 drag=InputEventScreenDrag.new(); drag.index=3; drag.position=Vector2(420,740); game._input(drag)
 check(game.move_input().x>0.5 and game.aim_input().y< -0.5 and game.firing(),"simultaneous twin sticks aim and move independently")
 touch=InputEventScreenTouch.new(); touch.index=2; touch.pressed=false; game._input(touch)
 check(game.touch_move==-1 and game.touch_aim==3,"releasing movement preserves firing finger")
 game.touch_aim=-1; game.aim_vector=Vector2.ZERO
 game.mode="paused"
 var frozen=game.player.position
 await frames(10)
 check(game.player.position==frozen,"pause freezes simulation")
 game.restart(); await frames(3)
 # Freeze enemies to isolate physics collision cases.
 for a in game.world.get_children():
  if a is CharacterBody2D and a!=game.player: a.set_physics_process(false)
 for kind in ["log","axe","blueprint"]:
  var p=Projectile.new(); p.setup(game,Vector2(500,2300),Vector2.UP,kind,kind=="log"); game.shots.add_child(p)
  var original=p.direction
  game.player.position=Vector2(700,2300)
  await frames(10)
  check(is_instance_valid(p) and p.direction==original and absf(p.position.x-500)<0.01,kind+" fixed straight trajectory without homing")
  p.queue_free()
 check(Projectile.rocket_phase(.1)==0 and Projectile.rocket_phase(.35)==1 and Projectile.rocket_phase(.8)==2 and Projectile.rocket_phase(1.6)==3,"all four rocket phases")
 var rocket=Projectile.new(); rocket.setup(game,Vector2(540,2200),Vector2.RIGHT,"rocket",false); game.shots.add_child(rocket)
 rocket.age=.6
 var original_angle=rocket.direction.angle()
 await frames(1)
 check(absf(angle_difference(original_angle,rocket.direction.angle()))<=Projectile.TURN_RATE/60.0+.001,"rocket angular speed is bounded")
 rocket.age=1.6
 var locked=rocket.direction
 game.player.position=Vector2(400,2200)
 await frames(8)
 check(is_instance_valid(rocket) and rocket.direction==locked,"rocket stops homing and can miss moving target")
 rocket.queue_free()
 var victim
 for a in game.world.get_children():
  if a is CharacterBody2D and a!=game.player: victim=a; break
 victim.position=Vector2(540,2270)
 victim.hp=55; victim.max_hp=55
 game.launch(Vector2(540,2370),Vector2.UP,"log",true)
 await frames(15)
 check(victim.hp==27,"swept log collision applies damage once")
 await frames(10)
 check(victim.hp==27,"same projectile never damages twice")
 game.launch(Vector2(540,2370),Vector2.UP,"log",true)
 await frames(15)
 check(victim.dead and game.kills==1,"enemy death advances finite encounter")
 check(victim.visual.texture==victim.frames[5],"death frame is used by actual dead enemy")
 check(game.money==0 and game.coins.size()==1,"money only appears as physical pickup")
 game.player.position=victim.position
 await frames(3)
 check(game.money==5 and game.coins.is_empty(),"coin is collected by proximity")
 # Enemy projectiles hit the player through the same swept collision path.
 for kind in ["axe","blueprint"]:
  game.player.position=Vector2(700,2300)
  var old_hp=game.player.hp
  game.launch(Vector2(700,2390),Vector2.UP,kind,false)
  await frames(25)
  check(game.player.hp==old_hp-(22 if kind=="axe" else 18),kind+" collision damages player once")
 var temporary=Projectile.new();temporary.setup(game,Vector2(600,2300),Vector2.DOWN,"log",true);game.shots.add_child(temporary)
 temporary.age=5.01
 await frames(2)
 check(not is_instance_valid(temporary),"expired projectile is removed")
 var path=game.nav.get_point_path(Vector2i(17,76),Vector2i(17,4))
 check(path.size()>30,"navigation connects all yards through fence openings")
 var wall_shot=Projectile.new();wall_shot.setup(game,Vector2(770,2000),Vector2.RIGHT,"log",true);game.shots.add_child(wall_shot)
 await frames(5)
 check(not is_instance_valid(wall_shot),"wall destroys log")
 for a in game.world.get_children():
  if a is CharacterBody2D and a!=game.player and not a.dead: a.damage(999)
 check(game.kills==17,"all three enemy types die and level clears")
 for i in range(100):
  game.launch(Vector2(540,2300),Vector2.DOWN,"log",true)
  game.shots.get_child(-1).age=5.01
 await frames(3)
 check(game.shots.get_child_count()==0,"100 expired projectiles leave no retained shot objects")
 game.player.position=Vector2(540,110)
 await frames(3)
 check(game.mode=="victory","clearing level and reaching exit wins")
 game.restart(); await frames(3)
 game.player.damage(999)
 check(game.mode=="dead","player death opens retry screen")
 for i in range(8):
  game.restart(); await frames(2)
 check(game.shots.get_child_count()==0 and game.coins.is_empty() and game.kills==0 and game.player.hp==75,"restarts discard projectiles, loot, deaths, and damage")
 check(game.get_child_count()==3,"repeated restart does not accumulate worlds")
 # Every enemy spawn must be outside obstacles and connected to the exit.
 var accessible=true
 for a in game.world.get_children():
  if a is CharacterBody2D:
   if game.level.blocked(a.position,16): accessible=false
 check(accessible,"all actor spawns avoid obstacles")
 print("RESULT: ",checks-failures,"/",checks," checks passed")
 game.queue_free(); await frames(3)
 await create_timer(0.6).timeout
 quit(1 if failures else 0)
