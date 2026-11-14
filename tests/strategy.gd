extends "res://tests/war_state.gd"
# Current provincial/fleet invariants replace the obsolete per-chunk strategy fixture.
func run():
 var s=fresh();var id="zone-0-4";var before=s.factions.beaver.cash
 check(s.build(id,"fort","beaver") and not s.build(id,"fort","beaver"),"construction spends faction resources and prevents duplicate queue")
 step(s,121)
 check(s.level(s.territories[id],"fort")==1 and s.factions.beaver.cash<before,"fort completes on strategic time")
 s.territories[id].buildings.fort.hp=35
 check(s.repair(id,"beaver") and s.territories[id].buildings.fort.hp==100,"damaged fort can be repaired")
 var enemy="zone-0-2"
 s.territories[enemy].militia.clear();s.territories[enemy].garrison=0 # Controlled cleared-HQ hold fixture.
 check(not s.capture(enemy,"beaver",74,true) and s.capture(enemy,"beaver",1,true),"75-second physical hold changes all nine provincial chunks")
 s.ensure_rosters();check(s.validate().is_empty(),"capture preserves province and roster invariants")
 var rep=s.reputation.beaver;s.reward("beaver","once",8);s.reward("beaver","once",8)
 check(s.reputation.beaver==rep+8,"reward IDs prevent reputation farming")
 s.reputation.redneck=50;s.trust.redneck=50;s.reputation.spacex=50;s.trust.spacex=50
 s.agreement("redneck","Alliance");s.agreement("spacex","Alliance");s.agreement("spacex","Trade");s.economic_tick()
 check(s.achievements.has("coalition") and s.has_agreement("spacex","Alliance") and s.has_agreement("spacex","Trade"),"multiple treaty effects and real coalition achievement persist")
 s.aggression("spacex");check(not s.pact("player","spacex"),"attacking breaks remembered diplomacy")
 var original=s.target.id;var destination=""
 for t in s.territories.values():
  if t.owner==s.target.owner and t.id!=s.key(s.target.cell):destination=t.id;break
 check(destination!="" and s.transport(destination),"unique target convoy reserves an existing fleet vehicle")
 step(s,600)
 check(s.target.id==original and s.target.state=="Under Protection" and s.key(s.target.cell)==destination,"same unique Trump is delivered without copies")
 super.run()
