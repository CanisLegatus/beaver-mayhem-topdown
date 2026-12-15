extends SceneTree
const Law = preload("res://scripts/strategy/civic_law.gd")

var checked := 0
var failures := 0

func check(ok: bool, text: String) -> void:
 checked += 1
 if not ok:
  failures += 1
  printerr("FAIL civic_law: ", text)

func _initialize() -> void:
 var law = Law.new()
 for f in Law.DEFAULT_FACTIONS:
  check(law.standing[f] == 0 and law.level(f) == 0, "starts neutral: " + f)
  check(law.may_enter(f) and law.may_use_services(f), "starts with access: " + f)
 check(law.record_crime("redneck", "assault", false).is_empty(), "unconfirmed shot/contact is not a crime")
 check(law.level("redneck") == 0 and law.standing.redneck == 0, "unconfirmed report mutates nothing")
 check(law.record_crime("unknown", "assault", true).is_empty() and law.record_crime("redneck", "unknown", true).is_empty(), "unknown faction/offense ignored")
 var strategic := {"beaver": 0, "redneck": 0, "spacex": 0}
 law.bind_standing(strategic)
 var incident: Dictionary = law.record_crime("redneck", "trespass", true, false, "crossing-1")
 check(incident.level == 1 and strategic.redneck == -8, "crime updates shared canonical standing but also sets an independent warrant")
 check(law.record_crime("redneck", "trespass", true, false, "crossing-1").is_empty(), "duplicate incident rejected")
 check(law.level("spacex") == 0 and strategic.spacex == 0, "an incident only affects the responsible faction")
 check(law.response("redneck", true, 12).origin == "nearby_patrol", "level one prefers a local patrol officer")
 var plan: Dictionary = law.response("redneck", false, 12)
 check(plan.origin == "police_station" and plan.units == 3 and plan.cars == 1, "level one station supplies a driveable squad of three")
 check(law.response("redneck", false, 2).units == 2, "exhausted roster is not conjured")
 check(law.response("redneck", false, 9, 3).units == 0, "existing squad prevents repeated first dispatch")
 check(law.encounter("redneck").options == ["fine","flee","jail"], "cooperative player offered all three choices")
 check(not law.resolve("redneck", "fine", 20).ok and law.level("redneck") == 1, "insufficient funds cannot close a warrant")
 check(law.resolve("redneck", "flee").ok and law.level("redneck") == 1, "escaping the dialogue leaves the warrant open")
 var receipt: Dictionary = law.resolve("redneck", "fine", 100)
 check(receipt.ok and receipt.cost == 40 and law.level("redneck") == 0 and strategic.redneck == -8, "fine closes warrant but preserves standing")
 law.record_crime("redneck", "trespass", true, false, "crossing-2")
 law.record_crime("redneck", "damage", true)
 plan = law.response("redneck", true, 15)
 check(plan.level == 2 and plan.units == 8 and plan.cars == 2, "level two dispatches two full police vehicles")
 plan = law.response("redneck", true, 7)
 check(plan.units == 4 and plan.cars == 1, "a partial car is not dispatched for a level-two response")
 law.record_crime("redneck", "attack_police", true, true)
 plan = law.response("redneck", true, 13)
 check(plan.level == 3 and plan.origin == "garrison" and plan.units == 13, "level three calls the actual available garrison")
 check(law.encounter("redneck").kind == "combat" and not law.resolve("redneck", "jail").ok, "armed aggression skips dialogue and cannot use its choices")
 law.record_crime("beaver", "theft", true)
 check(law.encounter("beaver", true).kind == "combat" and law.encounter("beaver").kind == "combat", "aggression on contact also disables dialogue")
 law.record_crime("spacex", "theft", true)
 check(law.resolve("spacex", "jail").ok and law.level("spacex") == 0 and strategic.spacex == -10, "jail closes its warrant, retains its relationship penalty")
 check(not law.may_enter("redneck") and law.may_use_services("redneck") == (strategic.redneck > Law.SERVICES_DENIED), "entry and services use standing thresholds")
 for wave in range(0, 10):
  for reserve in range(0, 10):
   for committed in [0, 1, wave, wave + 1]:
    var n: int = law.invasion_defenders(wave, reserve, committed)
    check(n >= 0 and n <= reserve and (n == 0 or n + committed <= wave), "invasion refill is bounded by the remaining wave and roster")
 var save: Dictionary = law.snapshot()
 var restored = Law.new()
 restored.bind_standing(strategic)
 restored.restore(save)
 check(restored.level("redneck") == 3 and restored.encounter("redneck").kind == "combat", "warrant level and aggression survive saves")
 check(strategic.redneck == law.standing.redneck, "warrant restore does not assign reputation")
 restored.restore({"cases": {"beaver": {"level": "broken"}, "spacex": {"level": 99}, "phantom": {"level": 3}}})
 check(restored.level("beaver") == 0 and restored.level("spacex") == 3 and restored.level("phantom") == 0, "malformed and unknown snapshot fields cannot introduce invalid warrants")
 var previous := strategic.duplicate()
 law.on_death()
 check(law.level("beaver") == 0 and law.level("redneck") == 0 and strategic == previous, "all warrants clear on death, reputation/access persist")
 check(not law.may_enter("redneck"), "dying does not cause a barred province to admit the player")
 var sites := [
  {"id":"closed", "kind":"hospital", "province":"quiet", "faction":"beaver", "position":Vector2(1,0), "open":false},
  {"id":"barred", "kind":"hospital", "province":"quiet", "faction":"redneck", "position":Vector2(2,0), "open":true},
  {"id":"battle", "kind":"hospital", "province":"front", "faction":"beaver", "position":Vector2(3,0), "open":true},
  {"id":"admin", "kind":"administration", "province":"quiet", "faction":"beaver", "position":Vector2(4,0), "open":true},
  {"id":"good-long", "kind":"hospital", "province":"quiet", "faction":"beaver", "position":Vector2(10,0), "open":true},
  {"id":"good-near", "kind":"hospital", "province":"quiet", "faction":"beaver", "position":Vector2(6,0), "open":true},
 ]
 var access := func(site):return site.open
 var war := func(site):return site.province == "front"
 var target: Dictionary = law.hospital(Vector2.ZERO, sites, access, war)
 check(target.id == "good-near", "hospital excludes closed, banned, combat and wrong-building sites, then chooses nearest")
 check(law.hospital(Vector2.ZERO, sites.slice(0,4), access, war).is_empty(), "no eligible site cannot teleport to an unsafe one")
 check(law.hospital(Vector2.ZERO, sites, Callable(), war).is_empty(), "required eligibility callback cannot be bypassed")
 check(law.hospital(Vector2.INF, sites, access, war).is_empty(), "invalid origin cannot produce a respawn")
 print("Civic law: %d checks, %d failures." % [checked, failures])
 quit(1 if failures else 0)
