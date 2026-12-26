extends RefCounted
## Pure fixed-map save codec. The pack, not a save file, owns world geometry.
const LAYOUT := "world30-s60-g12-v1"
const METROPOLIS_LAYOUT := "world30-s60-g12-metropolis-v1"
const METROPOLIS_V2_LAYOUT := "world30-s60-g12-metropolis-v2"
const NEIGHBORHOOD_LAYOUT := "world30-s60-g12-neighborhoods-v3"
const INNER_DISTRICTS_LAYOUT := "world30-s60-g12-inner-districts-v4"
const INNER_THROUGH_STREETS_LAYOUT := "world30-s60-g12-inner-districts-v5"
const INNER_REPLAN_LAYOUT := "world30-s60-g12-inner-districts-v6"
const DISTRICT_IDENTITY_LAYOUT := "world30-s60-g12-district-identity-v7"
const SEED := 60
const GEN := 12
const TERRAIN_KEYS := ["cells","cell","zone","bounds","base","site","control","district","buildable"]
const BUILDING_STATE := ["hp","destroyed","closed","powered"]

# A recursive dictionary patch; arrays are values. Explicit deletion means that
# dead/removed entities or erased fields never silently reappear on restore.
static func changes(base:Dictionary, now:Dictionary)->Dictionary:
 var changed := {}
 var nested := {}
 var removed := []
 for k in base:
  if not now.has(k):removed.append(k)
 for k in now:
  if not base.has(k):changed[k]=now[k]
  elif typeof(base[k])!=typeof(now[k]):changed[k]=now[k]
  elif now[k] is Dictionary:
   # Most resident records are identical: native comparison avoids scripting every field.
   if now[k]==base[k]:continue
   var delta:=changes(base[k],now[k])
   if not delta.is_empty():nested[k]=delta
  elif now[k]!=base[k]:changed[k]=now[k]
 var result := {}
 if not changed.is_empty():result["set"]=changed
 if not nested.is_empty():result["patch"]=nested
 if not removed.is_empty():result["remove"]=removed
 return result

# base must be an unshared freshly decoded baseline, not the live simulation.
static func overlay(base:Dictionary, patch:Dictionary)->bool:
 for key in patch:
  if key not in ["set","patch","remove"]:return false
 var changed:Variant=patch.get("set",{})
 var nested:Variant=patch.get("patch",{})
 var removed:Variant=patch.get("remove",[])
 if not changed is Dictionary or not nested is Dictionary or not removed is Array:return false
 for k in removed:
  if not base.has(k) or changed.has(k) or nested.has(k):return false
  base.erase(k)
 for k in nested:
  if not base.get(k) is Dictionary or not nested[k] is Dictionary or changed.has(k):return false
  if not overlay(base[k],nested[k]):return false
 base.merge(changed,true)
 return true

static func valid_case(data:Dictionary)->bool:
 for k in ["people","clues","journal","events","room_vitals"]:
  if not data.get(k) is Dictionary:return false
 if not data.get("found") is bool:return false
 for group in ["people","clues"]:
  for id in data[group]:
   var row:Variant=data[group][id]
   if not row is Dictionary or row.get("id")!=id or not row.get("position") is Vector2 or not row.get("cell") is Vector2i:return false
 return true

static func territory_state(territories:Dictionary)->Dictionary:
 var result := {}
 for id in territories:
  var live:Dictionary=territories[id]
  var row:Dictionary=live.duplicate()
  for k in TERRAIN_KEYS:row.erase(k)
  result[id]=row.duplicate(true)
 return result

static func hydrate_geo(strategy:Dictionary, terrain:Dictionary)->bool:
 if strategy.has("adjacency") or strategy.has("logistics"):return false
 var rows:Variant=strategy.get("territories")
 if not rows is Dictionary or rows.size()!=terrain.size():return false
 for id in rows:
  if not rows[id] is Dictionary or not terrain.has(id):return false
  for k in TERRAIN_KEYS:
   if rows[id].has(k) or not terrain[id].has(k):return false
   rows[id][k]=terrain[id][k]
 # These placeholders are only for shared legacy validation. restore() keeps
 # the fresh campaign's actual adjacency/graph, never deserializes a second graph.
 strategy["adjacency"]={};strategy["logistics"]={}
 return true

static func building_state(buildings:Dictionary)->Dictionary:
 var result:Dictionary={}
 for id in buildings:
  var row:Dictionary={}
  for k in BUILDING_STATE:
   if buildings[id].has(k):row[k]=buildings[id][k]
  if not row.is_empty():result[id]=row
 return result

static func valid_buildings(data:Variant,registry:Dictionary)->bool:
 if not data is Dictionary:return false
 for id in data:
  if not registry.has(id) or not data[id] is Dictionary:return false
  for k in data[id]:
   if k not in BUILDING_STATE:return false
   var val:Variant=data[id][k]
   if k=="hp":
    if (not val is float and not val is int) or not is_finite(float(val)) or val<0:return false
   elif not val is bool:return false
 return true
