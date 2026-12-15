extends RefCounted
## Pure, bounded kitchen state: grams, millilitres, Celsius and simulated seconds.
## Controls move/aim physical props; this model owns what actually happens to food.
const AMBIENT := 21.0
const STEP := 0.125
const EPS := 0.0001
const MAX_BATCHES := 96
# density (g/mL), heat capacity (J/g·C), room for tool-specific processing.
const INGREDIENTS := {
 "water": {"density":1.0, "cp":4.18, "kind":"liquid"},
 "milk": {"density":1.03, "cp":3.92, "kind":"liquid", "cold":5.0},
 "egg": {"density":1.03, "cp":3.35, "kind":"liquid", "cold":5.0, "sets":63.0},
 "flour": {"density":0.55, "cp":1.58, "kind":"powder", "sets":65.0, "rate":0.035},
 "sugar": {"density":0.84, "cp":1.25, "kind":"powder"},
 "salt": {"density":1.22, "cp":0.86, "kind":"powder"},
 "oil": {"density":0.92, "cp":1.98, "kind":"liquid"},
 "butter": {"density":0.91, "cp":2.05, "kind":"fat", "cold":5.0, "melts":34.0},
 "chicken": {"density":1.06, "cp":3.24, "kind":"solid", "cold":5.0, "sets":61.0, "rate":0.010, "foam":0.005},
 "potato": {"density":1.08, "cp":3.58, "kind":"solid", "sets":69.0, "rate":0.009},
 "carrot": {"density":1.02, "cp":3.72, "kind":"solid", "sets":68.0, "rate":0.011},
 "onion": {"density":0.96, "cp":3.76, "kind":"solid", "sets":62.0, "rate":0.014},
 "vermicelli": {"density":0.62, "cp":1.80, "kind":"solid", "sets":72.0, "rate":0.025},
 "pepper": {"density":0.52, "cp":1.32, "kind":"powder"},
 "bay": {"density":0.22, "cp":1.40, "kind":"solid"},
 "greens": {"density":0.32, "cp":3.30, "kind":"solid", "cold":5.0},
}
# capacity mL, dry mass g, cp J/g·C, cooling exposure W/C.
const VESSEL_TYPES := {
 "bowl": [1300.0, 340.0, 0.84, 3.8],
 "small_bowl": [650.0, 210.0, 0.84, 2.8],
 "large_bowl": [2400.0, 460.0, 0.84, 4.5],
 "pan": [1050.0, 620.0, 0.53, 5.2],
 "pot": [3600.0, 710.0, 0.51, 4.5],
 "plate": [420.0, 310.0, 0.84, 5.7],
 "soup_bowl": [520.0, 290.0, 0.84, 3.6],
 "cup": [500.0, 135.0, 0.92, 3.0],
 "ladle": [95.0, 82.0, 0.49, 1.8],
 "board": [2400.0, 470.0, 1.45, 4.4],
 "cutting_board": [2400.0, 470.0, 1.45, 4.4],
 "knife": [2.0, 70.0, 0.49, 0.8],
 "spatula": [4.0, 48.0, 0.65, 0.8],
 "whisk": [6.0, 67.0, 0.49, 0.8],
 "spoon": [15.0, 30.0, 0.49, 0.8],
 "bottle": [1000.0, 90.0, 1.25, 2.5],
}
var vessels: Dictionary = {}
var spilled_grams := 0.0
var evaporated_grams := 0.0
var _accumulator := 0.0
var elapsed := 0.0
var room_snapshot: Dictionary = {}
var last_dose_id := 0

func new_dose() -> int:
 last_dose_id += 1
 return last_dose_id

func _init() -> void:
 for id: String in VESSEL_TYPES:
  register_vessel(id, id)

func register_vessel(id: String, kind: String) -> bool:
 if vessels.has(id) or not VESSEL_TYPES.has(kind): return false
 var spec: Array = VESSEL_TYPES[kind]
 vessels[id] = {"kind":kind, "capacity":spec[0], "dry_mass":spec[1], "cp":spec[2], "cool":spec[3],
  "temp":AMBIENT, "parts":[], "pancakes":[], "mix":0.0, "rest":0.0, "flame":0.0,
  "foam":0.0, "dirty":0.0, "boiling":0.0, "steam":0.0, "smoke":0.0,
  "sizzle":0.0, "tare":0.0, "covered":false}
 return true

static func density(ingredient: String) -> float:
 return float(INGREDIENTS.get(ingredient, {}).get("density", 0.0))

func mass(id: String) -> float:
 if not vessels.has(id):return 0.0
 return _mass(vessels[id])

func volume(id: String) -> float:
 if not vessels.has(id):return 0.0
 return _volume(vessels[id])

