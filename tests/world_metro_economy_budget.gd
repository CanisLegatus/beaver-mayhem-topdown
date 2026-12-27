extends SceneTree
# Fixed world and public station entry. Deliberately reaches economy ticks
# at known times; this is a scheduling/correctness gate, not a FPS claim.
const Game=preload("res://scenes/main.tscn")
var g
var passed:=0
var checked:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 checked+=1
 if ok:passed+=1
 print("PASS " if ok else "FAIL ",label)
func run():
 root.size=Vector2i(960,540)
 g=Game.instantiate();root.add_child(g)
 var boot_deadline:=Time.get_ticks_msec()+60000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<boot_deadline:await process_frame
 if g.level==null or g.mode=="loading":printerr("FIXED WORLD BOOT FAILED");quit(1);return
 g.resume()
 check(g.level.model.generation==12 and g.level.model.investigation.people.size()==41552,"real signed Metropolis campaign")
 check(g.assets.pending_atlases.is_empty() and g.assets.METROPOLIS_ATLASES.all(func(n):return g.assets.textures.get(n) is Texture2D),"both full-resolution authored atlases loaded before first live frame")
 var data=g.level.model.investigation
 check(is_same(data.people,data._home_bucket_source) and data._home_bucket_size==41552,"resident home index prebuilt before outdoor gameplay")
 var count:=0
 for ids:Array in data._home_buckets.values():count+=ids.size()
 check(count==41552,"background index retains every authored record")
 var start:Dictionary={}
 for row in g.transit_network.lines:
  if row.mode!="metro":continue
  start=g.transit_network.stop(row.stop_ids[2]);break
 if start.is_empty():quit(1);return
 var door:Vector2=start.get("street_entrance",start.position)
 g.player.position=door
 g.level.stream_at(door,true);g.camera.reset_smoothing();g.camera.force_update_scroll()
 var resident_ids:Dictionary={}
 var duplicates:=false
 for chunk in g.level.loaded.values():
  for npc in chunk.npcs:
   if not is_instance_valid(npc):continue
   if resident_ids.has(npc.case_id):duplicates=true
   resident_ids[npc.case_id]=true
 var actual_expected:=0
 for person:Dictionary in data.people.values():
  if person.alive and g.level.loaded.has(person.cell) and person.id!=g.keeper.case_id:actual_expected+=1
 check(g.level.loaded.size()==9 and not duplicates and resident_ids.size()==actual_expected,"same resident IDs seed the real nine-page handoff without duplicates")
 g.external_action_age=0.
 for i in 12:await process_frame
 g.open_transit("metro:"+str(start.id))
 if g.mode!="station" or not is_instance_valid(g.separated):printerr("REAL METRO ENTRY FAILED");quit(1);return
 var station=g.separated
 var s=g.strategy.state
 var initial_time:float=s.time
 var stock:Dictionary={}
 for key in s.territories:stock[key]=s.territories[key].stock
 s.accumulator=s.tick_interval-.125
 s.logistics.prepared_supply={}
 g._process(.5)
 check(is_equal_approx(s.time,initial_time+.5) and s.accumulator>=s.tick_interval,"metro keeps world time; does not consume an unready economy tick")
 check(s.logistics.batch_jobs.tasks.has("supply") and s.logistics.prepared_supply.is_empty(),"cold road search targets worker, not a synchronous fallback")
 check(s.territories.keys().all(func(k):return stock[k]==s.territories[k].stock),"stock mutation has not been applied ahead of the exact result")
 var sentinel:float=station.phase
 var wait_deadline:=Time.get_ticks_msec()+15000
 while s.accumulator>=s.tick_interval and Time.get_ticks_msec()<wait_deadline:
  await process_frame
 check(s.accumulator<s.tick_interval and s.time>initial_time,"due economy tick drains and does not lose elapsed time")
 check(s.territories.keys().any(func(k):return stock[k]!=s.territories[k].stock),"ready worker result actually feeds campaign stock")
 check(is_same(s.logistics.prepared_supply.get("roads",{}),s.logistics.roads),"exact immutable topology used at commit")
 check(station.phase>sentinel and station.current_stop.id==start.id,"live rail timetable advances at original stop while data is prepared")
 var next_supply:Array=s.logistics.supply_queries(s)
 if next_supply==s.logistics.prepared_supply.get("queries",[]):
  check(s.logistics.supply_ready(s) and not s.logistics.batch_jobs.tasks.has("supply"),"identical reachability can be reused without skipping the stock tick")
 # An old snapshot must never be accepted for a changed ownership/policy.
 # Use live strategy state, not synthetic routes or an empty graph.
 var key:String=""
 for z in s.territories:
  if z!="frontier" and s.territories[z].owner=="beaver":key=z;break
 if not key.is_empty():
  s.territories[key].owner="spacex"
  check(s.logistics.supply_queries(s)!=next_supply and not s.logistics.supply_ready(s),"changed border invalidates exact prepared result")
  check(s.logistics.batch_jobs.tasks.has("supply"),"new reachability requested without blocking")
 print("WORLD_METRO_ECONOMY ",passed,"/",checked," world=",s.time," station_phase=",station.phase," worker=",s.logistics.batch_jobs.stats())
 g.queue_free();await process_frame
 quit(0 if passed==checked else 1)
