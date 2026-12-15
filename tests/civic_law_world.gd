extends SceneTree

const World = preload("res://scripts/world/world_data.gd")
const State = preload("res://scripts/strategy/world_state.gd")
var checks := 0
var failures := 0
func check(condition:bool, message:String)->void:
 checks += 1
 if not condition:
  failures += 1
  push_error(message)

func _initialize()->void:
 call_deferred("run")

func run()->void:
 var legacy_world = World.new()
 legacy_world.generate(42)
 var legacy = State.new()
 legacy.setup(legacy_world)
 check(not legacy.civic_enabled, "Legacy model does not get the civic system")
 check(legacy.reputation.redneck == -35 and legacy.reputation.outcast == -75, "Legacy original relations retained")
 var civic_world := World.new()
 civic_world.generate(42)
 civic_world.civic_sites={"test": {"hospital": {"approach": Vector2(100, 100)}}}
 var state = State.new()
 state.setup(civic_world)
 check(state.civic_enabled and not state.civic_dispatch_ready, "Civic map enables domain state but not a phantom dispatcher")
 for faction in ["beaver", "redneck", "spacex", "outcast", "neutral"]:
  check(state.reputation[faction] == 0 and state.trust[faction] == 0, "New civic faction starts neutral: " + faction)
 var zone := ""
 for zone_id in state.territories:
  if state.territories[zone_id].owner == "redneck":
   zone = zone_id
   break
 check(not zone.is_empty() and not legacy.security.allowed(zone) and state.security.allowed(zone), "Neutral civic entry differs from legacy access")
 var p:Vector2 = state.territories[zone].control
 state.reputation.redneck = -31
 state.streets.gunfire(p, "player")
 check(state.civic_law.level("redneck") == 0 and not state.security.hostile_faction("redneck"), "Unconfirmed shots scare, do not criminalize")
 check(state.territories[zone].shot_until > state.time, "Raw shots still make street actors react")
 state.security.player_position = p
 state.security.observe("redneck", "test-guard", p)
 state.security.observe("redneck", "test-guard", p)
 check(state.civic_law.level("redneck") == 1 and state.reputation.redneck == -39, "Observed denied entry is one offense per visit")
 state.record_player_crime(zone, "murder", false, true, "redneck", "test", p)
 check(state.civic_law.level("redneck") == 1, "A hit hook does not count unconfirmed contact")
 state.record_player_crime(zone, "murder", true, true, "redneck", "test", p)
 state.record_player_crime(zone, "murder", true, true, "redneck", "test", p)
 check(state.civic_law.level("redneck") == 3 and state.reputation.redneck == -64, "Confirmed incident affects wanted and standing once")
 check(state.security.hostile_faction("redneck"), "Confirmed attacker still faces live legacy guard response until dispatcher")
 state.civic_dispatch_ready = true
 check(not state.security.hostile_faction("redneck") and not state.hostile("player", "redneck"), "Police, not faction passives, own civic enforcement when dispatcher ready")
 check(state.hostile("redneck", "beaver") == legacy.hostile("redneck", "beaver"), "Faction armies continue fighting one another")
 var restored = State.new()
 restored.setup(civic_world)
 restored.restore(state.snapshot())
 check(restored.civic_law.level("redneck") == 3 and restored.reputation.redneck == -64, "Wanted and standing survive the save/load entry point")
 restored.clear_player_warrants()
 check(restored.civic_law.level("redneck") == 0 and not restored.security.hostile_faction("redneck"), "Death clears wanted and transient aggression")
 check(not restored.security.allowed(zone) and not restored.civic_services_allowed(zone) and restored.reputation.redneck == -64, "Death leaves standing, bars passage and services")
 check_siege(state,legacy,zone)
 print("Civic bridge integration: ", checks, " checks, ", failures, " failures")
 quit(1 if failures else 0)

func prepare_wave(state,zone:String,door:Vector2)->Dictionary:
 var t:Dictionary=state.territories[zone]
 t.militia.clear()
 for i in range(10):t.militia.append(state.soldier(t.owner,"fixture-defense",t.control+Vector2(45*float(i),70)))
 t.militia[0].physical=true
 t.garrison=t.militia.size()
 var attackers:Array=[]
 for i in range(3):attackers.append(state.soldier("beaver","fixture-attack",t.control))
 if door.is_finite():state.civic_sites[zone]={"police":{"approach":door}}
 var source:String=state.neighbors(zone)[0]
 var id:String=state.begin_assault("beaver",source,zone,attackers,t.control,[])
 var operation:Dictionary=state.operations[id]
 operation.erase("vehicle_ids")
 state.advance(0.01)
 return operation

func check_siege(state,legacy,zone:String)->void:
 var t:Dictionary=state.territories[zone]
 var door:Vector2=t.control+Vector2(180,140)
 var operation:Dictionary=prepare_wave(state,zone,door)
 check(operation.status=="Assaulting" and operation.civic_wave_size==3, "Actual assault transition records 3-person attacking wave")
 check(operation.defenders.size()==3 and t.militia.size()==7 and t.garrison==7, "Ten defenders deploy three, keep seven in the real local reserve")
 check(operation.defenders.all(func(r):return r.position==door and not r.physical),"All three hidden defenders leave the police approach")
 check(t.militia[0].position!=door and t.militia[0].physical, "Existing live patrol not relocated")
 var lost:Dictionary=operation.defenders.pop_back()
 state.battles.loss(operation.id,lost.id,t.owner)
 state.advance(0.01)
 check(operation.defenders.size()==3 and t.militia.size()==6, "A casualty is replenished with one real local reserve, not another full wave")
 check(operation.defenders.all(func(r):return r.id!=lost.id),"No dead soldier is recreated")
 var restored = State.new()
 var model:=World.new()
 model.generate(42)
 model.civic_sites=state.civic_sites.duplicate(true)
 restored.setup(model)
 restored.restore(state.snapshot())
 check(restored.operations[operation.id].civic_wave_size==3 and restored.territories[zone].militia.size()==6, "Mid-assault save retains cap and withheld roster")
 operation.soldiers.clear()
 state.finish(operation)
 check(operation.status=="Failed" and t.garrison==9 and t.militia.size()==9,"If defenders hold, survivors rejoin withheld reserves without overwriting them")
 var legacy_op:Dictionary=prepare_wave(legacy,zone,Vector2.INF)
 check(legacy_op.status=="Assaulting" and not legacy_op.has("civic_wave_size") and legacy_op.defenders.size()==10 and legacy.territories[zone].garrison==0,"Previous world continues its legacy all-garrison defense")