func contents(id: String) -> Dictionary:
 var all: Dictionary = {}
 if not vessels.has(id):return all
 for p: Dictionary in vessels[id].parts:
  _record(all, p.ingredient, p.grams)
 for pancake: Dictionary in vessels[id].pancakes:
  for p: Dictionary in pancake.parts:_record(all, p.ingredient, p.grams)
 return all

func _record(target: Dictionary, ingredient: String, grams: float) -> void:
 target[ingredient] = float(target.get(ingredient, 0.0)) + grams

func _mass(v: Dictionary) -> float:
 var total := 0.0
 for p: Dictionary in v.parts:total += float(p.grams)
 for p: Dictionary in v.pancakes:total += float(p.grams)
 return total

func _volume(v: Dictionary) -> float:
 var total := 0.0
 for p: Dictionary in v.parts:total += float(p.grams) / density(p.ingredient)
 for p: Dictionary in v.pancakes:total += float(p.ml)
 return total

func _part(ingredient: String, grams: float, temp: float) -> Dictionary:
 var p := {"ingredient":ingredient, "grams":grams, "temp":temp, "cook":0.0, "burn":0.0,
  "cut":0.0, "washed":false, "peeled":false, "melt":1.0 if ingredient != "butter" else 0.0,
  "stock":0.0, "shape_cm":Vector3.ZERO}
 _measure_piece(p, .94)
 return p

func _measure_piece(p: Dictionary, aspect: float) -> void:
 if INGREDIENTS[p.ingredient].kind != "solid":return
 var linear_cm := pow(maxf(float(p.grams) / density(p.ingredient),.01), 1.0 / 3.0)
 var ratio := clampf(aspect,.6,1.55)
 p.shape_cm = Vector3(linear_cm*ratio, linear_cm/ratio, linear_cm)

func _batch(v: Dictionary, p: Dictionary) -> bool:
 if INGREDIENTS[p.ingredient].kind != "solid":
  for other: Dictionary in v.parts:
   # Blend near-identical fluid material only; each solid piece retains identity.
   if other.ingredient == p.ingredient and absf(float(other.temp) - float(p.temp)) < 1.0 \
    and absf(float(other.cook) - float(p.cook)) < .018 and absf(float(other.burn) - float(p.burn)) < .018 \
    and absf(float(other.stock) - float(p.stock)) < .1 and absf(float(other.melt) - float(p.melt)) < .04:
    var ratio := float(p.grams) / (float(p.grams) + float(other.grams))
    other.temp = lerpf(other.temp, p.temp, ratio)
    other.stock = lerpf(other.stock, p.stock,ratio)
    other.grams += p.grams
    return true
 if v.parts.size() >= MAX_BATCHES:return false
 v.parts.append(p)
 return true

func add(id: String, ingredient: String, grams: float, temperature: float = -999.0, dose_id: int = 0, washed:=false) -> float:
 if not vessels.has(id) or not INGREDIENTS.has(ingredient) or not is_finite(grams) or grams <= 0.0:return 0.0
 var v: Dictionary = vessels[id]
 var accepted := minf(grams, maxf(0.0, (float(v.capacity) - _volume(v)) * density(ingredient)))
 if accepted <= EPS:return 0.0
 var initial := float(INGREDIENTS[ingredient].get("cold", AMBIENT)) if temperature == -999.0 else clampf(temperature, 0.0, 290.0)
 if not is_finite(initial):return 0.0
 # Flow frames belong to a continuous physical parcel. Do not spend one of
 # the bounded solid slots per render frame (particularly for vermicelli).
 if dose_id>0 and ingredient=="vermicelli":
  # Group strands into fixed-mass handfuls. Tiny frames append to one pack
  # until its measured mass is reached, independent of the frame rate.
  var remaining:=accepted
  const STRAND_PACK_G:=5.0
  while remaining>EPS:
   var parcel:Dictionary={}
   for i in range(v.parts.size()-1,-1,-1):
    var candidate:Dictionary=v.parts[i]
    if candidate.ingredient==ingredient and candidate.get("dose_id",0)==dose_id and float(candidate.grams)<=STRAND_PACK_G-EPS:
     parcel=candidate
     break
   if parcel.is_empty():
    var portion:=minf(remaining,STRAND_PACK_G)
    var fresh:=_part(ingredient,portion,initial)
    fresh.dose_id=dose_id
    if not _batch(v,fresh):break
    remaining-=portion
   else:
    var portion:=minf(remaining,STRAND_PACK_G-float(parcel.grams))
    parcel.temp=lerpf(float(parcel.temp),initial,portion/(float(parcel.grams)+portion))
    parcel.grams+=portion
    _measure_piece(parcel,.8)
    remaining-=portion
  accepted-=remaining
 else:
  var parcel: Dictionary = {}
  if dose_id>0:
   for candidate: Dictionary in v.parts:
    if candidate.ingredient == ingredient and candidate.get("dose_id",0)==dose_id:
     parcel=candidate
     break
  if not parcel.is_empty():
   parcel.temp=lerpf(float(parcel.temp),initial,accepted/(float(parcel.grams)+accepted))
   parcel.grams+=accepted
  else:
   var fresh:=_part(ingredient,accepted,initial)
   if dose_id>0:fresh.dose_id=dose_id
   if washed:fresh.washed=true
   if not _batch(v,fresh):return 0.0
 if accepted<=EPS:return 0.0
 v.mix *= 1.0 - clampf(accepted / maxf(_mass(v), 1.0), 0.0, 0.6)
 v.rest = 0.0
 return accepted

