extends RefCounted
## Crime, response and admission policy. No spawning, navigation or UI side
## effects: the local world must confirm incidents and dispatch real units.
const DEFAULT_FACTIONS := ["beaver", "redneck", "spacex", "outcast", "neutral"]
const ENTRY_DENIED := -30
const SERVICES_DENIED := -45
const CAR_SEATS := 4
const MAX_INCIDENTS := 256
const FINE_BY_LEVEL := [0, 40, 110, 240]
const OFFENSES := {
 "trespass": {"points": 1, "standing": 8},
 "theft": {"points": 1, "standing": 10},
 "damage": {"points": 1, "standing": 10},
 "assault": {"points": 1, "standing": 16},
 "murder": {"points": 2, "standing": 25},
 "attack_police": {"points": 1, "standing": 20},
 "metro_discharge": {"points": 1, "standing": 8},
}

var standing: Dictionary = {}
var _cases: Dictionary = {}
var _recent_incidents: Dictionary = {}

func _init() -> void:
 for faction in DEFAULT_FACTIONS:standing[faction] = 0

## Bind the existing strategic reputation dictionary, not a second copy.
## For a new campaign initialize configured factions to zero before binding.
func bind_standing(values: Dictionary) -> void:
 standing = values

func level(faction: String) -> int:
 return int(_cases.get(faction, {}).get("level", 0))

func may_enter(faction: String) -> bool:
 return int(standing.get(faction, 0)) > ENTRY_DENIED

func may_use_services(faction: String) -> bool:
 return int(standing.get(faction, 0)) > SERVICES_DENIED

func record_crime(faction: String, kind: String, confirmed: bool, aggressive: bool = false, incident_id: String = "") -> Dictionary:
 if not confirmed or faction.is_empty() or not standing.has(faction) or not OFFENSES.has(kind):return {}
 # A single projectile may touch more than one shape; only the real
 # confirmed incident should pay once. The caller supplies its stable key.
 var key := faction + ":" + incident_id
 if not incident_id.is_empty() and _recent_incidents.has(key):return {}
 if not incident_id.is_empty():
  if _recent_incidents.size() >= MAX_INCIDENTS:_recent_incidents.erase(_recent_incidents.keys()[0])
  _recent_incidents[key] = true
 var offense: Dictionary = OFFENSES[kind]
 var previous := level(faction)
 var current := mini(3, previous + int(offense.points))
 standing[faction] = maxi(-100, int(standing[faction]) - int(offense.standing))
 var hostile := aggressive or bool(_cases.get(faction, {}).get("aggressive", false))
 var alert:bool=metro_alert(faction)
 _cases[faction] = {"level": current, "aggressive": hostile, "offense": kind}
 if alert:_cases[faction]["metro_alert"]=true
 return {"faction": faction, "previous_level": previous, "level": current,
  "standing": standing[faction], "aggressive": hostile, "offense": kind}

func metro_alert(faction:String)->bool:
 return bool(_cases.get(faction,{}).get("metro_alert",false))

func flag_metro_alert(faction:String)->bool:
 if level(faction)==0 or metro_alert(faction):return false
 _cases[faction]["metro_alert"]=true
 return true

## already_deployed counts actual dispatched units for this case. A nearby
## patrol is used before the station sends a level-one squad of up to three.
func response(faction: String, patrol_available: bool, reserve: int, already_deployed: int = 0) -> Dictionary:
 var grade := level(faction)
 var spare := maxi(0, reserve)
 var active := maxi(0, already_deployed)
 var plan := {"level": grade, "origin": "none", "units": 0, "cars": 0}
 if grade == 1 and active == 0:
  if patrol_available:
   plan.origin = "nearby_patrol";plan.units = 1
  elif spare > 0:
   plan.origin = "police_station";plan.units = mini(3, spare);plan.cars = 1
 elif grade == 2:
  var seats := mini(spare, maxi(0, 2 * CAR_SEATS - active))
  var cars := floori(float(seats) / CAR_SEATS)
  if cars > 0:
   plan.origin = "police_station";plan.units = cars * CAR_SEATS;plan.cars = cars
 elif grade == 3 and spare > 0:
  plan.origin = "garrison";plan.units = spare
 return plan

## Invasion reinforcements have one station and a wave-size cap, including
## soldiers already sent against that wave. reserve is the remaining roster.
func invasion_defenders(wave_size: int, reserve: int, already_deployed: int = 0) -> int:
 return mini(maxi(0, reserve), maxi(0, wave_size - maxi(0, already_deployed)))

func encounter(faction: String, aggressive_now: bool = false) -> Dictionary:
 var grade := level(faction)
 if grade == 0:return {"kind": "none"}
 if aggressive_now:_cases[faction].aggressive = true
 if bool(_cases[faction].aggressive):return {"kind": "combat", "level": grade}
 return {"kind": "dialogue", "level": grade, "fine": FINE_BY_LEVEL[grade],
  "options": ["fine", "flee", "jail"]}

## The caller debits cost and performs jail/escape transitions only on ok.
## Paying or serving clears the warrant, not the underlying reputation.
func resolve(faction: String, choice: String, wallet: int = 0) -> Dictionary:
 var menu := encounter(faction)
 if not menu.has("options") or choice not in menu.options:return {"ok": false, "reason": "unavailable"}
 if choice == "fine" and wallet < int(menu.fine):return {"ok": false, "reason": "insufficient_funds"}
 if choice != "flee":_cases.erase(faction)
 return {"ok": true, "choice": choice, "cost": int(menu.fine) if choice == "fine" else 0}

func on_death() -> void:
 _cases.clear()
 _recent_incidents.clear()

## Eligibility callbacks receive the candidate, including its province.
## No unsafe fallback: an empty result means no valid hospital is available.
func hospital(origin: Vector2, sites: Array, service_allowed: Callable, at_war: Callable) -> Dictionary:
 if not origin.is_finite() or not service_allowed.is_valid() or not at_war.is_valid():return {}
 var nearest: Dictionary = {}
 var distance := INF
 for site in sites:
  if not site is Dictionary or site.get("kind", "") != "hospital":continue
  if str(site.get("id", "")).is_empty() or str(site.get("province", "")).is_empty():continue
  var faction := str(site.get("faction", ""))
  var position: Variant = site.get("position", site.get("approach", Vector2.INF))
  if faction.is_empty() or not position is Vector2 or not position.is_finite():continue
  if not may_enter(faction) or not may_use_services(faction):continue
  if not bool(service_allowed.call(site)) or bool(at_war.call(site)):continue
  var candidate := origin.distance_squared_to(position)
  if candidate < distance or (is_equal_approx(candidate, distance) and str(site.id) < str(nearest.get("id", ""))):
   nearest = site
   distance = candidate
 return nearest.duplicate(true)

## Only warrants are persisted here. Standing already lives in world_state.
func snapshot() -> Dictionary:
 return {"cases": _cases.duplicate(true)}

func restore(data: Dictionary) -> void:
 on_death()
 var source: Variant = data.get("cases", {})
 if not source is Dictionary:return
 for faction in source:
  if not faction is String or not standing.has(faction):continue
  var row: Variant = source[faction]
  if not row is Dictionary or not row.get("level", 0) is int:continue
  var grade := clampi(row.level, 0, 3)
  if grade == 0:continue
  _cases[faction] = {"level": grade, "aggressive": row.get("aggressive", false) == true,
   "offense": str(row.get("offense", ""))}
  if row.get("metro_alert",false)==true:_cases[faction]["metro_alert"]=true
