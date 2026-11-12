extends SceneTree
var game
func _initialize():call_deferred("run")
func snap(name):
 for i in range(3):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://docs/evidence/v05/"+name+".png")
func run():
 root.size=Vector2i(540,960);root.content_scale_size=root.size;root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 game=preload("res://scripts/game.gd").new();root.add_child(game);game.start_level(42);game.resume();game.sound.muted=true
 game.player.hp=100000;game.player.max_hp=100000
 game.view.toggle_map();await snap("atlas");game.resume()
 var c=game.level.model.investigation;var person=c.people["witness-0"]
 game.player.position=person.position+Vector2(0,60);game.level.stream_at(person.position,true);game.camera.reset_smoothing()
 await create_timer(.7).timeout;await snap("witness-home")
 var witness
 for chunk in game.level.loaded.values():
  for npc in chunk.npcs:
   if npc.case_id=="witness-0":witness=npc
 game.interact();await snap("dialogue")
 if witness:game.view.conversation(witness,c.talk("witness-0","What do you know about Trump?"))
 await snap("lead");game.resume()
 game.view.journal();await snap("journal");game.resume()
 game.player.position=c.clues["paper-0"].position;game.camera.reset_smoothing();await create_timer(.3).timeout;await snap("roadside-evidence")
 game.interact();await snap("document");game.resume()
 game.queue_free();await process_frame;await create_timer(.5).timeout;quit()
