extends SceneTree
const Game=preload("res://scripts/game.gd")
var errors=0
func check(ok,message):
 if ok:print("PASS ",message)
 else:errors+=1;push_error("FAIL "+message)
func frames(n):
 for i in range(n):await physics_frame
func _initialize():call_deferred("run")
func run():
 root.size=Vector2i(540,960);root.content_scale_size=root.size
 var game=Game.new();root.add_child(game);game.start_level(42);game.resume()
 game.level.set_process(false)
 for actor in game.combatants:actor.set_physics_process(false)
 game.player.position=Vector2(2800,11600);game.camera.reset_smoothing();await frames(4)
 # Road along the river is free of props and the screen covers the entire shot.
 var enemy=game.create_enemy("lumberjack",game.player.position+Vector2(110,0));enemy.set_physics_process(false);enemy.hp=10000
 var before=enemy.hp
 var motion=InputEventMouseMotion.new();motion.position=game.player.get_global_transform_with_canvas()*Vector2(200,0);root.push_input(motion)
 # Reproduce a transparent GUI surface consuming otherwise valid gameplay input.
 var overlay=Control.new();overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);game.view.add_child(overlay)
 var event=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true;event.position=motion.position
 root.push_input(event);await process_frame
 check(game.controls.firing(),"gameplay mouse press survives a GUI input-consuming surface")
 overlay.queue_free()
 await frames(2)
 check(game.shots.get_child_count()>0,"mouse press creates a live log")
 await frames(30)
 check(enemy.hp<before,"actual input creates moving log that damages physical enemy")
 event.pressed=false;root.push_input(event)
 for action in ["map","journal","dialogue"]:
  if action=="map":game.view.toggle_map()
  elif action=="journal":game.view.journal()
  else:
   game.mode="dialogue"
   var witness=preload("res://scripts/systems/npc.gd").new();witness.case_id="witness-0";game.view.conversation(witness);witness.free()
  game.resume();game.player.cooldown=0
  event.pressed=true;root.push_input(event);await frames(2)
  check(game.controls.firing() and game.shots.get_child_count()>0,"shooting resumes after "+action)
  event.pressed=false;root.push_input(event)
 game.controls.reset()
 var left=InputEventScreenTouch.new();left.index=1;left.position=Vector2(100,800);left.pressed=true;root.push_input(left)
 var right=InputEventScreenTouch.new();right.index=2;right.position=Vector2(420,800);right.pressed=true;root.push_input(right)
 var drag=InputEventScreenDrag.new();drag.index=2;drag.position=Vector2(480,800);root.push_input(drag)
 var move=InputEventScreenDrag.new();move.index=1;move.position=Vector2(160,800);root.push_input(move)
 await frames(3)
 check(game.controls.firing() and game.move_input().x>.9,"viewport Android twin-stick movement and fire work together")
 game.queue_free();await frames(4);quit(errors)
