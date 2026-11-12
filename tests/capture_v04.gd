extends SceneTree
var game
var out="res://docs/evidence/v04/scenes/"
func _initialize():call_deferred("run")
func snap(name):
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(out+name+".png")
func run():
 root.size=Vector2i(540,960);root.content_scale_size=root.size;root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 DirAccess.make_dir_recursive_absolute(out)
 game=preload("res://scripts/game.gd").new();root.add_child(game);game.start_level(73421);game.resume();game.sound.muted=true
 game.player.hp=100000;game.player.max_hp=100000 # Staged visual fixture only.
 var origin=Vector2(5200,6040)
 game.player.position=origin;game.level.stream_at(origin,true);game.camera.reset_smoothing()
 for a in game.combatants:
  if is_instance_valid(a):a.queue_free()
 game.combatants.clear();game.level.active_enemies.clear();game.pursuit.groups.clear();game.pursuit.members.clear()
 var squad=[]
 for i in range(3):
  var a=game.create_enemy("engineer" if i==0 else "lumberjack",origin+Vector2(180+i*32,-160+i*45))
  a.home_cell=Vector2i(origin/800);game.level.active_enemies.append(a);game.pursuit.register(a,"visual-patrol");a.aim=Vector2.UP;squad.append(a)
 game.player.set_physics_process(false)
 await create_timer(.6).timeout;await snap("squad-patrol")
 for a in squad:game.pursuit.alert(a,origin)
 game.player.position+=Vector2(-340,70);game.camera.reset_smoothing()
 await create_timer(.3).timeout;await snap("squad-sprint")
 # Actual pickup/road approach, the player stands clear of the lethal lane.
 for a in squad:a.position=origin+Vector2(0,squad.find(a)*20);a.hp=a.max_hp
 game.player.position=origin+Vector2(1600,180);game.level.stream_at(game.player.position,true);game.camera.reset_smoothing()
 for a in squad:
  if is_instance_valid(a):game.pursuit.alert(a,game.player.position)
 await create_timer(3.5).timeout
 if not game.pursuit.vehicles.is_empty():game.camera.position=game.pursuit.vehicles[0].position-game.player.position+Vector2(0,160)
 await create_timer(.25).timeout;await snap("pursuit-cybertruck");game.camera.position=Vector2.ZERO;game.camera.reset_smoothing()
 await create_timer(3.3).timeout;await snap("pursuit-disembark")
 # Show actual populated interiors with distinct civilian routines and artwork.
 var captured=false
 for seed_value in range(10,16):
  game.start_level(seed_value);game.player.set_physics_process(false)
  game.player.position=Vector2(8400,7640);game.level.stream_at(game.player.position,true)
  for chunk in game.level.loaded.values():
   for npc in chunk.npcs:
    if npc.role=="merchant":continue
    game.player.position=npc.position+Vector2(0,60);game.camera.reset_smoothing()
    npc.routine_clock=0;npc.routine(1)
    await create_timer(.7).timeout;await snap("civilian-"+npc.identity)
    if npc.identity=="npc_cook" or npc.identity=="npc_farmer":captured=true
   if captured:break
  if captured:break
 game.queue_free();await process_frame;await create_timer(.6).timeout;quit()
