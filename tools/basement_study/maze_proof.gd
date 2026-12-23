extends SceneTree
const Game=preload("res://scripts/game.gd")
const Tap=preload("res://tests/field_hud_tap.gd")
func _initialize():run.call_deferred()
func snap(s:String):
 if DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_jpg(OS.get_cmdline_user_args()[0]+"/"+s+".jpg",.9)
func run():
 var g=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=false;g.set_immortal(true);g.player.position=g.level.home_site.door;g.level.stream_at(g.player.position,true)
 for i in 7:await physics_frame
 await Tap.tap(g.view.hud.interact);var room=g.home_room
 room.restore_standing(room.cell_center(room.CELLAR_HATCH),Vector2.DOWN)
 for i in 5:await process_frame
 await Tap.tap(g.view.hud.interact);var c=room.cellar
 c.set_physics_process(false);c.paused_input=false
 await snap("01-lift")
 await Tap.tap(c.action)
 for i in 90:c._physics_process(1./60.)
 await snap("01b-descent")
 for i in 91:c._physics_process(1./60.)
 print("generated ",c.maze_generated," cells ",c.CELLS.size()," endpoints ",c.end_at," enemies ",c.bots.size()," windows ",c.lookouts)
 if c.lift_mode or c.bots.is_empty() or c.lookouts.is_empty():quit(1);return
 var seen={c.CELLS[0]:true};var queue=[c.CELLS[0]]
 while not queue.is_empty():
  var q=queue.pop_front()
  for d in c.SIDES:
   if q+d in c.CELLS and not seen.has(q+d):seen[q+d]=true;queue.append(q+d)
 if seen.size()!=c.CELLS.size():quit(2);return
 await snap("02-entrance")
 var cash=g.money
 c._claim()
 if g.money!=cash:quit(3);return
 for i in c.bots.size():
  var b=c.bots[i];c.at=b.p+Vector2(0,1.3);c._camera();var d:Vector3=b.node.to_global(Vector3(0,.35,0))-c.cam.position
  c.yaw=atan2(-d.x,-d.z);c.pitch=asin(d.normalized().y);c._camera()
  for j in 2:
   c.cooldown=0.
   if not c.fire():print("miss ",i);quit(4);return
 c.at=c.end_at;c._camera();c._claim();c._claim();print("reward ",g.money-cash," claimed ",g.home_state.basement_claimed)
 if g.money!=cash+250 or not g.home_state.basement_claimed:quit(5);return
 var saved=g.home_state.snapshot();var other=g.home_state.get_script().new();other.restore(saved)
 if not other.basement_claimed:quit(6);return
 var win:Vector2i=c.lookouts[0];c.at=Vector2(win)*4.;c.yaw=-PI/2.;c.pitch=0.;c._camera()
 for t in c.train_hosts:t.position.z=0.
 await snap("03-train")
 print("MAZE checks passed: all cells reachable, actual home/door, lift, both reward gates, save")
 g.queue_free();await process_frame;await process_frame
 quit()