func fill_water(id: String, ml: float, dose_id:int=0) -> float:
 return add(id, "water", ml, 17.0,dose_id)

func tare(id: String) -> void:
 if vessels.has(id):vessels[id].tare = gross_grams(id)

func gross_grams(id: String) -> float:
 if not vessels.has(id):return 0.0
 return float(vessels[id].dry_mass) + mass(id)

func scale_grams(id: String) -> float:
 if not vessels.has(id):return 0.0
 return gross_grams(id) - float(vessels[id].tare)

func stir(id: String, strength: float = 0.16) -> void:
 if not vessels.has(id) or mass(id) <= EPS or not is_finite(strength):return
 var v: Dictionary = vessels[id]
 v.mix = clampf(float(v.mix) + maxf(strength, 0.0), 0.0, 1.0)

func flame(id: String, power: float) -> void:
 if vessels.has(id) and is_finite(power):vessels[id].flame = clampf(power, 0.0, 1.0)

func cover(id: String, present: bool) -> void:
 if vessels.has(id):vessels[id].covered = present

func skim(id: String, strength: float = 0.35) -> float:
 if not vessels.has(id) or not is_finite(strength):return 0.0
 var v: Dictionary = vessels[id]
 var removed := minf(float(v.foam), maxf(0.0, strength))
 v.foam -= removed
 return removed

func wash(id: String, seconds: float) -> float:
 if not vessels.has(id) or not is_finite(seconds):return 0.0
 var v: Dictionary = vessels[id]
 var removed := minf(float(v.dirty), maxf(0.0, seconds) * .28)
 v.dirty -= removed
 return removed

func prepare(id: String, ingredient: String, operation: String) -> bool:
 if not vessels.has(id):return false
 var found := false
 var old: Array = vessels[id].parts.duplicate()
 for p: Dictionary in old:
  if p.ingredient != ingredient or INGREDIENTS[ingredient].kind != "solid":continue
  match operation:
   "wash":
    p.washed = true
   "peel":
    if p.peeled:continue
    p.peeled = true
    spilled_grams += float(p.grams) * .07
    p.grams *= .93
    _measure_piece(p,.92)
   "chop", "cut":
    if float(p.cut) >= .9:continue
    p.cut = minf(1.0, float(p.cut) + .28)
    if float(p.grams) > 10.0 and vessels[id].parts.size() < MAX_BATCHES:
     var piece := p.duplicate()
     piece.grams = float(p.grams) * .39
     p.grams -= piece.grams
     _measure_piece(p,1.34-float(p.cut)*.4)
     _measure_piece(piece,.72+float(piece.cut)*.11)
     vessels[id].parts.append(piece)
   _:
    continue
  found = true
 return found

func viscosity(id: String) -> float:
 if not vessels.has(id):return 0.0
 var c := contents(id)
 var flour := float(c.get("flour", 0.0))
 if flour <= EPS:return 0.03
 var liquid := float(c.get("milk", 0.0)) + float(c.get("water", 0.0)) + float(c.get("egg", 0.0))
 return clampf(flour / maxf(liquid, 1.0) * (1.08 + minf(float(vessels[id].rest) / 250.0, .30)), .04, 4.0)

func pour_tilt(src: String, dst: String, degrees: float, seconds: float) -> float:
 if not vessels.has(src) or not is_finite(degrees) or not is_finite(seconds):return 0.0
 var gate := 27.0 + minf(viscosity(src) * 15.0, 40.0)
 if absf(degrees) < gate:return 0.0
 var requested := (absf(degrees) - gate) * clampf(seconds, 0.0, 10.0) * 4.8 / (1.0 + viscosity(src))
 return transfer(src, dst, requested) if not dst.is_empty() else drain(src, requested)

