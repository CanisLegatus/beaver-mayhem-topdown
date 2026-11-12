extends SceneTree
const Data=preload("res://scripts/world/world_data.gd")
const State=preload("res://scripts/strategy/world_state.gd")
var failures=0
func check(ok,msg):
 if ok:print("PASS ",msg)
 else:failures+=1;push_error("FAIL "+msg)
func _initialize():call_deferred("run")
func run():
 var started=Time.get_ticks_msec();var errors=[];var wars=0;var captures=0
 for seed_value in range(1,101):
  var d=Data.new();d.generate(seed_value);var s=State.new();s.setup(d)
  for i in range(240):s.advance(50)
  if not s.validate().is_empty():errors.append([seed_value,s.validate()])
  if not d.investigation.validate().is_empty():errors.append([seed_value,"investigation"])
  for t in s.territories.values():
   if not t.history.is_empty():captures+=1
  for o in s.operations.values():
   if o.status in ["Completed","Failed","Assaulting"]:wars+=1
  if not State.valid_payload(s.snapshot()):errors.append([seed_value,"payload schema"])
  var snapshot=s.snapshot();var restored=State.new();restored.restore(snapshot.duplicate(true))
  s.advance(50);restored.advance(50)
  if s.snapshot()!=restored.snapshot():errors.append([seed_value,"deterministic restore"])
 check(errors.is_empty(),"100 full-size seeds preserve world, investigation, economy, routes, unique IDs and deterministic save continuation "+str(errors))
 check(wars>0 and captures>0,"autonomous war creates real battles and persistent territorial outcomes")
 var d=Data.new();d.generate(42);var s=State.new();s.setup(d)
 s.tick_interval=100000
 var target="8,5";var before=s.factions.redneck.cash
 var oid=s.order("redneck",target,6,true)
 check(oid!="" and s.factions.redneck.cash<before,"paid assault reserves finite soldiers and faction resources")
 var o=s.operations[oid];s.advance(50);s.advance(71)
 check(o.status=="Assaulting" and s.territories[target].status=="Contested","A/C: army travels to adjacent territory and opens intervention window")
 o.physical=true;var defenders=o.defenders.size();s.advance(500)
 check(o.defenders.size()==defenders,"physical ownership suspends abstract combat resolution")
 o.soldiers.clear();s.finish(o)
 check(o.status=="Failed" and s.territories[target].owner=="spacex","B: annihilated physical attackers cannot win by abstract resolution")
 s.reputation.spacex=10;s.trust.spacex=15
 check(s.agreement("spacex","Non-Aggression") and not s.hostile("player","spacex"),"D: pact prevents hostility")
 s.aggression("spacex")
 check(not s.pact("player","spacex") and s.trust.spacex==3,"betrayal breaks pact and remembered trust")
 var rep=s.reputation.beaver;s.reward("beaver","once",8);s.reward("beaver","once",8)
 check(s.reputation.beaver==rep+8,"repeated reward ID cannot farm reputation")
 var id="3,12";s.territories[id].queue=[];s.territories[id].buildings={};s.factions.beaver.cash=1000;s.factions.beaver.wood=1000;before=s.factions.beaver.cash
 check(s.build(id,"fort","beaver") and not s.build(id,"fort","beaver"),"E: construction costs resources and rejects duplicate concurrent queue")
 s.advance(50);s.advance(71)
 check(s.level(s.territories[id],"fort")==1 and s.factions.beaver.cash!=before,"fort completes on world time")
 s.territories[id].buildings.fort.hp=35
 check(s.repair(id,"beaver") and s.territories[id].buildings.fort.hp==100,"damaged fort can be repaired")
 var t=s.territories["6,10"]
 check(not s.capture(t.id,"beaver",74,true) and s.capture(t.id,"beaver",1,true) and t.owner=="beaver","physical hold requires configured 75 seconds and changes territory")
 var delivery=State.new();delivery.setup(d);delivery.tick_interval=100000
 var start=delivery.transport_start();var destination=""
 for n in delivery.neighbors(start):
  if delivery.territories[n].owner==delivery.target.owner:destination=n;break
 check(destination!="" and delivery.transport(destination),"F: autonomous unique target transport uses an existing connected road route")
 delivery.advance(100)
 check(delivery.target.state=="Under Protection" and delivery.target.cell==delivery.territories[destination].cell,"F: convoy movement delivers the same unique entity and preserves control")
 var diplomatic=State.new();diplomatic.setup(d)
 diplomatic.reputation.redneck=50;diplomatic.reputation.spacex=50;diplomatic.trust.redneck=50;diplomatic.trust.spacex=50
 diplomatic.agreement("redneck","Alliance");diplomatic.agreement("spacex","Alliance");diplomatic.agreement("spacex","Trade");diplomatic.economic_tick()
 check(diplomatic.achievements.has("coalition") and diplomatic.has_agreement("spacex","Alliance") and diplomatic.has_agreement("spacex","Trade"),"multiple treaty effects persist and a real player coalition grants its achievement")
 var long_state=State.new();long_state.setup(d)
 for i in range(1728):long_state.advance(50)
 check(long_state.validate().is_empty() and long_state.operations.size()<=100 and long_state.news.size()<=160,"24 world hours preserve invariants with bounded operation and news history")
 print("STRATEGY seeds=100 world_hours_per_seed=3.33 wars=",wars," territorial_outcomes=",captures," elapsed_ms=",Time.get_ticks_msec()-started)
 quit(failures)
