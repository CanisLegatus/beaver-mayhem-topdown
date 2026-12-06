extends SceneTree
const Data=preload("res://scripts/world/world_data.gd")
const District=preload("res://scripts/world/campaign_districts.gd")
const Geometry=preload("res://scripts/world/building_geometry.gd")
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
 var m=Data.new()
 m.generate(seed,7)
 var graph=m.country.graph
 var root_id=graph.get_closest_point(m.spawn)
 var reachable={root_id:true}
 var open=[root_id]
 while not open.is_empty():
  for neighbor in graph.get_point_connections(open.pop_back()):
   if not reachable.has(neighbor):reachable[neighbor]=true;open.append(neighbor)
 var missed_hq=[]
 for key in m.bases:
  var hq=m.bases[key]
  var point=graph.get_closest_point(hq.road_entry)
  if not reachable.has(point) or graph.get_point_position(point).distance_to(hq.road_entry)>110.0:missed_hq.append(key)
 var disconnected=[]
 var blocked=[]
 var owners={}
 var edges=m.country.segments.values()
 var curves=edges.filter(func(e):return e.get("district_curve",false)).size()
 var main=edges.filter(func(e):return e.width>=176.0).size()
 var fingerprint=[]
 var footprints={}
 for key in m.campaign_districts:
  var spec=m.campaign_districts[key]
  var chunk=m.chunks[spec.cell]
  var local=[]
  owners[spec.faction]=owners.get(spec.faction,0)+1
  for b in chunk.buildings:
   if not b.has("campaign_role"):continue
   local.append([b.campaign_role,b.rect.position-Vector2(spec.cell)*800,b.district_mirror])
   var interior=Geometry.new();interior.setup(b)
   if interior.district_plan.is_empty() or interior.furniture.size()<4 or interior.blocked(b.rect.position+interior.door_position-Vector2(0,30),12):
    blocked.append(key+":"+b.campaign_role+" door")
   if m.country.nearby_segments(spec.cell).any(func(e):return District.collision_with_route(b.rect,e,e.width*.5+7)):
    blocked.append(key+":"+b.campaign_role+" road")
   if m.flooded(b.rect.grow(10)):blocked.append(key+":"+b.campaign_role+" water")
  for walk in chunk.campaign_walks:
   var id=graph.get_closest_point(walk.path[1])
   if not reachable.has(id):disconnected.append(key)
  fingerprint.append([key,spec.cell,local])
  footprints[str(local)]=true
 var signature=[]
 for e in edges:signature.append("%s:%s:%f"%[e.a,e.b,e.width])
 signature.sort()
 var covered=m.chunks.values().filter(func(c):return c.has("regional_style") and c.has("regional_details")).size()
 var tagged=m.chunks.values().filter(func(c):return c.props.any(func(prop):return prop.has("regional_art")) or not c.get("regional_details",[]).is_empty()).size()
 var prefix="seed %d: "%seed
 check(covered==m.chunks.size() and tagged>=640,prefix+"worldwide regional art including wild parcels "+str([covered,tagged]))
 check(m.chunks.values().all(func(c):return c.buildings.all(func(b):return b.has("regional_style"))),prefix+"all original and generated buildings receive regional styling")
 check(missed_hq.is_empty(),prefix+"all 49 HQ approaches on one road network "+str(missed_hq))
 check(disconnected.is_empty(),prefix+"every district entrance reaches that same connected network "+str(disconnected))
 check(blocked.is_empty(),prefix+"doors, roads and buildings remain physically clear "+str(blocked))
 check(owners.size()==4 and owners.get("neutral",0)==4 and m.campaign_districts.size()>=48,prefix+"faction neighborhoods and four distinct neutral settlements "+str(owners))
 check(curves>12 and main>200 and footprints.size()>42,prefix+"actual curved segments, wide arterials and varied plots "+str([curves,main,footprints.size()]))
 check(m.investigation.validate().is_empty(),prefix+"investigation and all quest sites preserved")
 check(m.chunks.values().filter(func(c):return c.has("campaign_name")).all(func(c):return m.province(c.cell)=="frontier"),prefix+"neutral hamlets stay in the ring")
 return {"signature":str(fingerprint).sha256_text(),"road_edges":edges.size(),"road_signature":str(signature).sha256_text(),"districts":m.campaign_districts.size()}
func capture(label:String,focus:Vector2,player_at:Vector2,zoom:float=1.1):
 game.level.stream_at(focus,true)
 game.player.position=player_at
 game.player.set_physics_process(false)
 game.camera.zoom=Vector2.ONE*zoom;game.camera.offset=focus-player_at
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 game.atmosphere.set_process(false);game.atmosphere._atmosphere_step(0.0)
 await tick(30)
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
 check(not operation.is_empty(),"frontier war operation launches in the procedural campaign")
 if operation.is_empty():return {}
 for i in range(420):
  state.advance(.5)
  state.motion.pump(Time.get_ticks_usec()+4000)
  if operation.status!="Traveling":break
 check(operation.status=="Assaulting","real band reaches and assaults a province on the generated network")
 if operation.status!="Assaulting":return {}
 return operation