func drain(src: String, ml: float) -> float:
 if not vessels.has(src) or not is_finite(ml) or ml <= 0.0:return 0.0
 var v: Dictionary = vessels[src]
 var drinkable := _volume(v)
 for p: Dictionary in v.pancakes:drinkable -= float(p.ml)
 var removed := minf(ml, maxf(0.0, drinkable))
 if removed <= EPS:return 0.0
 var moved := 0.0
 # Liquids can be decanted without dissolving every chunk in the pot.
 for p: Dictionary in v.parts.duplicate():
  if INGREDIENTS[p.ingredient].kind == "solid":continue
  var grams := minf(float(p.grams), (removed-moved) * density(p.ingredient))
  p.grams -= grams
  spilled_grams += grams
  moved += grams / density(p.ingredient)
  if moved + EPS >= removed:break
 for p: Dictionary in v.parts.duplicate():
  if INGREDIENTS[p.ingredient].kind != "solid":continue
  var portion_ml := float(p.grams)/density(p.ingredient)
  if moved + portion_ml > removed + EPS:continue
  moved += portion_ml
  spilled_grams += float(p.grams)
  v.parts.erase(p)
 _compact(v)
 v.dirty = minf(1.0, float(v.dirty) + .1)
 return moved

func transfer_piece(src: String, dst: String, index: int) -> bool:
 if src == dst or not vessels.has(src) or not vessels.has(dst):return false
 var from: Dictionary = vessels[src]
 var to: Dictionary = vessels[dst]
 if index < 0 or index >= from.parts.size():return false
 var piece: Dictionary = from.parts[index]
 if INGREDIENTS[piece.ingredient].kind != "solid":return false
 if _volume(to) + float(piece.grams) / density(piece.ingredient) > float(to.capacity) + EPS:return false
 if not _batch(to,piece):return false
 from.parts.remove_at(index)
 return true

func transfer(src: String, dst: String, ml: float) -> float:
 if src == dst or not vessels.has(src) or not vessels.has(dst) or not is_finite(ml) or ml <= 0.0:return 0.0
 var from: Dictionary = vessels[src]
 var to: Dictionary = vessels[dst]
 var room := maxf(0.0, float(to.capacity) - _volume(to))
 var amount := minf(ml, room)
 if amount <= EPS:return 0.0
 if not from.pancakes.is_empty():
  var pancake: Dictionary = from.pancakes[0]
  if float(pancake.ml) > room or to.pancakes.size() >= 16:return 0.0
  if to.kind == "pan" and not to.pancakes.is_empty():return 0.0
  from.pancakes.pop_front()
  to.pancakes.append(pancake)
  from.dirty = minf(1.0, float(from.dirty) + .13)
  return float(pancake.ml)
 var available := _volume(from)
 if available <= EPS:return 0.0
 amount = minf(amount, available)
 var ratio := amount / available
 if to.kind == "pan" and from.kind != "pan" and viscosity(src) > .1 and float(contents(src).get("flour", 0.0)) > 1.0:
  if not to.pancakes.is_empty():return 0.0
  var pancake := _make_pancake(from, to, ratio, amount, viscosity(src))
  to.pancakes.append(pancake)
  _compact(from)
  return amount
 var moved := 0.0
 var liquid_available := 0.0
 for p: Dictionary in from.parts:
  if INGREDIENTS[p.ingredient].kind != "solid":
   liquid_available += float(p.grams) / density(p.ingredient)
 var solid_budget := amount if amount + EPS >= available or liquid_available <= EPS else maxf(amount - liquid_available,amount * (available-liquid_available) / available)
 # A scoop may take one recognizable piece, not miniature versions of all pieces.
 var caught_piece := false
 var solids_only := liquid_available < EPS
 if dst=="ladle" and not solids_only:solid_budget=maxf(solid_budget,amount*.48)
 var pool:Array=from.parts.duplicate()
 if dst=="ladle" and not solids_only and amount<available:
  # First select a varied bite of whole pieces. The inventory never
  # chops an oversize chicken piece into the ladle without the knife.
  var kinds:Dictionary={}
  for candidate:Dictionary in pool:
   if INGREDIENTS[candidate.ingredient].kind!="solid":continue
   if not kinds.has(candidate.ingredient) or candidate.grams<kinds[candidate.ingredient].grams:
    kinds[candidate.ingredient]=candidate
  var variety:=kinds.values()
  variety.sort_custom(func(a:Dictionary,b:Dictionary):return float(a.grams)<float(b.grams))
  for candidate:Dictionary in variety:pool.erase(candidate)
  pool=variety+pool
 for p: Dictionary in pool:
  if INGREDIENTS[p.ingredient].kind != "solid":continue
  var piece_ml := float(p.grams) / density(p.ingredient)
  var budget := solid_budget
  if not caught_piece and not solids_only:budget = maxf(budget,amount * .47)
  if moved + piece_ml > minf(amount,budget) + EPS or not _batch(to,p):continue
  moved += piece_ml
  caught_piece = true
  from.parts.erase(p)
 var liquid_ratio := minf(1.0,(amount - moved) / maxf(liquid_available, EPS))
 for p: Dictionary in from.parts:
  if INGREDIENTS[p.ingredient].kind == "solid":continue
  var part := p.duplicate()
  part.grams *= liquid_ratio
  if float(part.grams) <= EPS or not _batch(to, part):continue
  p.grams -= part.grams
  moved += float(part.grams) / density(part.ingredient)
 _compact(from)
 if moved > EPS:
  to.mix = maxf(float(to.mix) * .6, float(from.mix) * .8)
  to.rest = float(from.rest)
  from.dirty = minf(1.0, float(from.dirty) + .06)
 return moved

