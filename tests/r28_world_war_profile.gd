extends SceneTree
# Opt-in CPU probe: prepackaged V7, strategic phase measurements, deterministic
# strategic clock and fixed player locality. Does not benchmark renderer FPS.
const Game=preload("res://scripts/game.gd")
const Search=preload("res://scripts/strategy/road_search.gd")
class Samples extends RefCounted:
 var phases={}
 func record(label:String,started:int)->void:
  var duration:=Time.get_ticks_usec()-started
  if not phases.has(label):phases[label]=[]
  phases[label].append(duration)
 func report()->void:
  for label in phases:
   var values:Array=phases[label]
   values.sort()
   var deciles=[]
   for quantile in [.50,.95,.99,.999,1.0]:
    deciles.append(values[clampi(ceili(values.size()*quantile)-1,0,values.size()-1)])
   print("WAR28_PROFILE ",label," n=",values.size()," p50/p95/p99/p999/max(us)=",deciles," over_16.67/33.33/50=",[
    values.filter(func(v):return v>16667).size(),values.filter(func(v):return v>33333).size(),values.filter(func(v):return v>50000).size()])

func _initialize()->void:_run.call_deferred()

func _run()->void:
 if "--district-identity-v7" not in OS.get_cmdline_user_args():push_error("Pass -- --district-identity-v7");quit(2);return
 var g=Game.new()
 root.add_child(g)
 var deadline:=Time.get_ticks_msec()+120000
 while not is_instance_valid(g.player) and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(g.player):push_error("No V7 entry");quit(1);return
 var rt=g.strategy
 var s=rt.state
 rt.update_simulation_locality()
 var active_province:String=s.key(Vector2i(g.player.position/800))
 var neighbor_ids:Array=s.neighbors(active_province)
 print("WAR28_FIXTURE layout=",g.level.model.world_pack.layout_id," provinces=",s.territories.size()," roads=",s.logistics.points.size(),
  " residents=",g.level.model.investigation.people.size()," local=",s.local_simulation_zones.keys()," player=",g.player.position)
 # If the entrance is not in friendly territory, report/defend its actual
 # surrounding roster rather than moving civilians or inventing a world.
 if active_province!="frontier":
  s.report_attack(active_province,g.player.position,"player")
 if not neighbor_ids.is_empty():
  var t=s.territories[neighbor_ids[0]]
  var op=s.order(t.owner,active_province,4,true)
  print("WAR28_OPENING ",op)
 var samples:=Samples.new()
 s.perf_timings=samples
 var effects:Dictionary={}
 for i in 1200:
  if s.accumulator+.5>=s.tick_interval:
   # Consume exactly the same supply graph, prepared outside measured scene
   # slice as in the worker lane. Calling synchronously here avoids worker
   # scheduling timing becoming part of deterministic state equivalence.
   var queries:Array=s.logistics.supply_queries(s)
   if not is_same(s.logistics.prepared_supply.get("roads",{}),s.logistics.roads) or s.logistics.prepared_supply.get("queries",[])!=queries:
    s.logistics.prepared_supply={"roads":s.logistics.roads,"queries":queries,"supplied":Search.supply_batch(s.logistics.roads,queries)}
  var raid_due:bool=s.time+.5>=s.territories.frontier.get("next_raid",INF)
  var began:=Time.get_ticks_usec()
  s.advance(.5,true)
  if Time.get_ticks_usec()-began>16000 or raid_due:
   print("WAR28_LONG_TICK index=",i," time=",s.time," (us)=",Time.get_ticks_usec()-began," raid_due=",raid_due," operations=",s.operations.size())
  samples.record("whole_strategy_slice",began)
  for o in s.operations.values():effects[o.status]=int(effects.get(o.status,0))+1
  if i%299==0:
   var encoded:=var_to_bytes(s.snapshot())
   print("WAR28_CHECKPOINT ",i," time=",s.time," rng=",s.rng.state," bytes=",encoded.size()," hash=",encoded.hex_encode().sha256_text())
 samples.report()
 var errors:Array=s.validate()
 print("WAR28_INVARIANTS ",errors," statuses=",effects," clock=",s.time," raids=",s.operations.size()," wars=",s.battles.battles.size()," deliveries=",s.deliveries.size()," fleet=",s.fleet.vehicles.size())
 g.queue_free()
 await process_frame
 await process_frame
 quit(0 if errors.is_empty() else 1)
