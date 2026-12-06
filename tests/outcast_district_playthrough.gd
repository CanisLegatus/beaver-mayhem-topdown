extends SceneTree
const Game=preload("res://scripts/game.gd")
const District=preload("res://scripts/world/district_frontier_preview.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
var game
var failures=0
var checks=0
var output=""
func _initialize():run.call_deferred()
func frames(n:int):
 for i in n:await process_frame
func check(ok:bool,message:String):
 checks+=1
 if ok:print("PASS ",message)
 else:failures+=1;push_error("FAIL "+message)
func capture(label:String,center:Vector2,zoom:float):
 game.camera.zoom=Vector2.ONE*zoom
 game.camera.offset=center-game.player.position
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 await frames(30)
 await RenderingServer.frame_post_draw
 var shot=game.display.viewport.get_texture().get_image()
 check(shot!=null and not shot.is_empty() and shot.save_png(output+"/"+label+".png")==OK,"real Godot capture: "+label)
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
 root.size=Vector2i(1540,900);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.sound.muted=true
 check(game.level.model.district_preview.is_empty() and not game.level.model.chunks.values().any(func(c):return c.has("outcast_site")),"ordinary campaign does not place authored occupation")
 game.open_frontier_preview("outcast")
 var model=game.level.model
 var pilot:Dictionary=model.district_preview
 check(game.mode=="playing" and pilot.get("theme","")=="outcast","opens from game, with real world state")
 if game.strategy==null or pilot.is_empty():
  print("Invalid game: ",model.investigation.validate())
  game.queue_free();await frames(4);quit(1);return
 var o:Vector2=pilot.origin
 var k:Vector2i=pilot.cell
 var state=game.strategy.state
 var graph=model.country.graph
 game.strategy.set_process(false);game.strategy.set_physics_process(false)
 game.strategy.update_structures();game.strategy.update_civilians()
 var chunk=game.level.loaded.get(k)
 var buildings={}
 for b in chunk.buildings:
  if b.data.has("outcast_role"):buildings[b.data.outcast_role]=b
 check(buildings.size()==3,"separate lodge, archive and chapel")
 check(state.has_outcast_occupation(pilot.zone) and pilot.zone!="frontier","preview simulates a won raid in a real province")
 var junction=o+Vector2(412,595)
 var before=o+Vector2(136,484)
 var after=o+Vector2(419,151)
 for p in [before,junction,after]:
  var id=graph.get_closest_point(p)
  check(id>=0 and graph.get_point_position(id).distance_to(p)<.1,"precise curved graph node "+str(p))
 var route=graph.get_point_path(graph.get_closest_point(before),graph.get_closest_point(after))
 check(route.size()>5 and route.has(junction),"curve and branch actually share graph junction")
 var clear=true
 for i in range(1,route.size()):
  if not game.level.planner.clear_body(game.level,route[i-1],route[i]):clear=false;break
 check(clear and not route.is_empty(),"no house or invisible prop collision on the junction route")
 for role in ["lodge","archive","chapel"]:
  if not buildings.has(role):continue
  var b=buildings[role]
  var door=b.position+b.door_position
  check(b.contains_floor(door-Vector2(0,39)) and game.level.planner.clear_body(game.level,door+Vector2(0,30),door-Vector2(0,39)),"walkable real door to "+role)
  check(game.assets.get_texture("district_outcast/"+role)!=null,"roof sprite resolves: "+role)
  check(b.district_plan.rooms.size()>=2 and b.furniture.size()>=5,"purpose-built zones and furniture: "+role)
  check(b.is_occupied_site(),"special styling enabled after raid: "+role)
  for piece in b.furniture:
   if piece.type.begins_with("district_outcast/"):check(b.textures.has(piece.type),"custom furniture resolves: "+piece.type)
 for identity in ["district_outcast/resident","district_outcast/resident_seer"]:
  check(chunk.npcs.any(func(n):return n.identity==identity),"worker variation uses actual NPC system: "+identity)
 await frames(3)
 var spores=chunk.get_node_or_null("OutcastSpores")
 check(spores!=null and spores.visible,"occupation activates visible spores")
 check(game.assets.get_texture("district_outcast/resident")!=null and game.assets.get_texture("district_outcast/resident_seer")!=null,"both Outcast worker variants load")
 check(game.assets.get_texture("district_outcast/growth")!=null,"spore clusters use reference-matched art")
 check(Save.new().save_game(game,"user://outcast-district-no-save.dat")==ERR_UNAVAILABLE,"pilot keeps campaign saves untouched")
 if not output.is_empty() and failures==0:
  DirAccess.make_dir_recursive_absolute(output)
  game.player.set_physics_process(false);game.atmosphere.set_process(false)
  game.atmosphere._atmosphere_step(0.0)
  for npc in chunk.npcs:npc.set_process(false)
  await capture("outcast-overview",o+Vector2(411,362),1.12)
  for role in ["lodge","archive","chapel"]:
   var b=buildings[role]
   game.player.position=b.position+b.door_position-Vector2(0,41)
   await capture("outcast-"+role,b.position+b.data.rect.size*.5,2.9)
   check(b.roof_alpha<.1,"roof opens only after entering the "+role)
 state.change_owner(pilot.zone,"beaver")
 check(District.active_theme(game,model.chunks[k])=="neutral" and buildings.values().all(func(b):return not b.is_occupied_site()),"liberation clears unique visual state")
 await frames(3)
 check(spores!=null and not spores.visible,"spores clear after liberation")
 state.change_owner(pilot.zone,"outcast")
 check(not state.has_outcast_occupation(pilot.zone),"ordinary ownership update cannot activate occupation")
 print("OUTCAST_DISTRICT checks=",checks," failures=",failures)
 game.queue_free();await frames(4);quit(failures)
