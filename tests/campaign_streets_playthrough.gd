extends SceneTree
const Data=preload("res://scripts/world/world_data.gd")
const District=preload("res://scripts/world/campaign_districts.gd")
const Geometry=preload("res://scripts/world/building_geometry.gd")
const Orientation=preload("res://scripts/world/lot_orientation.gd")
const Game=preload("res://scripts/game.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const Outcasts=preload("res://scripts/strategy/outcasts.gd")
var checks=0
var failures=0
var output=""
var game
func _initialize():run.call_deferred()
func tick(n:int):
 for i in n:await process_frame
func check(ok:bool,message:String):
 checks+=1
 if ok:print("PASS ",message)
 else:failures+=1;push_error("FAIL "+message)
func verify_model(seed:int)->Dictionary:
 var model=Data.new();var start=Time.get_ticks_msec();model.generate(seed,8)
 var graph=model.country.graph
 var root_id=graph.get_closest_point(model.spawn)
 var reachable={root_id:true}
 var open=[root_id]
 while not open.is_empty():
  for neighbor in graph.get_point_connections(open.pop_back()):
   if not reachable.has(neighbor):reachable[neighbor]=true;open.append(neighbor)
 var missed_hq=[]
 for key in model.bases:
  var hq=model.bases[key]
  var point=graph.get_closest_point(hq.road_entry)
  if not reachable.has(point) or graph.get_point_position(point).distance_to(hq.road_entry)>110.0:missed_hq.append(key)
 var blocked=[]
 var disconnected=[]
 var nearest=[]
 var turn_count=0
 var styles={}
 var things=[]
 var num_support=0
 for data in model.chunks.values():
  for building in data.buildings:
   if not building.get("visible_entrance",false):blocked.append(str(data.cell)+" missing porch")
   if building.get("sx_support_v8",false):num_support+=1
   if building.get("district_turn",0)%2!=0:
    turn_count+=1
    styles[data.regional_style]=true
   if not building.has("campaign_role"):continue
   var geometry=Geometry.new();geometry.setup(building)
   var point:Vector2=building.rect.position+geometry.door_position
   var forward=Orientation.facing(building)
   if not geometry.contains_floor(point-forward*22):blocked.append(str(data.cell)+":floor:"+building.campaign_role)
   for step in range(-23,33,5):
    if geometry.blocked(point+forward*step,13):
     blocked.append(str(data.cell)+":door:"+building.campaign_role);break
   if geometry.door_position.distance_to(Orientation.local_door(building))>.1:blocked.append(str(data.cell)+":mismatch")
   if data.has("campaign_district"):things.append([building.rect,building.get("district_turn",0),building.campaign_role])
  for walk in data.get("campaign_walks",[]):
   var id=graph.get_closest_point(walk.path[1])
   if not reachable.has(id):disconnected.append(data.cell)
 var network={}
 var count=0
 var isolated=[]
 for edge in model.country.segments.values():
  var kind:String=edge.get("street_kind","")
  if kind.is_empty():continue
  count+=1
  network[kind]=network.get(kind,0)+1
  if not reachable.has(graph.get_closest_point(edge.a)) or not reachable.has(graph.get_closest_point(edge.b)):isolated.append(edge.a)
 var landforms={}
 for data in model.chunks.values():landforms[data.get("regional_landform","")]=true
 var origin_counts={}
 var wrong_home=[]
 for resident in model.investigation.people.values():
  if not resident.id.begins_with("citizen-"):continue
  var home:String=resident.get("home_building","")
  var parts=resident.id.split("-")
  var expected=Vector2i(int(parts[1]),int(parts[2]))
  if not model.civilians.buildings.has(home) or Vector2i(model.civilians.buildings[home].rect.position/800)!=expected:
   wrong_home.append(resident.id)
  origin_counts[home]=origin_counts.get(home,0)+1
 var pre="seed %d: "%seed
 check(wrong_home.is_empty() and origin_counts.values().all(func(n):return n<=4),pre+"residents stay in actual local houses, no crowds in a fallback module")
 check(landforms.has("marsh") and landforms.has("grove") and landforms.has("clearing") and landforms.has("utility") and landforms.has("farmland"),pre+"wet ground, groves, open fields and utility fringes vary independently of the town layouts")
 check(missed_hq.is_empty(),pre+"49 HQs remain connected "+str(missed_hq))
 check(disconnected.is_empty(),pre+"building routes join the national graph "+str(disconnected))
 check(isolated.is_empty() and count>55 and network.get("loop",0)>5 and network.get("court",0)>5,pre+"connected local streets, courts and loops "+str(network))
 check(blocked.is_empty(),pre+"real porch aligns with an unblocked entrance "+str(blocked))
 check(turn_count>=18 and styles.size()>=3,pre+"vertical buildings in multiple regional styles "+str(turn_count))
 check(num_support>=8,pre+"generated non-hangar SpaceX buildings receive support art "+str(num_support))
 check(model.investigation.validate().is_empty(),pre+"story and services survive")
 print("STREET_SAMPLE ",seed," curves/links=",model.country.segments.size()," locals=",network," districts=",model.campaign_districts.size()," elapsed_ms=",Time.get_ticks_msec()-start)
 return {"tag":str(things).sha256_text(),"road_count":model.country.segments.size(),"streets":count,"turns":turn_count}
func spot(model,style:String)->Dictionary:
 var candidates=model.chunks.values().filter(func(x):return x.regional_style==style and x.has("campaign_district"))
 candidates.sort_custom(func(a,b):
  var ac=a.buildings.filter(func(h):return h.get("district_turn",0)%2==1).size()
  var bc=b.buildings.filter(func(h):return h.get("district_turn",0)%2==1).size()
  return ac*12+a.buildings.size()>bc*12+b.buildings.size())
 return candidates[0]
func capture(label:String,focus:Vector2,player_at:Vector2,zoom:float=1.27):
 game.level.stream_at(focus,true)
 game.player.position=player_at
 game.player.set_physics_process(false)
 game.camera.zoom=Vector2.ONE*zoom;game.camera.offset=focus-player_at
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 game.atmosphere.set_process(false);game.atmosphere._atmosphere_step(0.0)
 await tick(29)
 await RenderingServer.frame_post_draw
 var shot=game.display.viewport.get_texture().get_image()
 check(shot!=null and not shot.is_empty() and shot.save_png(output+"/"+label+".png")==OK,"real Godot frame: "+label)
func raid_path(state):
 state.tick_interval=1e6
 state.time=state.territories.frontier.next_raid
 Outcasts.advance_frontier(state)
 var operation={}
 for candidate in state.operations.values():
  if candidate.source=="frontier":operation=candidate;break
 check(not operation.is_empty(),"frontier raid launches")
 if operation.is_empty():return {}
 for i in range(420):
  state.advance(.5)
  state.motion.pump(Time.get_ticks_usec()+4000)
  if operation.status!="Traveling":break
 check(operation.status=="Assaulting","real band reaches the province")
 return operation if operation.status=="Assaulting" else {}
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
 var seen={}
 var first={}
 for seed in [42,7,70,113,1337,2026]:
  var sample=verify_model(seed)
  if seed==42:first=sample
  seen[sample.tag]=true
 check(seen.size()==6,"six distinct street/building layouts")
 check(verify_model(42)==first,"same seed reproduces the new street and orientation choices")
 if failures>0:
  print("CAMPAIGN_STREETS checks=",checks," failures=",failures);quit(failures);return
 root.size=Vector2i(1540,900);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.sound.muted=true
 game.open_campaign_districts(42)
 var model=game.level.model
 check(model.generation==8 and game.mode=="playing","new mode starts generation 8")
 var state=game.strategy.state
 game.strategy.set_process(false);game.strategy.set_physics_process(false)
 for key in ["road_dam","road_sx","road_outcast","road_hamlet","porch_dam","porch_farm","porch_sx","porch_hamlet","sx_support_cargo","sx_support_module","sx_support_counter","sx_support_bunk"]:
  check(game.assets.get_texture("district_streets/"+key)!=null,"generated texture "+key)
 if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
 for style in ["beaver","redneck","spacex","neutral"]:
  var art=spot(model,style)
  var focus=Vector2(art.cell)*800+Vector2.ONE*400
  if not output.is_empty():await capture("streets-"+style,focus,art.campaign_walks[0].path[1],1.22)
 var site=spot(model,"redneck")
 var rotated=site.buildings.filter(func(b):return b.get("district_turn",0)%2==1)[0]
 var angle:Vector2=Orientation.facing(rotated)
 var portal:Vector2=rotated.rect.position+Orientation.local_door(rotated)
 game.level.stream_at(rotated.rect.get_center(),true)
 game.player.position=portal+angle*32
 await tick(22)
 var building=game.level.loaded[site.cell].buildings.filter(func(b):return b.data.id==rotated.id)[0]
 check(building.porch_art!=null and building.porch_art.position.distance_to(building.door_position)<.1,"runtime porch uses the real turned doorway")
 check(game.level.planner.clear_body(game.level,portal+angle*30,portal-angle*35),"new side entrance can be crossed by player")
 var npc_path=model.civilians.doorway_route(portal+angle*38,portal-angle*36).entry
 check(npc_path.size()==3 and npc_path[0].distance_to(portal+angle*30)<.1 and npc_path[2].distance_to(portal-angle*34)<.1,"civilian approach follows the same side doorway")
 check(building.roof_alpha>.95,"roof remains visible at the porch")
 if not output.is_empty():await capture("side-entrance",rotated.rect.get_center(),portal+angle*30,2.1)
 game.player.position=portal-angle*33
 await tick(34)
 check(building.reveal,"crossing the threshold reveals the rotated building")
 if not output.is_empty():await capture("side-interior",rotated.rect.get_center(),portal-angle*33,2.8)
 var support_cells=model.chunks.values().filter(func(d):return d.buildings.any(func(b):return b.get("sx_support_v8",false) and b.type in ["house","cabin"]))
 check(not support_cells.is_empty(),"ordinary SpaceX houses use residential modules, not repurposed labs")
 if not support_cells.is_empty():
  var support_data=support_cells[0]
  var support=support_data.buildings.filter(func(b):return b.get("sx_support_v8",false) and b.type in ["house","cabin"])[0]
  var support_door:Vector2=support.rect.position+Orientation.local_door(support)
  if not output.is_empty():await capture("spacex-module",support.rect.get_center(),support_door-Vector2(0,35),2.6)
 var raid=raid_path(state)
 if not raid.is_empty():
  var zone:String=raid.target
  var previous:String=state.territories[zone].owner
  var target=model.campaign_districts[zone].cell
  var target_data=model.chunks[target]
  var territory:Dictionary=state.territories[zone]
  for leader in state.leaders.defending(raid):leader.position=territory.control+Vector2(0,900)
  # A police station now releases its reserves in waves. Defeating the first
  # group must not repaint the province before its actual capture.
  var wave_limit:int=territory.militia.size()+raid.defenders.size()+1
  for wave in range(wave_limit):
   if raid.status!="Assaulting":break
   for soldier in raid.defenders:state.battles.loss(raid.id,soldier.id,soldier.get("faction",previous))
   raid.defenders.clear()
   state.finish(raid)
   if raid.status=="Assaulting":
    check(territory.owner==previous and not District.active_occupation(game,target),"the original roads remain while reinforcements defend the province")
  check(raid.status=="Completed" and state.has_outcast_occupation(zone) and District.active_occupation(game,target),"Outcast roads follow the genuine completed raid")
  if not output.is_empty():await capture("streets-outcast",Vector2(target)*800+Vector2.ONE*400,target_data.campaign_walks[0].path[1],1.22)
 var save=Save.new()
 var path="user://streets-roundtrip.dat"
 check(save.save_game(game,path)==OK and save.load_game(game,path)==OK and game.level.model.generation==8,"new street world round-trips without replacing old save slots")
 DirAccess.remove_absolute(path)
 print("CAMPAIGN_STREETS checks=",checks," failures=",failures)
 game.queue_free();await tick(4);quit(failures)
