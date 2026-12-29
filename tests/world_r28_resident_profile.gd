extends SceneTree
# Opt-in host CPU profile. The reference methods below are the R27 algorithms.
const Game=preload("res://scripts/game.gd")
const W=preload("res://scripts/strategy/war_balance.gd")
const CivilianLife=preload("res://scripts/strategy/civilian_life.gd")
var g
var failures:=0
func _initialize():run.call_deferred()

func legacy_position(level,pos:Vector2)->Vector2:
 var cell=Vector2i(pos/800)
 if not level.loaded.has(cell):return pos
 var chunk=level.loaded[cell];var base=Vector2(cell)*800;var raster=Vector2i((pos-base)/40)
 if chunk.reachable.has(raster) and not level.blocked(pos,17):return pos
 var candidates=[]
 for index in chunk.reachable:candidates.append(base+Vector2(index)*40+Vector2(20,20))
 candidates.sort_custom(func(a,b):return a.distance_squared_to(pos)<b.distance_squared_to(pos))
 for point in candidates:
  if not level.blocked(point,17):return point
 return pos

func stats(us:Array)->Array:
 var a=us.duplicate();a.sort()
 return [a[ceili(.5*a.size())-1],a[ceili(.95*a.size())-1],a[ceili(.99*a.size())-1],a[-1]]

func run():
 if "--district-identity-v7" not in OS.get_cmdline_user_args():push_error("Pass -- --district-identity-v7");quit(2);return
 g=Game.new();root.add_child(g)
 var deadline=Time.get_ticks_msec()+120000
 while not is_instance_valid(g.player) and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(g.player) or g.level.model.world_pack==null:push_error("V7 entry did not complete");quit(1);return
 g.resume();g.set_immortal(true);g.sound.muted=true;g.strategy.set_process(false);g.level.set_process(false)
 var level=g.level
 var rt=g.strategy
 var rs=RandomNumberGenerator.new();rs.seed=28030
 var points:Array[Vector2]=[]
 # Real loaded chunk geometry, including obstructed corners, grid bisectors,
 # interiors and boundaries. Use points local to the already resident pages.
 for cell in level.loaded:
  var base=Vector2(cell)*800.
  for i in 64:points.append(base+Vector2(rs.randf_range(0.,799.999),rs.randf_range(0.,799.999)))
  for offset in [Vector2.ZERO,Vector2(400.,400.),Vector2(40.,40.),Vector2(20.,40.),Vector2(799.99,10.),Vector2(10.,799.99)]:
   points.append(base+offset)
 var timings=[[],[]];var off=[[],[]];var sig=[0,0];var changed=0
 for i in points.size():
  var p=points[i]
  var results=[Vector2.ZERO,Vector2.ZERO]
  var cell=Vector2i(p/800.)
  var chunk=level.loaded.get(cell)
  var fallback=not is_instance_valid(chunk) or not chunk.reachable.has(Vector2i((p-Vector2(cell)*800.)/40.)) or level.blocked(p,17.)
  for j in 2:
   var idx=(i+j)%2;var began=Time.get_ticks_usec()
   results[idx]=legacy_position(level,p) if idx==0 else level.civilian_position(p)
   var took=Time.get_ticks_usec()-began
   timings[idx].append(took)
   if fallback:off[idx].append(took)
   sig[idx]=hash([sig[idx],results[idx]])
  if results[0]!=results[1]:
   failures+=1
   if failures<=5:printerr("Resident position differs at ",p,": ",results)
  if p!=results[0]:changed+=1
 print("R28_V7_CIV_POSITION points=",points.size()," moved=",changed," fallbacks=",off[0].size()," all_P50/P95/P99/max_us=",stats(timings[0])," -> ",stats(timings[1])," fallback_only=",stats(off[0])," -> ",stats(off[1])," equality_hash=",sig)
 var data=level.model.investigation
 rt.update_simulation_locality()
 var ids:Array=rt.resident_candidates(data)
 var residents:Array=[]
 for id in ids:
  var p:Dictionary=data.people[id]
  if p.alive and not level.model.civilians.nominal_household(p):residents.append(p)
  if residents.size()>=256:break
 var spawn_times=[[],[]];var spawn_sig=[0,0];var spawned=0
 var occupied=[g.player.position]
 for hours in [10.,475.,945.]:
  rt.state.time=hours
  for i in residents.size():
   var p=residents[i];var first_pass=i%3==0;var results=[Vector2.INF,Vector2.INF]
   for j in 2:
    var idx=(i+j)%2;var began=Time.get_ticks_usec()
    results[idx]=legacy_spawn(rt,p,first_pass,occupied) if idx==0 else rt.resident_spawn(p,first_pass,occupied)
    spawn_times[idx].append(Time.get_ticks_usec()-began)
    spawn_sig[idx]=hash([spawn_sig[idx],results[idx]])
   if results[0]!=results[1]:
    failures+=1
    if failures<=5:printerr("Resident spawn differs for ",p.id," at ",hours,": ",results)
   if results[0].is_finite():spawned+=1
 print("R28_V7_RESIDENT_SPAWN positions=",spawn_times[0].size()," eligible=",spawned," P50/P95/P99/max_us=",stats(spawn_times[0])," -> ",stats(spawn_times[1])," equality_hash=",spawn_sig," failures=",failures)
 g.queue_free();await process_frame;await process_frame;quit(0 if failures==0 else 1)