func _compact(v: Dictionary) -> void:
 for i in range(v.parts.size() - 1, -1, -1):
  if float(v.parts[i].grams) < EPS:v.parts.remove_at(i)

func _make_pancake(from: Dictionary, to: Dictionary, ratio: float, ml: float, thick: float) -> Dictionary:
 var portions: Array = []
 var grams := 0.0
 var heat := 0.0
 for p: Dictionary in from.parts:
  var unit := p.duplicate()
  unit.grams *= ratio
  p.grams -= unit.grams
  portions.append(unit)
  grams += float(unit.grams)
  heat += float(unit.grams) * float(unit.temp)
 var oil := 0.0
 for p: Dictionary in to.parts:
  if p.ingredient in ["oil","butter"]:oil += float(p.grams)
 var p := {"parts":portions, "grams":grams, "ml":ml, "temp":heat / maxf(grams,EPS),
  "cook":[0.0,0.0], "burn":[0.0,0.0], "side":0, "flipped":0,
  "diameter_cm":clampf(sqrt(ml) * 1.32, 2.0, 24.0), "thickness_mm":0.0, "offset":Vector2.ZERO,
  "shape":Vector2.ONE, "viscosity":thick, "mix":from.mix, "rest":from.rest, "oil":oil}
 _update_thickness(p)
 return p

func _update_thickness(p: Dictionary) -> void:
 p.thickness_mm = float(p.ml) * 10.0 / (PI * pow(float(p.diameter_cm) * .5, 2.0))

func spread(id: String, tilt: Vector2, seconds: float = .15) -> bool:
 if not vessels.has(id) or not tilt.is_finite() or not is_finite(seconds) or seconds <= 0.0:return false
 var cakes: Array = vessels[id].pancakes
 if cakes.is_empty():return false
 var p: Dictionary = cakes[0]
 if p.flipped > 0 or float(p.cook[0]) > .64:return false
 var force := minf(tilt.length(),1.0) * minf(seconds,.5) / maxf(.20,float(p.viscosity))
 p.diameter_cm = minf(26.0,float(p.diameter_cm) + force * 3.5)
 p.offset = (Vector2(p.offset) + tilt.limit_length() * force * .045).limit_length(.25)
 p.shape = Vector2(1.0 + absf(p.offset.x),1.0 + absf(p.offset.y))
 _update_thickness(p)
 return true

func flip(id: String) -> bool:
 if not vessels.has(id):return false
 var cakes: Array = vessels[id].pancakes
 if cakes.is_empty():return false
 var p: Dictionary = cakes[0]
 if float(p.cook[p.side]) < .36:return false
 p.side = 1 - int(p.side)
 p.flipped += 1
 return true

func tick(seconds: float) -> void:
 if not is_finite(seconds) or seconds <= 0.0:return
 _accumulator += minf(seconds,8.0)
 while _accumulator >= STEP:
  _accumulator -= STEP
  elapsed += STEP
  for v: Dictionary in vessels.values():
   _advance(v, STEP)

