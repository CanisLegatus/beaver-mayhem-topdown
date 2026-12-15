extends SceneTree
const ActivityAwait=preload("res://tests/activity_await.gd")
const Game=preload("res://scripts/game.gd")
const Charge=preload("res://scripts/jigota/charge.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const Layout=preload("res://scripts/home/state.gd")
const MazeLayout=preload("res://scripts/jigota/layout.gd")
const Trial=preload("res://scripts/jigota/trial.gd")
const FILE:="user://jigota-check.dat"
var game
var failures:=0
var checks:=0

func _initialize()->void:
 call_deferred("_run")

func check(ok:bool, which:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL jigota: "+which)

func until(test:Callable,lim:=1800)->bool:
 for i in range(lim):
  if test.call():return true
  await physics_frame
 return false

func visit()->Node:
 game.home_room.avatar=game.home_room.cell_center(Layout.JIGOTA_GATE)-Vector2(12,0)
 game.home_room.interact()
 await ActivityAwait.mounted(game,"jigota_trial")
 var trial=game.jigota_trial
 if not is_instance_valid(trial):return null
 await until(func():return trial.phase==Trial.CORRIDORS,110)
 var maze=trial.maze
 var origin:Vector3=maze.avatar.position
 for i in range(10):await physics_frame
 check(maze.avatar.position.distance_to(origin)<0.1,"no movement before player input")
 var tap:=InputEventScreenTouch.new()
 tap.index=0;tap.pressed=true;tap.position=Vector2(70,170)
 maze._gui_input(tap)
 var drag:=InputEventScreenDrag.new()
 drag.index=0;drag.position=Vector2(70,120)
 maze._gui_input(drag)
 for i in range(12):await physics_frame
 check(maze.avatar.position.distance_to(origin)>0.3,"manual movement from the left touch control")
 tap.pressed=false
 maze._gui_input(tap)
 check(is_equal_approx(maze._wall_material.get_shader_parameter("sight"),7.125)
  and is_equal_approx(maze._slab_material.get_shader_parameter("sight"),7.125),"all maze surfaces use 2.5x sight")
 maze.start_autowalk(13.0)
 if not await until(func():return trial.phase==Trial.LAKE,1600):return null
 return trial

func _run()->void:
 var unique:={}
 var worst:=1000
 for seed in range(512):
  var map:=MazeLayout.build(seed)
  var sig:=MazeLayout.signature(map)
  unique[sig]=true
  worst=mini(worst,map.steps)
  check(MazeLayout.qualifies(map) and map.openings.size()==83,"difficulty and three loops on seed %d"%seed)
  if seed%64==0:
   check(MazeLayout.signature(MazeLayout.build(seed,sig))!=sig,"never silently repeats the previous layout")
 for i in range(MazeLayout.RESERVE.size()):
  for mirror:bool in [false,true]:
   var reserve_map:=MazeLayout.reserve(i,mirror)
   check(MazeLayout.qualifies(reserve_map) and reserve_map.openings.size()==83,"reserve obeys identical difficulty floor")
 check(unique.size()>=500,"seed variations avoid cloned floor plans")
 print("Jigota layouts: %d unique / 512; shortest observed route %d cells"%[unique.size(),worst])
 var reserve:=Charge.new()
 reserve.expires_at=10000.0
 check(reserve.remaining(8200)==1800 and reserve.remaining(9100)==900 and reserve.remaining(10000)==0,"exactly thirty elapsed minutes")
 check(reserve.remaining(6500)==1800 and reserve.remaining(10100)==0,"reserve clamps at both bounds")
 root.add_child(_new_game())
 await process_frame
 game.start_level(42,1)
 game.resume()
 game.sound.muted=true
 game.jigota_charge.expires_at=game.jigota_charge.now()-5.0
 var motion=game.player.locomotion
 game.request_dodge()
 check(motion.dodge_left==0 and game.jigota_charge.exhausted(),"zero charge forbids real dodge entry")
 game.controls.left_id=11
 game.controls.movement=Vector2.RIGHT
 var at:Vector2=game.player.position
 game.player._actor_step(.10)
 var slow:float=motion.velocity.length()
 game.player.position=at
 motion.velocity=Vector2.ZERO
 game.jigota_charge.refill()
 game.player._actor_step(.10)
 check(slow>0.0 and slow<motion.velocity.length(),"expired charge actually reduces player movement")
 game.controls.reset()
 game.controls.mouse_down=true
 game.player.cooldown=0.0
 game.player._actor_step(1.0/60)
 var fast_cycle:float=game.player.cooldown
 game.jigota_charge.expires_at=game.jigota_charge.now()-5.0
 game.player.cooldown=0.0
 game.player._actor_step(1.0/60)
 check(fast_cycle>0 and game.player.cooldown>fast_cycle,"expired charge actually increases primary shot cycle")
 game.controls.reset()
 game.player.position=game.level.home_site.door
 game.level.stream_at(game.player.position,true)
 await physics_frame
 await physics_frame
 game.interact()
 if game.home_room==null:
  check(false,"actual house entry");quit(1);return
 var frozen:float=game.elapsed
 var failed=await visit()
 if failed==null:
  check(false,"seeded labyrinth reaches lake from the house");quit(1);return
 check(failed.maze.camera is Camera3D and failed.maze.viewport_3d.own_world_3d and failed.maze.entry_path.size()>6,"separate real 3D viewport with a walkable maze")
 check(game.elapsed==frozen and game.mode=="jigota","outdoor time stays frozen in 3D")
 for id in ["entry","step","throw","miss","rewind","success"]:
  check(failed.sound.has(id) and failed.sound[id].stream!=null,"sound asset loaded: "+id)
 var generated_seed:int=failed.seed_value
 var previous_map:String=failed.maze.map_signature
 for i in range(3):
  var camera:Camera3D=failed.maze.camera
  camera.look_at(camera.global_position+Vector3(0,-0.75,-1.0))
  failed.maze.request_throw()
  check(failed.in_flight and failed.remaining==2-i,"throw costs exactly one of three attempts")
  failed.maze.request_throw()
  check(failed.remaining==2-i,"ignored repeated input in flight")
  check(await until(func():return not failed.in_flight,200),"real projectile resolves")
 check(failed.phase==Trial.REWIND and failed.maze.reversing,"third miss initiates path playback")
 check(await until(func():return game.mode=="home",1000),"reverse returns to 2D house")
 check(game.jigota_charge.exhausted() and not game.home_room.return_won,"failure does not replenish charge")
 var win=await visit()
 if win==null:
  check(false,"second visit walked through regenerated layout");quit(1);return
 check(win.seed_value!=generated_seed and win.maze.map_signature!=previous_map,"an entered maze gets a fresh seed")
 var camera:Camera3D=win.maze.camera
 camera.look_at(camera.global_position+win.lake.ideal_test_direction(camera.global_position))
 win.maze.request_throw()
 check(await until(func():return win.phase==Trial.WON,230),"physically intersects the bell")
 check(game.jigota_charge.exhausted(),"no refill before successful aura return")
 check(await until(func():return game.mode=="home",300),"impact fades back to 2D house")
 check(game.home_room.return_won and game.jigota_charge.remaining()>1795.0,"hit restores 30 minutes at return")
 var exp:float=game.jigota_charge.expires_at
 var store:=Save.new()
 check(store.save_game(game,FILE)==OK,"save contains reserve deadline")
 game.jigota_charge.expires_at=0.0
 check(store.load_game(game,FILE)==OK and is_equal_approx(game.jigota_charge.expires_at,exp),"loaded expiry is exact and not reset")
 DirAccess.remove_absolute(FILE)
 root.remove_child(game);game.queue_free()
 await process_frame
 print("Jigota: %d checks, %d failures"%[checks,failures])
 quit(1 if failures>0 else 0)

func _new_game()->Node:
 game=Game.new()
 return game
