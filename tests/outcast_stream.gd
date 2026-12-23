extends SceneTree
## --fixed-fps 30 --script tests/outcast_stream.gd -- --district-world --seed=42 start|mid|return|capture
## --large-district-test --seed=42 mid edge: precinct outside the local radius, control point inside.
## Move the observer only. No units, tickets, casualties or outcomes are injected.
const Game=preload("res://scripts/game.gd")
const Outcasts=preload("res://scripts/strategy/outcasts.gd")
const W=preload("res://scripts/strategy/war_balance.gd")
var game
var checks:=0
var errors:=0
var samples:Array[int]=[]
var seen:={}
var active_ids:={}
var contact:=false
var damage:=false
var in_view:=false
var duplicate:=false
var peak:=0
var batch:=0
var chunks:=0
var previous:={}
var magic:={}
var magic_max:=0.
var edited_live:=false
var live_step:=0.
var ring_ok:=true
var steps:={}
var reserve_max:=0.
var clock_max:=0.
var speed_ok:=true
var reentry:={}
var returns:={}
var head_woke:=false
var tails:={}
var arrivals:={}

func _initialize():run.call_deferred()
func check(condition:bool,label:String):
 checks+=1
 if not condition:
  errors+=1
  print("FAIL ",label)

func visit(point:Vector2):
 game.player.position=point
 game.level.stream_at(point,true)
 game.strategy.update_simulation_locality()
 game.camera.reset_smoothing()
 game.camera.force_update_scroll()

func sample(o,side):
 var current={}
 var spawned=0
 for a in game.combatants:
  if not is_instance_valid(a) or a.dead or a.is_queued_for_deletion() or a.operation_id!=o.id:continue
  var id=a.strategic_id
  if current.has(id) or game.strategy.soldiers.get(id)!=a:duplicate=true
  current[id]=a.get_instance_id()
  if active_ids.get(id)==current[id]:
   var shift=previous[id].distance_to(a.position)
   if magic.get(id,false):magic_max=maxf(magic_max,shift)
   else:
    if shift>35:print("large_step ",id," ",shift," state=",a.state)
    live_step=maxf(live_step,shift)
  else:
   if reentry.has(id):returns[id]=true
   if tails.has(id):arrivals[id]=true
   ring_ok=ring_ok and game.level.loaded.has(Vector2i(a.position/800))
  previous[id]=a.position
  magic[id]=a.mist!=null and (a.mist.hidden() or a.mist.phasing())
  if active_ids.get(id)!=current[id]:spawned+=1
  if side.enrolled.has(id) and a.is_visible_in_tree():
   if not seen.has(id):print("body ",id," at ",a.position," chunk=",Vector2i(a.position/800)," state=",a.state)
   seen[id]=true
   var v=a.combat_target
   if is_instance_valid(v) and v!=game.player and v.operation_id==o.id and v.faction!=a.faction:contact=true
   in_view=in_view or game.visible_actor(a.position)
 active_ids=current
 peak=maxi(peak,current.size())
 batch=maxi(batch,spawned)
 chunks=maxi(chunks,game.level.loaded.size())

