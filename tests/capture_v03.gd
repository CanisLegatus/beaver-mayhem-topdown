extends SceneTree
const Game=preload("res://scripts/game.gd")
var game
var capture_dir="res://docs/evidence/v03"
func _initialize():call_deferred("run")
func snap(name):
 if name in ["reinforcements","roadster","comic"]:
  var expected="playing" if name=="reinforcements" else "cutscene" if name=="roadster" else "comic"
  assert(game.mode==expected,"Capture state mismatch: "+name+" "+game.mode)
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(capture_dir+"/"+name+".png")
func clean():
 for a in game.combatants:
  if is_instance_valid(a):a.queue_free()
 game.combatants.clear();game.level.active_enemies.clear()
 for f in game.fields.get_children():f.queue_free()
 for s in game.shots.get_children():s.queue_free()
func move_to(pos):
 game.player.position=pos;game.level.stream_at(pos,true);clean();game.camera.reset_smoothing()
 await create_timer(.2).timeout
func biome(type):
 for cell in game.level.model.chunks:
  if game.level.model.chunks[cell].biome==type and cell.x>2 and cell.y>2:
   await move_to(Vector2(cell)*800+Vector2(400,400));return
func run():
 root.content_scale_size=Vector2i(540,960);root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS;root.size=Vector2i(540,960)
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):capture_dir=arg.trim_prefix("--capture-dir=")
 DirAccess.make_dir_recursive_absolute(capture_dir)
 game=Game.new();root.add_child(game);game.start_level(73421);game.sound.muted=true
 game.show_screen("menu");await create_timer(.3).timeout;await snap("menu")
 game.resume();game.player.set_physics_process(false);clean();await create_timer(.3).timeout;await snap("forest")
 # Inspect the same actual chunk boundary at three camera scales.
 for zoom in [.78,.82,.9]:
  await move_to(Vector2(4800,11200))
  game.camera.zoom=Vector2.ONE*zoom;await create_timer(.1).timeout;await snap("seam-"+str(zoom))
 game.camera.zoom=Vector2.ONE*.82
 await biome("field");await snap("field")
 await biome("town");await snap("town")
 for cell in game.level.model.chunks:
  var found=false
  for b in game.level.model.chunks[cell].buildings:
   if b.type=="mansion":
    await move_to(b.rect.get_center()+Vector2(0,380));await snap("mansion-exterior")
    await move_to(b.rect.position+Vector2(70,100));await create_timer(.6).timeout;await snap("mansion-interior");found=true;break
  if found:break
 await move_to(game.level.model.tavern.position+Vector2(0,55));await create_timer(.6).timeout;await snap("tavern")
 game.interact();await snap("trade");game.resume()
 var origin=game.level.model.spawn
 await move_to(origin)
 for i in range(7):
  var pos=origin+Vector2.from_angle(i*TAU/7)*195
  if game.level.blocked(pos,20):continue
  var a=game.create_enemy("lumberjack",pos);a.alerted=true;a.last_seen=origin;a.charge_clock=.1 if i==1 else 7
 game.player.hp=100000;game.view.hp.hide() # Visual fixture only; no survival claim.
 await create_timer(.8).timeout;await snap("lumberjack-flanks")
 clean()
 var engineer=game.create_enemy("engineer",origin+Vector2(-130,-70));engineer.set_physics_process(false)
 var ally=game.create_enemy("lumberjack",origin+Vector2(145,-90));ally.set_physics_process(false);ally.shield_time=6
 game.fields.spawn("turret",origin+Vector2(-140,120),engineer)
 game.fields.spawn("turret",origin+Vector2(120,130),engineer)
 game.fields.spawn("guard",origin+Vector2(-40,-50),engineer)
 game.fields.spawn("electric",origin+Vector2(55,-50),engineer)
 await create_timer(.25).timeout;await snap("engineer-drones")
 clean()
 var musk=game.create_enemy("musk",origin+Vector2(-140,-160));musk.set_physics_process(false);musk.last_seen=origin
 game.fields.orbital(musk,1);game.fields.spawn("shield",musk.position,musk)
 await create_timer(.8).timeout;await snap("orbital-warning-shield")
 await create_timer(.8).timeout;await snap("orbital-impact")
 await create_timer(.4).timeout;await snap("orbital-fire")
 clean()
 # Actual route through a validated road; camera placed beside arrival lane.
 game.player.position=Vector2(5200,6040);game.level.stream_at(game.player.position,true);clean();game.camera.reset_smoothing()
 musk=game.create_enemy("musk",game.player.position+Vector2(100,-170));musk.set_physics_process(false);musk.last_seen=game.player.position
 var amount=game.fields.convoy(musk)
 print("VISUAL convoy cars=",amount)
 game.player.position+=Vector2(130,150);game.camera.reset_smoothing()
 await create_timer(4.3).timeout;await snap("cybertruck-arrival")
 await create_timer(1.8).timeout;await snap("reinforcements")
 clean()
 game.player.set_physics_process(true);game.controls.right_id=1;game.controls.aiming=Vector2.RIGHT
 var victim=game.create_enemy("engineer",game.player.position+Vector2(95,0));victim.hp=300;victim.set_physics_process(false)
 await create_timer(.2).timeout;await snap("log-impact");game.controls.reset();game.player.set_physics_process(false)
 game.player.hp=75;game.view.hp.show()
 await move_to(game.trump.position+Vector2(0,55));game.interact();await snap("comic")
 while game.mode=="comic":game.finale.advance()
 await create_timer(4.4).timeout;await snap("roadster")
 await create_timer(2.7).timeout;await snap("victory")
 game.queue_free();await process_frame;await create_timer(.6).timeout;quit()