func legacy_spawn(rt,p,first_pass:bool,occupied:Array)->Vector2:
 var city=rt.game.level.model.civilians
 var service=p.get("service","")!=""
 var ordinary=p.id.begins_with("citizen-")
 var phase=fposmod(rt.state.time+CivilianLife.OPEN+(0 if service else p.get("schedule_offset",0)),CivilianLife.DAY)
 var working=phase>=CivilianLife.OPEN and phase<CivilianLife.CLOSE and city.usable(p.get("workplace",""))
 var seen:float=rt.resident_seen_at.get(p.id,-INF)
 var legacy:bool=is_instance_valid(rt.game.keeper) and p.id==rt.game.keeper.case_id
 if service and not legacy and not city.service_spawn_allowed(p,rt.state,seen):return Vector2.INF
 var indoors:String=city.current_home(p,rt.state)
 if not indoors.is_empty():
  if not city.leave_due(p,indoors,rt.state):return Vector2.INF
  # The discharge is a doorway crossing; it can be seen happening. No random
  # reappearance elsewhere, and an occupied/blocked threshold simply waits.
  var threshold:Vector2=city.door(city.buildings[indoors])
  if not rt.game.level.loaded.has(Vector2i(threshold/800)):return Vector2.INF
  if threshold.distance_squared_to(rt.game.player.position)>W.MID_RADIUS*W.MID_RADIUS:return Vector2.INF
  if rt.game.level.blocked(threshold,18):return Vector2.INF
  for other in occupied:
   if threshold.distance_squared_to(other)<34.0*34.0:return Vector2.INF
  return threshold
 var candidates=[]
 if first_pass or rt.state.time-seen<24.0:candidates.append(p.position)
 if p.get("missing",false) or (not ordinary and not service):
  # Named witnesses keep their authored placement and investigation address.
  candidates.append(p.position)
 elif working and service:
  candidates.append(city.work_point(p))
 elif service or phase<CivilianLife.OPEN or phase>=CivilianLife.DAY-15:
  if city.usable(p.get("home_building","")):candidates.append(city.home_point(p))
 else:
  if working:
   candidates.append(city.door(city.buildings[p.workplace]) if city.citizen_record(p) and city.is_residence(p.workplace) else city.work_point(p))
  var zone=rt.state.key(p.get("home_cell",p.cell))
  if zone!="frontier":
   var tour=rt.state.streets.tour(zone)
   var offset=posmod(p.id.hash(),tour.size())
   for i in range(12):
    var point=tour[(offset+i*7)%tour.size()]
    candidates.append(point+Vector2(posmod(p.id.hash()+31*i,65)-32,posmod(p.id.hash()+17*i,63)-31))
 if not service or not working or first_pass or rt.state.time-seen<24.0:candidates.append(p.position)
 for point in candidates:
  if city.citizen_record(p) and city.is_residence(city.building_at(point).get("id","")):continue
  var cell=Vector2i(point/800)
  if not rt.game.level.loaded.has(cell) or point.distance_squared_to(rt.game.player.position)>W.MID_RADIUS*W.MID_RADIUS:continue
  # Skip visible candidates before testing the more costly geometry fallback.
  if not first_pass and not rt.spawn_concealed(point):continue
  var usable=legacy_position(rt.game.level,point)
  if not rt.game.level.loaded.has(Vector2i(usable/800)) or rt.game.level.blocked(usable,17):continue
  if service and working and not first_pass and rt.state.time-seen>=24.0 and usable.distance_squared_to(point)>40.0*40.0:continue
  if not first_pass and usable!=point and not rt.spawn_concealed(usable):continue
  var clear=true
  for other in occupied:
   if usable.distance_squared_to(other)<34.0*34.0:clear=false;break
  if clear:return usable
 return Vector2.INF