func run():
 seed(42)
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game)
 await process_frame
 game.resume();game.sound.muted=true;game.set_immortal(true)
 var args=OS.get_cmdline_user_args()
 var mode="capture" if "capture" in args else "return" if "return" in args else "mid" if "mid" in args else "start"
 var rt=game.strategy
 var s=rt.state
 var spawn=game.player.position
 var f=s.territories.frontier
 s.tick_interval=1e6 # isolate first raid from economy and diplomacy
 s.time=f.next_raid
 if mode=="capture":s.rng.seed=32 # choose a strong real camp BEFORE it sends the order
 Outcasts.advance_frontier(s)
 var o={}
 for h in s.operations.values():
  if h.source=="frontier":o=h;break
 if o.is_empty():print("FAIL no frontier operation");quit(1);return
 var t=s.territories[o.target]
 var original=t.owner
 var edge="edge" in args
 var where=t.control+(Vector2.ZERO if mode=="capture" else Vector2(800,0))
 if edge:where=t.control+Vector2(1370,885)
 print(mode," Gen",game.level.model.generation," ",o.id," ",o.target," ",o.soldiers.size()," vs ",t.militia.size()," at ",where)
 var model=game.level.model
 var plan=model.district_plans.get(t.id,{}).duplicate(true)
 var portal=game.building_portals.resolve(game.level,s.civic_sites[o.target].police.id,t.control) if edge else {}
 var step=s.get("siege_step")
 if step is Callable and step.is_valid():
  s.siege_step=func(order,dt):
   var before={}
   var physical={}
   for soldier in order.defenders+order.soldiers:
    if soldier.get("physical",false):physical[soldier.id]=soldier.position
   if edge and order.id==o.id:
    for r in order.defenders+order.soldiers:
     if r.get("physical",false):continue
     if r.has("motion") and not game.strategy.state.simulates_position(r.position) and not reentry.has(r.id):
      reentry[r.id]=r.position;print("off-ring ",r.id," ",r.position," d=",where.distance_to(r.position))
     before[r.id]=portal.approach if r.has("precinct_exit") else r.position
   var began=Time.get_ticks_usec()
   step.call(order,dt)
   samples.append(Time.get_ticks_usec()-began)
   for r in order.defenders+order.soldiers:
    if physical.has(r.id) and r.position!=physical[r.id]:edited_live=true
    if not before.has(r.id):continue
    var d=before[r.id].distance_to(r.position)
    if d<.01:continue
    if r.id in reentry and not returns.has(r.id):
     print("rejoin ",r.id," step=",d," to=",r.position," dt=",dt)
     speed_ok=speed_ok and d<=W.UNIT_MOTION[r.kind].sprint*dt+.05
    if r.faction!=original or r.has("motion"):continue
    speed_ok=speed_ok and d<=W.UNIT_MOTION[r.kind].sprint*dt+.05
    steps[r.id]=steps.get(r.id,0)+1
    reserve_max=maxf(reserve_max,d)
    clock_max=maxf(clock_max,dt)
 if mode!="start":
  for j in 450:
   s.advance(.5)
   s.motion.pump(Time.get_ticks_usec()+4000)
   if o.status not in ["Preparing","Traveling"]:break
  if mode!="return":s.advance(1.)
  if edge:check(samples.is_empty() and not o.has("precinct_march"),"no local roads or handoff for a remote assault")
 visit(where)
 if edge:
  print("observe ",where," portal=",portal.approach," approach distance=",where.distance_to(portal.approach))
  check(s.simulates_position(t.control) and not s.simulates_position(portal.approach),"edge observer")
 var initial={}
 var side={}
 var departed=false
 var n=0
 var wake=false
 for i in (9600 if mode=="start" else 5400):
  await physics_frame
  n=i
  if "trace" in args and i%1200==1199:
   print("trace ",i," ",o.status," route=",o.route_index,"/",o.route.size()," actors=",active_ids.keys())
   for r in o.soldiers+o.defenders:
    if not r.get("physical",false):print("virtual ",r.id," at ",r.position," distance=",where.distance_to(r.position)," remaining path=",r.get("walk_path",[]).size())
  if o.get("camp_phase","")=="return":break
  if o.status in ["Preparing","Traveling"]:
   sample(o,{"enrolled":{}})
   if o.has("far_march"):wake=true
   elif wake and not head_woke:
    head_woke=true
    for r in o.soldiers:
     if not r.get("physical",false):tails[r.id]=where.distance_to(r.position)
    print("first wake ",o.route_index,"/",o.route.size()," tails=",tails)
   continue
  if o.status!="Assaulting":break
  var b=s.battles.battles[o.id]
  if side.is_empty():
   side=b.sides[original]
   for r in o.defenders:initial[r.id]=r.hp
   print("enrolled=",initial.keys()," tickets=",side.tickets," door=",s._police_approach(t.id)," loaded=",game.level.loaded.has(Vector2i(s._police_approach(t.id)/800)))
   if mode!="capture" and game.level.model.generation==8:
    check(t.id=="zone-6-4" and side.tickets==4 and initial.has("zone-6-4-449") and initial.has("zone-6-4-452"),"exact four-ticket repro")
    check(not game.level.loaded.has(Vector2i(s._police_approach(t.id)/800)),"precinct outside stream")
  sample(o,side)
  for r in o.defenders:
   if initial.has(r.id) and r.hp<initial[r.id]:damage=true
  if side.dead.size()>0 or b.sides[o.faction].dead.size()>0:damage=true
  if mode=="return" and not departed and seen.size()>=2:
   departed=true
   visit(spawn)
   for k in 100:await physics_frame
   var ghosts=0
   for r in o.soldiers+o.defenders:
    if r.get("physical",false) or is_instance_valid(rt.soldiers.get(r.id)):ghosts+=1
   check(ghosts==0 and o.status=="Assaulting","unloaded without orphan or early finish")
   active_ids.clear()
   visit(where)
 print("end ",o.status," ",t.owner," elapsed frames=",n," peak=",peak," batch=",batch," chunks=",chunks," contact=",contact," damage=",damage," view=",in_view)
 check(not edited_live,"handoff never moves a live body or its record")
 print("max live step/physics frame ",live_step," hidden or phasing max ",magic_max," reserve max ",reserve_max," dt ",clock_max," steps ",steps," out ",reentry.keys()," returns ",returns.keys()," arrivals ",arrivals.keys())
 if edge:
  check(initial.size()==5 and initial.keys().all(func(id):return steps.get(id,0)>0),"five moving records")
  check(speed_ok and reserve_max>0,"walk within strategic sprint budget")
  check(reentry.keys().all(func(id):return returns.has(id)),"every off-ring ID re-entered as a real body")
 if mode=="start" and model.generation==10:
  check(head_woke and tails.size()==5 and arrivals.size()==5,"actual trailing records cross the simulation boundary")
 if model.generation==10:
  check(chunks<=9 and ring_ok,"unchanged stream radius")
  check(t.cells.size()==25 and t.cells.all(func(c):return s.key(c)==t.id and s.territories[s.key(c)].owner==t.owner),"all 25 ownership keys")
  check(model.district_plans.get(t.id,{})==plan,"unchanged site identity")
 if not samples.is_empty():
  samples.sort()
  print("local steps ",samples.size()," p95 us ",samples[floori(.95*samples.size())]," peak us ",samples.back())
 check(not initial.is_empty() and initial.keys().all(func(id):return seen.has(id)),"all initial tickets had visible nodes")
 check(not duplicate and peak>0 and batch<=W.PRESENTATION_SPAWN_CAP,"one body per ID; presentation cap")
 check(contact and damage,"real contact and health change")
 check(departed or mode!="return","left during battle")
 check((o.status in ["Completed","Failed"] or o.get("camp_phase","")=="return") and not t.history.is_empty() and t.history.back().operation==o.id,"natural result")
 check(s.battles.battles.get(o.id,{}).get("status")=="Ended","tickets closed")
 if mode=="capture":
  check(in_view and t.owner=="outcast" and s.has_outcast_occupation(t.id),"camera and ownership")
  var winners=t.militia.map(func(r):return r.id)
  visit(spawn)
  for i in 130:await physics_frame
  check(winners.all(func(id):return not is_instance_valid(rt.soldiers.get(id))),"released winners")
  visit(where)
  for i in 120:await physics_frame
  check(s.has_outcast_occupation(t.id) and winners.size()>0 and t.militia.map(func(r):return r.id)==winners,"persistent occupation and roster")
  if model.generation==10:
   check(t.cells.all(func(c):return s.territories[s.key(c)].owner=="outcast") and model.district_plans[t.id]==plan,"original plan retained across all 25 conquered cells")
 check(s.validate().is_empty(),"state invariant")
 print("OUTCAST STREAM ",mode," ",checks-errors,"/",checks)
 s.siege_step=step
 game.queue_free();await process_frame
 quit(int(errors>0))