func choose(model,faction:String)->Dictionary:
 var choices=model.campaign_districts.values().filter(func(x):return x.faction==faction)
 choices.sort_custom(func(a,b):return a.lots>b.lots)
 return choices[0]
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
 var seen={}
 for seed in [42,7,70,113,1337,2026]:
  var sample=verify_model(seed)
  seen[sample.signature]=true
  print("WORLD SAMPLE ",seed," ",sample)
 check(seen.size()==6,"six distinct district placement and room-layout signatures")
 var a=verify_model(42)
 var repeat=verify_model(42)
 check(a==repeat,"same seed reproduces world geometry and traffic graph")
 if failures>0:
  print("CAMPAIGN_WORLD checks=",checks," failures=",failures);quit(failures);return
 root.size=Vector2i(1540,900);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.sound.muted=true
 game.start_level(42,7);game.resume()
 var m=game.level.model
 check(game.mode=="playing" and m.generation==7 and m.district_preview.is_empty(),"real campaign generation opens, not a showcase fixture")
 var s=game.strategy.state
 var art=preload("res://scripts/world/province_art.gd")
 for style in art.ASSETS:
  check(art.ASSETS[style].all(func(key):return game.assets.get_texture(art.ART+key)!=null),"complete terrain kit resolves: "+style)
 game.strategy.set_process(false);game.strategy.set_physics_process(false)
 check(s.territories.keys().all(func(k):return not s.has_outcast_occupation(k)),"Outcast architecture has no place at campaign startup")
 if not output.is_empty():
  DirAccess.make_dir_recursive_absolute(output)
  for style in ["beaver","redneck","spacex","neutral"]:
   var chosen=choose(m,style)
   var data=m.chunks[chosen.cell]
   var focus=Vector2(chosen.cell)*800+Vector2.ONE*400
   await capture("seed42-"+style,focus,data.campaign_walks[0].path[1],1.15)
   var outskirts=m.chunks.values().filter(func(c):return c.regional_style==style and not c.has("campaign_district") and c.regional_use in ["field","wild","works"] and c.regional_details.size()>=2)
   outskirts.sort_custom(func(a,b):
    var sa=a.regional_yards.size()*3+a.regional_details.size()+a.props.filter(func(x):return x.has("regional_art")).size()
    var sb=b.regional_yards.size()*3+b.regional_details.size()+b.props.filter(func(x):return x.has("regional_art")).size()
    return sa>sb)
   if not outskirts.is_empty():
    var outside:Vector2=Vector2(outskirts[0].cell)*800+Vector2.ONE*400
    await capture("seed42-verge-"+style,outside,outside,1.24)
 var raid=raid_path(s)
 if not raid.is_empty():
  var zone:String=raid.target
  var previous:String=s.territories[zone].owner
  var spec=m.campaign_districts.get(zone,{})
  check(not spec.is_empty(),"raid target has a different generated neighborhood")
  if not spec.is_empty():
   var site:Vector2i=spec.cell
   var focus=Vector2(site)*800+Vector2.ONE*400
   var data=m.chunks[site]
   if not output.is_empty():await capture("raid-before",focus,data.campaign_walks[0].path[1],1.27)
   else:game.level.stream_at(focus,true);game.player.position=data.campaign_walks[0].path[1]
   for soldier in raid.defenders:s.battles.loss(raid.id,soldier.id,soldier.get("faction",previous))
   raid.defenders.clear()
   for leader in s.leaders.defending(raid):leader.position=s.territories[zone].control+Vector2(0,900)
   s.finish(raid)
   check(s.has_outcast_occupation(zone) and District.active_occupation(game,site),"actual frontier victory switches district to Outcast architecture")
   var chunk=game.level.loaded.get(site)
   check(chunk.buildings.any(func(b):return b.data.has("occupation_role") and b.is_occupied_site()),"live generated roofs recognize occupation")
   # Ask the runtime to deliver its normal visual-revision refresh.
   game.strategy.clock=0;game.strategy._process(0.0)
   if not output.is_empty():await capture("raid-after",focus,data.campaign_walks[0].path[1],1.27)
   var save=Save.new()
   var path="user://district-world-check.dat"
   check(save.save_game(game,path)==OK,"campaign, not a pilot, can be saved")
   check(save.load_game(game,path)==OK,"generation 7 campaign round-trips")
   m=game.level.model
   s=game.strategy.state
   check(s.has_outcast_occupation(zone) and m.campaign_districts[zone].cell==site,"occupation and generated district survive reload")
   s.change_owner(zone,previous)
   check(not District.active_occupation(game,site),"liberation restores the original art set")
   s.change_owner(zone,"outcast")
   check(not District.active_occupation(game,site),"unproven ownership cannot bring the horror assets back")
   DirAccess.remove_absolute(path)
 print("CAMPAIGN_WORLD checks=",checks," failures=",failures)
 game.queue_free();await tick(4);quit(failures)
