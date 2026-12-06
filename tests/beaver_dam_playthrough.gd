extends SceneTree
const Game=preload("res://scripts/game.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const Pilot=preload("res://scripts/world/beaver_dam_preview.gd")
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
 check(game.level.model.district_preview.is_empty(),"ordinary campaign is untouched")
 game.open_frontier_preview("beaver")
 var model=game.level.model
 var pilot:Dictionary=model.district_preview
 check(game.mode=="playing" and pilot.get("theme","")=="beaver","Beaver Dam opens from the real game")
 if game.strategy==null or pilot.is_empty():
  print("Invalid game: ",model.investigation.validate())
  game.queue_free();await frames(4);quit(1);return
 var o:Vector2=pilot.origin
 var k:Vector2i=pilot.cell
 var q=o+Vector2(0,800)
 var state=game.strategy.state
 var graph=model.country.graph
 game.strategy.set_process(false);game.strategy.set_physics_process(false)
 game.strategy.update_structures();game.strategy.update_civilians()
 var buildings={}
 for key in [k,k+Vector2i.DOWN]:
  var chunk=game.level.loaded.get(key)
  if chunk:
   for b in chunk.buildings:
    if b.data.has("beaver_dam_role"):buildings[b.data.beaver_dam_role]=b
   if not output.is_empty():
    for npc in chunk.npcs:npc.set_process(false)
 check(buildings.size()==3,"separate lodge, sawmill, and bunkhouse")
 check(model.chunks.values().filter(func(c):return c.has("beaver_dam_site")).size()==2,"only two Beaver pilot chunks have the new design")
 check(game.level.blocked(o+Pilot.POND,12) and not game.level.blocked(o+Vector2(577,377),10),"real water collision, pier remains walkable")
 var crossing=o+Vector2(381,800)
 var before=o+Vector2(406,701)
 var after=q+Vector2(348,165)
 for p in [before,crossing,after]:
  var id=graph.get_closest_point(p)
  check(id>=0 and graph.get_point_position(id).distance_to(p)<.1,"precise curved graph node "+str(p))
 var route=state.logistics.route(before,after,"beaver")
 check(route.size()>3 and route.has(crossing),"transport path crosses the pilot seam")
 check(not state.logistics.route(after,before,"beaver").is_empty(),"reverse route crosses the same seam")
 var streets_clear=true
 for i in range(1,route.size()):
  if not game.level.planner.clear_body(game.level,route[i-1],route[i]):streets_clear=false;break
 check(streets_clear and not route.is_empty(),"freight path not blocked by water or buildings")
 for role in ["lodge","sawmill","bunkhouse"]:
  if not buildings.has(role):continue
  var b=buildings[role]
  var door=b.position+b.door_position
  check(b.contains_floor(door-Vector2(0,37)) and game.level.planner.clear_body(game.level,door+Vector2(0,31),door-Vector2(0,37)),"walkable real door to "+role)
  check(game.assets.get_texture("district_beaver/"+role)!=null,"roof sprite resolves: "+role)
  check(b.district_plan.rooms.size()>=3 and b.furniture.size()>=5,"purpose-built zones and furniture: "+role)
 if buildings.has("lodge") and buildings.has("sawmill"):
  var home=buildings.lodge;var mill=buildings.sawmill
  check(home.furniture.any(func(x):return x.type=="bed") and not mill.furniture.any(func(x):return x.type=="bed"),"sleeping belongs in the lodge, not the sawmill")
  check(mill.furniture.any(func(x):return x.type=="sawmill_machine") and not home.dividers.is_empty() and mill.dividers.is_empty(),"open production aisle vs. walled home")
  check(home.district_plan.rooms[0].surface!=mill.district_plan.rooms[0].surface,"home and mill do not share flooring design")
 var dam_lodges=buildings.values().map(func(b):return b.data.id)
 var core_prefix="citizen-%d-%d-"%[k.x,k.y]
 var yard_prefix="citizen-%d-%d-"%[k.x,k.y+1]
 var misplaced=model.investigation.people.values().any(func(p):
  return p.id.begins_with("citizen-") and p.get("home_building","") in dam_lodges and not p.id.begins_with(core_prefix) and not p.id.begins_with(yard_prefix))
 check(not misplaced,"outsiders are not rerouted into the pilot lodge bedrooms")
 check(game.level.loaded[k].npcs.any(func(n):return n.identity=="district_frontier/beaver_resident"),"Beaver residents use existing civilian system")
 check(Save.new().save_game(game,"user://beaver-dam-no-save.dat")==ERR_UNAVAILABLE,"pilot keeps campaign saves untouched")
 if not output.is_empty() and failures==0:
  DirAccess.make_dir_recursive_absolute(output)
  game.player.set_physics_process(false);game.atmosphere.set_process(false)
  game.atmosphere._atmosphere_step(0.0)
  await capture("beaver-dam-overview",o+Vector2(415,390),1.1)
  await capture("beaver-dam-loading-yard",q+Vector2(396,197),1.7)
  for role in ["lodge","sawmill"]:
   var b=buildings[role]
   game.player.position=b.position+b.door_position-Vector2(0,45)
   await capture("beaver-dam-"+role,b.position+b.data.rect.size*.5,3.0)
   check(b.roof_alpha<.1,"roof opens only after entering the "+role)
 print("BEAVER_DAM checks=",checks," failures=",failures)
 game.queue_free();await frames(4);quit(failures)
