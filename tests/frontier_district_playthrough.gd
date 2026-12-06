extends SceneTree
const Game=preload("res://scripts/game.gd")
const District=preload("res://scripts/world/district_frontier_preview.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
var failures=0
var checks=0
var game
var target=""
func _initialize():run.call_deferred()
func frames(n:int):
 for i in n:await process_frame
func check(result:bool,message:String):
 checks+=1
 if result:print("PASS ",message)
 else:failures+=1;push_error("FAIL "+message)
func capture(theme:String,center:Vector2):
 game.camera.zoom=Vector2.ONE*1.40
 game.camera.offset=center-game.player.position
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 await frames(24)
 await RenderingServer.frame_post_draw
 var image=game.display.viewport.get_texture().get_image()
 check(image!=null and not image.is_empty() and image.save_png(target+"/"+theme+".png")==OK,"real Godot frame: "+theme)
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):target=arg.trim_prefix("--capture-dir=")
 root.size=Vector2i(1540,900);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.sound.muted=true
 check(game.level.model.district_preview.is_empty(),"ordinary campaign does not open a pilot")
 for theme in District.THEMES:
  game.open_frontier_preview(theme);game.sound.muted=true
  var model=game.level.model
  var preview=model.district_preview
  if game.strategy==null:print(model.investigation.validate());quit(2);return
  check(game.mode=="playing" and preview.get("theme","")==theme,"starts real pilot: "+theme)
  if preview.is_empty():continue
  var state=game.strategy.state
  check(District.active_theme(game,model.chunks[preview.cell])==theme,"correct district theme: "+theme)
  if theme=="outcast":check(state.has_outcast_occupation(preview.zone),"captured frontier province unlocks the theme")
  elif theme=="neutral":check(preview.zone=="frontier" and model.owner_at(preview.cell)=="neutral","hamlet is outside faction land")
  else:check(model.owner_at(preview.cell)=="beaver","beaver village lies inside beaver territory")
  if theme=="beaver":
   check(model.chunks[preview.cell].has("beaver_dam_site"),"uses the full Beaver Dam pilot (dedicated tests cover it)")
   if not target.is_empty() and failures==0:
    DirAccess.make_dir_recursive_absolute(target)
    game.player.set_physics_process(false)
    game.strategy.set_process(false);game.strategy.set_physics_process(false)
    game.atmosphere.set_process(false)
    game.atmosphere._atmosphere_step(0.0)
    await capture(theme,preview.origin+Vector2(402,420))
   await frames(3)
   continue
  if theme=="outcast":
   check(model.chunks[preview.cell].has("outcast_site"),"uses the full Outcast pilot (dedicated tests cover it)")
   if not target.is_empty() and failures==0:
    DirAccess.make_dir_recursive_absolute(target)
    game.player.set_physics_process(false)
    game.strategy.set_process(false);game.strategy.set_physics_process(false)
    game.atmosphere.set_process(false)
    game.atmosphere._atmosphere_step(0.0)
    await capture(theme,preview.origin+Vector2(411,362))
   await frames(3)
   continue
  if theme=="neutral":
   check(model.chunks[preview.cell].has("old_hamlet"),"uses the full Old Hamlet pilot (dedicated tests cover it)")
   if not target.is_empty() and failures==0:
    DirAccess.make_dir_recursive_absolute(target)
    game.player.set_physics_process(false)
    game.strategy.set_process(false);game.strategy.set_physics_process(false)
    game.atmosphere.set_process(false)
    game.atmosphere._atmosphere_step(0.0)
    await capture(theme,preview.origin+Vector2(402,397))
   await frames(3)
   continue
  var cell=game.level.loaded.get(preview.cell)
  var custom=cell.buildings.filter(func(b):return b.data.has("frontier_art_role"))
  check(custom.size()==3,"all authored structures survive service generation: "+theme)
  for b in custom:
   var door=b.position+b.door_position
   check(game.level.planner.clear_body(game.level,door-Vector2(0,32),door+Vector2(0,32)),"walkable entrance: "+theme)
   check(game.assets.get_texture(District.texture(theme,b.data.frontier_art_role))!=null,"generated roof resolves: "+theme)
  var map=model.country.graph
  var nodes=[Vector2(140,442),Vector2(385,425),Vector2(630,430)].map(func(p):return map.get_closest_point(preview.origin+p))
  var route=map.get_point_path(nodes[0],nodes[2])
  check(nodes[0]>=0 and nodes[2]>=0 and route.size()>=4 and route.has(preview.origin+Vector2(385,425)),"connected curved road from same driving graph: "+theme)
  game.strategy.set_process(false);game.strategy.set_physics_process(false)
  game.strategy.update_civilians()
  var local=cell.npcs.filter(func(n):return n.identity==District.texture(theme,"resident"))
  check(not local.is_empty(),"generated resident uses real NPC system: "+theme)
  check(Save.new().save_game(game,"user://district-audit-no-save.dat")==ERR_UNAVAILABLE,"pilot keeps campaign saves untouched: "+theme)
  if not target.is_empty() and failures==0:
   DirAccess.make_dir_recursive_absolute(target)
   game.player.set_physics_process(false)
   for npc in cell.npcs:npc.set_process(false)
   game.atmosphere.set_process(false)
   game.atmosphere._atmosphere_step(0.0)
   await capture(theme,preview.origin+Vector2(402,420))
  if theme=="outcast":
   state.change_owner(preview.zone,"beaver")
   check(District.active_theme(game,model.chunks[preview.cell])=="neutral","unique Outcast theme is unavailable after liberation")
  await frames(3)
 print("DISTRICT_FRONTIER checks=",checks," failures=",failures)
 game.queue_free();await frames(4);quit(failures)