func _advance(v: Dictionary, dt: float) -> void:
 var old_temp := float(v.temp)
 var hot := float(v.flame)
 if hot < EPS and absf(old_temp - AMBIENT) < EPS and v.parts.is_empty() and v.pancakes.is_empty():return
 var capacity := float(v.dry_mass) * float(v.cp)
 var cover_factor := .42 if bool(v.covered) else 1.0
 var input_j := (hot * 1820.0 - float(v.cool) * cover_factor * (old_temp - AMBIENT)) * dt
 var has_liquid := false
 for p: Dictionary in v.parts:
  if p.ingredient in ["water","milk"]:
   has_liquid = true
   break
 var stock_material := 0.0
 for p: Dictionary in v.parts:
  if p.ingredient in ["chicken","carrot","onion"]:
   stock_material += float(p.grams) * (1.0 if p.ingredient=="chicken" else .45)
 var water_ml := 0.0
 var liquid_heat_mass := 0.0
 var liquid_heat_sum := 0.0
 for p: Dictionary in v.parts:
  var prop: Dictionary = INGREDIENTS[p.ingredient]
  var effective_cp := maxf(1.0, float(p.grams) * float(prop.cp))
  var rate := (1.6 + float(v.mix) * .7 + float(p.cut) * .5) * pow(maxf(1.0,float(p.grams)), .60)
  var exchange := minf(0.45 * effective_cp, rate * dt) * (old_temp - float(p.temp))
  p.temp += exchange / effective_cp
  input_j -= exchange
  if p.ingredient in ["water","milk"]:
   water_ml += float(p.grams) / float(prop.density)
   liquid_heat_mass += float(p.grams)
   liquid_heat_sum += float(p.grams) * float(p.temp)
  if prop.has("melts"):
   p.melt = clampf((float(p.temp) - float(prop.melts) + 2.0) * .25, 0.0, 1.0)
  if prop.has("sets"):
   p.cook = minf(2.0, float(p.cook) + dt * clampf((float(p.temp) - float(prop.sets)) / 30.0, 0.0, 1.6) * float(prop.get("rate",.05)) * (1.0 + float(p.cut) * 1.15))
  if prop.has("foam") and has_liquid and float(p.temp) > 42.0 and float(p.cook) < .8:
   v.foam = minf(1.0,float(v.foam) + dt * float(prop.foam) * hot * minf(2.0,float(p.grams) / 80.0))
  if float(p.temp) > 115.0 and prop.kind in ["solid","powder","fat"]:
   p.burn = clampf(float(p.burn) + dt * (float(p.temp) - 115.0) * .00020, 0.0, 1.0)
 var liquid_temp := liquid_heat_sum / maxf(liquid_heat_mass, EPS)
 var boil := (clampf((liquid_temp - 96.0) / 4.0, 0.0, 1.0) if water_ml > EPS else 0.0)
 v.boiling = boil
 v.steam = (clampf((liquid_temp - 65.0) / 35.0, 0.0, 1.0) if water_ml > EPS else 0.0) * cover_factor
 if water_ml > EPS:
  var evaporated := 0.0
  for p: Dictionary in v.parts:
   if p.ingredient != "water":continue
   var concentration := stock_material / maxf(water_ml,1.0)
   var extraction_rate := clampf((float(p.temp) - 48.0) / 52.0,0.0,1.0) * dt * .009
   p.stock = move_toward(float(p.stock),maxf(float(p.stock),clampf(concentration * 2.8,0.0,2.0)),extraction_rate)
   var ms := minf(float(p.grams), dt * cover_factor * clampf((float(p.temp) - 78.0) / 22.0, 0.0, 1.0) * (.02 + boil * (.14 + hot * .28)) * float(p.grams) / maxf(water_ml, 1.0))
   p.grams -= ms
   evaporated += ms
   # Only liquid water's temperature is capped; a dry pan may exceed boiling point.
   p.temp = maxf(0.0, minf(float(p.temp),100.3) - ms * 2260.0 / maxf(1.0,float(p.grams) * 4.18))
  evaporated_grams += evaporated
  if evaporated > 0.0:_compact(v)
 if float(v.mix) > .45 and not v.parts.is_empty():v.rest += dt
 v.smoke = 0.0
 v.sizzle = 0.0
 for p: Dictionary in v.pancakes:
  var is_pan: bool = v.kind == "pan"
  var conductance := maxf(1.0,float(p.grams) * (2.55 if is_pan else 1.1))
  var exchange := (old_temp - float(p.temp)) * dt * (3.0 if is_pan else 0.56)
  p.temp += exchange / conductance
  input_j -= exchange
  if v.kind != "pan":continue
  var side := int(p.side)
  var heat := clampf((old_temp - 82.0) / 88.0, 0.0, 3.0)
  var thickness := clampf(float(p.thickness_mm) / 2.0,.38,4.0)
  var exposure := (1.0 + clampf(float(p.oil) / 8.0, 0.0, .2))
  p.cook[side] = minf(2.0,float(p.cook[side]) + dt * .044 * heat * exposure / thickness)
  if old_temp > 118.0 and float(p.cook[side]) > .92:
   p.burn[side] = minf(1.0,float(p.burn[side]) + dt * .009 * clampf((old_temp - 122.0) / 63.0,0.0,3.0))
  v.sizzle = maxf(float(v.sizzle), heat * (1.0 - .2 * float(p.cook[side])))
  v.smoke = maxf(float(v.smoke),float(p.burn[side]) * heat)
  v.dirty = minf(1.0,float(v.dirty) + dt * float(p.burn[side]) * .019)
 for p: Dictionary in v.parts:
  if p.ingredient in ["oil","butter"] and float(p.temp) > 170.0:
   v.smoke = maxf(float(v.smoke),clampf((float(p.temp) - 170.0) / 55.0,0.0,1.0))
  if float(p.burn) > .05:
   v.smoke = maxf(float(v.smoke),float(p.burn))
   v.dirty = minf(1.0,float(v.dirty) + dt * float(p.burn) * .018)
 v.temp = clampf(old_temp + input_j / capacity, 0.0, 350.0)

