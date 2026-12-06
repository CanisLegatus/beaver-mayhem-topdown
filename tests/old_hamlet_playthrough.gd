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
func truck_sweep(points:PackedVector2Array,width:float,length:float,lane:float,origin:Vector2)->bool:
 # Sweep a grid of points across the game's largest truck envelope on
 # each real route segment, rather than testing only a pedestrian centerline.
 for i in range(1,points.size()):
  var a=points[i-1]
  var b=points[i]
  var forward=(b-a).normalized()
  var side=forward.orthogonal()
  for j in range(5):
   var at=a.lerp(b,float(j)/4.0)
   if not Rect2(origin+Vector2.ONE*106,Vector2.ONE*588).has_point(at):continue
   at+=side*lane
   for x in [-width*.5,0.0,width*.5]:
    for y in [-length*.5,-length*.25,0.0,length*.25,length*.5]:
     if game.level.blocked(at+side*x+forward*y,4.0):
      print("Truck body clearance failed at ",at-origin," through ",at+side*x+forward*y-origin)
      return false
 return true
func drive_lanes(road:PackedVector2Array):
 var fleet=game.strategy.state.fleet
 var available=fleet.vehicles.values().filter(func(v):return v.faction=="spacex" and v.role=="supply")
 if available.size()<2:
  check(false,"two real Tesla Semis available for the drive");return
 var previous_position:Vector2=game.player.position
 game.player.set_physics_process(false)
 game.player.position+=Vector2(34,107)
 var nodes=[]
 var traffic_frame=false
 if not output.is_empty():
  DirAccess.make_dir_recursive_absolute(output)
  game.camera.zoom=Vector2.ONE*1.76
  game.camera.offset=road[road.size()/2]-game.player.position
  game.camera.reset_smoothing();game.camera.force_update_scroll()
 for i in 2:
  var path=Array(road).slice(3,road.size()-3)
  if i==1:path.reverse()
  var asset=available[i]
  var tangent:Vector2=(path[1]-path[0]).normalized()
  asset.position=path[0]-tangent.orthogonal()*46
  asset.heading=tangent.angle()+PI/2
  asset.route=path;asset.index=1;asset.status="Traveling";asset.task="";asset.physical=true
  var node=preload("res://scripts/strategy/vehicle.gd").new()
  node.setup(game.strategy,asset.id);game.strategy.add_child(node);nodes.append(node)
 var crossed=false
 var lane_gap=INF
 for i in 420:
  await physics_frame
  if nodes[0].get_real_velocity().length()>25 and nodes[1].get_real_velocity().length()>25 and absf(nodes[0].position.x-nodes[1].position.x)<34:
   crossed=true
   lane_gap=minf(lane_gap,nodes[0].position.distance_to(nodes[1].position))
   if not traffic_frame and not output.is_empty():
    traffic_frame=true
    await RenderingServer.frame_post_draw
    var image=game.display.viewport.get_texture().get_image()
    check(image!=null and not image.is_empty() and image.save_png(output+"/hamlet-traffic.png")==OK,"real Godot capture: passing trucks")
  if available[0].status=="Unloading" and available[1].status=="Unloading":break
 print("HAMLET_TRAFFIC cross=",crossed," gap=",lane_gap," final=",nodes[0].position,",",nodes[1].position)
 check(crossed and lane_gap>75,"two actual trucks pass with separate lanes on curved street")
 check(available[0].status=="Unloading" and available[1].status=="Unloading","both trucks reach the end through real steering")
 for i in 2:
  nodes[i].queue_free()
  available[i].status="Parked";available[i].physical=false
 game.player.position=previous_position
 await frames(3)
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
 root.size=Vector2i(1540,900);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.sound.muted=true
 check(game.level.model.district_preview.is_empty() and not game.level.model.chunks.values().any(func(c):return c.has("old_hamlet")),"campaign does not place the authored village")
 game.open_frontier_preview("neutral")
 var model=game.level.model
 var pilot:Dictionary=model.district_preview
 check(game.mode=="playing" and pilot.get("theme","")=="neutral","opens in a real game")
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
  if b.data.has("hamlet_role"):buildings[b.data.hamlet_role]=b
 check(pilot.zone=="frontier" and model.owner_at(k)=="neutral","village lies in the neutral ring")
 check(buildings.size()==3,"separate izba, shuttered shop and shed")
 check(model.civilians.service_posts.values().all(func(b):return not b.has("hamlet_role")),"shuttered shop is not an active service")
 var junction=o+Vector2(402,462)
 var before=o+Vector2(121,389)
 var after=o+Vector2(461,161)
 for p in [before,junction,after]:
  var id=graph.get_closest_point(p)
  check(id>=0 and graph.get_point_position(id).distance_to(p)<.1,"precise curved graph node "+str(p))
 var route=graph.get_point_path(graph.get_closest_point(before),graph.get_closest_point(after))
 check(route.size()>5 and route.has(junction),"north lane and main street share a real junction")
 var around=graph.get_point_path(graph.get_closest_point(o+Vector2(675,447)),graph.get_closest_point(o+Vector2(639,697)))
 check(around.has(o+Vector2(739,552)),"eastern road returns around the orchard instead of ending at the chunk edge")
 var clear=true
 for i in range(1,route.size()):
  if not game.level.planner.clear_body(game.level,route[i-1],route[i]):clear=false;break
 check(clear and not route.is_empty(),"no house or invisible prop collision on the junction route")
 var roads:Array=model.chunks[k].district_preview_roads
 var largest:Vector2=preload("res://scripts/strategy/war_balance.gd").MODELS.spacex_supply.size
 check(roads[0].width>=largest.x*2.0+20.0,"main street has two full-width lanes plus margin")
 for lane in [-46.0,46.0]:
  check(truck_sweep(roads[0].points,largest.x,largest.y,lane,o),"largest truck clears main street lane "+str(lane))
 for i in range(1,roads.size()):
  check(roads[i].width>=largest.x+16.0 and truck_sweep(roads[i].points,largest.x,largest.y,0.0,o),"largest truck clears single-lane turn "+str(i))
 var native_ids=[]
 for role in ["izba","shop","shed"]:
  if not buildings.has(role):continue
  var b=buildings[role]
  native_ids.append(b.data.id)
  var door=b.position+b.door_position
  check(b.contains_floor(door-Vector2(0,39)) and game.level.planner.clear_body(game.level,door+Vector2(0,30),door-Vector2(0,39)),"walkable real door to "+role)
  check(game.assets.get_texture("district_hamlet/"+role)!=null,"roof sprite resolves: "+role)
  check(b.furniture.size()>=4,"purpose-built furniture: "+role)
  for piece in b.furniture:
   if piece.type.begins_with("district_hamlet/"):check(b.textures.has(piece.type),"custom furniture resolves: "+piece.type)
 var local_prefix="citizen-%d-%d-"%[k.x,k.y]
 var residents=model.investigation.people.values().filter(func(p):return p.id.begins_with(local_prefix))
 check(residents.size()==2,"only two actual residents in the near-abandoned village")
 check(chunk.npcs.any(func(n):return n.identity=="district_hamlet/agafya") and chunk.npcs.any(func(n):return n.identity=="district_hamlet/stepan"),"both locals use civilian AI and distinct sprites")
 check(not model.investigation.people.values().any(func(p):return p.id.begins_with("citizen-") and p.get("home_building","") in native_ids and not p.id.begins_with(local_prefix)),"no unrelated residents fill village houses")
 check(Save.new().save_game(game,"user://old-hamlet-no-save.dat")==ERR_UNAVAILABLE,"pilot keeps campaign saves untouched")
 if failures==0:await drive_lanes(roads[0].points)
 if not output.is_empty() and failures==0:
  DirAccess.make_dir_recursive_absolute(output)
  game.player.set_physics_process(false);game.atmosphere.set_process(false)
  game.atmosphere._atmosphere_step(0.0)
  for npc in chunk.npcs:npc.set_process(false)
  await capture("hamlet-overview",o+Vector2(402,397),1.05)
  for role in ["izba","shop","shed"]:
   var b=buildings[role]
   game.player.position=b.position+b.door_position-Vector2(0,40)
   await capture("hamlet-"+role,b.position+b.data.rect.size*.5,2.9)
   check(b.roof_alpha<.1,"roof opens only after entering the "+role)
 print("OLD_HAMLET checks=",checks," failures=",failures)
 game.queue_free();await frames(4);quit(failures)