func eat(id: String) -> float:
 if not vessels.has(id):return 0.0
 var v:Dictionary=vessels[id]
 if not v.pancakes.is_empty():
  var cake:Dictionary=v.pancakes.pop_back()
  v.dirty=minf(1.0,float(v.dirty)+.12)
  return float(cake.grams)
 var removed:=_mass(v)
 v.parts.clear()
 if removed>EPS:v.dirty=minf(1.0,float(v.dirty)+.22)
 return removed

func quality(id: String) -> Dictionary:
 if not vessels.has(id) or mass(id) <= EPS:return {"score":0,"errors":["empty"],"text":"Там пусто. Даже пробовать нечего."}
 var v: Dictionary = vessels[id]
 var c := contents(id)
 var errors: Array[String] = []
 var broth := 0.0
 for part: Dictionary in v.parts:
  if part.ingredient=="water":broth += float(part.stock) * float(part.grams) / maxf(float(c.get("water",0.0)),1.0)
 var water_mass:=float(c.get("water",0.0))
 var meal_mass:=mass(id)
 var soup_solid:=0.0
 for ingredient:String in ["chicken","potato","carrot","onion","vermicelli"]:
  soup_solid+=float(c.get(ingredient,0.0))
 var soup:=water_mass>=5.0 and water_mass>=meal_mass*.14 and (broth>.02 or soup_solid>=2.0)
 var broth_only:=soup and soup_solid<5.0
 var edible_base:=soup_solid+float(c.get("egg",0.0))
 var mostly_water:=water_mass>=meal_mass*.8 and broth<=.02 and edible_base<maxf(5.0,meal_mass*.035)
 var raw_cereal:=false
 var no_food:=false
 var pancake: bool = not v.pancakes.is_empty()
 var temp_sum := 0.0
 var mass_sum := 0.0
 var cook_min := 2.0
 var scorch := 0.0
 var salt_fraction := float(c.get("salt",0.0)) / maxf(mass(id),EPS)
 if salt_fraction > (0.017 if pancake else 0.019):errors.append("salt")
 if pancake:
  if float(c.get("sugar",0.0)) / maxf(mass(id),EPS) > .105:errors.append("sweet")
  for p: Dictionary in v.pancakes:
   var grams := float(p.grams)
   temp_sum += grams * float(p.temp)
   mass_sum += grams
   scorch = maxf(scorch,maxf(float(p.burn[0]),float(p.burn[1])))
   cook_min = minf(cook_min,minf(float(p.cook[0]),float(p.cook[1])))
   if float(p.mix) < .61 and "lumps" not in errors:errors.append("lumps")
   if (float(p.thickness_mm) > 5.2 or float(p.viscosity) > .95) and "thick" not in errors:errors.append("thick")
  if float(c.get("egg",0.0)) < mass(id) * .04:errors.append("missing_egg")
  if cook_min < .64:errors.append("raw_batter")
 else:
  var unfinished:=PackedStringArray()
  var cooked_flour:=0.0
  for p: Dictionary in v.parts:
   var grams := float(p.grams)
   temp_sum += grams * float(p.temp)
   mass_sum += grams
   scorch = maxf(scorch,float(p.burn))
   var ingredient:=str(p.ingredient)
   var should_cook:=ingredient in ["chicken","egg","vermicelli","potato"] or (soup and ingredient in ["carrot","onion"])
   if should_cook and grams>.08 and float(p.cook)<.64 and ingredient not in unfinished:
    unfinished.append(ingredient)
   if ingredient=="flour":
    if float(p.cook)<.64 and grams>.08:raw_cereal=true
    else:cooked_flour+=grams
  for ingredient:String in unfinished:errors.append("raw_"+ingredient)
  if raw_cereal:errors.append("raw_batter" if float(c.get("egg",0.0))+float(c.get("milk",0.0))+water_mass>3.0 else "raw_flour")
  # A gravy or dumpling experiment can have cooked flour as body, but a
  # pile of heated flour or hot spiced water still isn't a dish.
  if float(c.get("milk",0.0))+float(c.get("egg",0.0))+water_mass>5.0:
   edible_base+=cooked_flour
  no_food=not soup and edible_base<maxf(4.0,meal_mass*.035)
  if soup:
   if broth_only:
    errors.append("broth_only")
   elif mostly_water or soup_solid<water_mass*.065:
    errors.append("thin_soup")
   elif broth<.14 and float(c.get("chicken",0.0))>=4.0:
    errors.append("weak")
   if salt_fraction<.0010:errors.append("bland")
   if float(v.foam)>.43:errors.append("foam")
  elif mostly_water:errors.append("water_only")
  elif no_food and not raw_cereal:
   errors.append("drink_only" if float(c.get("milk",0.0))>meal_mass*.65 else "no_food")
 if scorch > .34:errors.append("burn")
 var average_temp := temp_sum / maxf(mass_sum,EPS)
 # Raw salads and drinks are not penalized merely for being served cold.
 if (soup or pancake) and average_temp < (36.0 if pancake else 44.0):errors.append("cold")
 if average_temp>82.0 and not no_food:errors.append("hot")
 var score := clampi(100 - errors.size() * 12 - (15 if "burn" in errors else 0),0,100)
 if "raw_chicken" in errors:score=mini(score,12)
 if "raw_egg" in errors:score=mini(score,22)
 if "raw_flour" in errors or "raw_batter" in errors:score=mini(score,32)
 if mostly_water:score=mini(score,14)
 elif no_food:score=mini(score,45 if "drink_only" in errors else 29)
 elif broth_only:score=mini(score,44)
 elif "thin_soup" in errors:score=mini(score,57)

 return {"score":score,"errors":errors,"text":_reaction(errors),"temp":average_temp,
  "dish":"pancakes" if pancake else ("soup" if soup else "experiment")}

func _reaction(errors: Array[String]) -> String:
 if "salt" in errors and "burn" in errors and "raw_chicken" not in errors and "raw_egg" not in errors:return "Блядь, горелая солёная хуйня!"
 var remarks: Array[String] = []
 if "salt" in errors:remarks.append("Ебать, я соли насыпал!")
 if "burn" in errors:remarks.append("Пахнет костром. На вкус тоже.")
 if "raw_chicken" in errors:remarks.push_front("Курица сырая. Нахер, это не ем.")
 elif "raw_egg" in errors:remarks.push_front("Яйцо сырое. Ещё бы пожарить.")
 elif "raw_flour" in errors:remarks.push_front("Это сырая мука, не еда.")
 elif "raw_potato" in errors:remarks.append("А картошку сварить я, видимо, забыл.")
 elif "raw_batter" in errors:remarks.push_front("Тесто ещё сырое.")
 elif "raw_vermicelli" in errors:remarks.append("Вермишель хрустит. Она должна?")
 elif "raw_carrot" in errors or "raw_onion" in errors:remarks.append("Овощи так и не размякли.")
 if "weak" in errors:remarks.append("Это суп или вода из-под курицы?")
 if "broth_only" in errors:remarks.append("Один бульон. А курица, картошка и лапша где?")
 if "thin_soup" in errors:remarks.push_front("В тарелке почти один отвар, есть нечего.")
 if "water_only" in errors:remarks.push_front("Это вода, не блюдо.")
 if "drink_only" in errors:remarks.push_front("Напиток. А поесть-то чего?")
 if "no_food" in errors:remarks.push_front("Это не блюдо. Нужна нормальная основа.")
 if "bland" in errors:remarks.append("Пресновато.")
 if "thick" in errors:remarks.append("Толстовато, мог бы растечься тоньше.")
 if "lumps" in errors:remarks.append("В тесте остались комки.")
 if "sweet" in errors:remarks.append("Сахар со вкусом блинчика.")
 if "missing_egg" in errors:remarks.append("Кажется, яйцо я не разбил.")
 if "foam" in errors:remarks.append("Пену можно было снять.")
 if "cold" in errors:remarks.append("И уже остыло.")
 if "hot" in errors:remarks.append("Сука, язык обжёг!")
 if remarks.is_empty():return "Хуясе, а я умею готовить!"
 return " ".join(remarks.slice(0,3))

func save_snapshot() -> Dictionary:
 return {"schema":1,"vessels":vessels.duplicate(true),"room":room_snapshot.duplicate(true),
  "elapsed":elapsed,"spilled":spilled_grams,"evaporated":evaporated_grams,"dose":last_dose_id}

func restore_save(snapshot:Dictionary)->void:
 if snapshot.get("schema")!=1:return
 var incoming:Variant=snapshot.get("vessels",{})
 if incoming is Dictionary:
  for id:String in vessels.keys():
   var row:Variant=incoming.get(id)
   if not row is Dictionary or not row.get("parts") is Array or not row.get("pancakes") is Array:continue
   if row.parts.size()>MAX_BATCHES or row.pancakes.size()>16:continue
   for key:String in vessels[id].keys():
    if row.has(key):vessels[id][key]=row[key]
 var shell:Variant=snapshot.get("room",{})
 if shell is Dictionary:room_snapshot=shell.duplicate(true)
 elapsed=maxf(0.0,float(snapshot.get("elapsed",0.0)))
 spilled_grams=maxf(0.0,float(snapshot.get("spilled",0.0)))
 evaporated_grams=maxf(0.0,float(snapshot.get("evaporated",0.0)))
 last_dose_id=maxi(0,int(snapshot.get("dose",0)))
