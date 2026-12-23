extends RefCounted
## Pure, on-demand speaker identity, no world mutation. Pass authoritative stable data, never a scene-local serial.
const VIEWS=["observant","skeptical","pragmatic","traditional","curious"]
const FACTS=["early_shift","mends_own_clothes","keeps_a_journal","shares_meals","knows_tides","collects_tickets","walks_to_work"]
const TIES=["old_neighbour","former_colleague","new_arrival","regular_customer"]
const V4_ROLE={"Resident":"resident","Mechanic":"mechanic","Innkeeper":"innkeeper","Shopkeeper":"shopkeeper"}
const FACTIONS=["beaver","redneck","spacex","outcast","neutral"]

static func _roll(identity:String,salt:String,n:int)->int:
 var h:int=5381
 for b in (identity+"|"+salt).to_utf8_buffer():h=((h*33)+int(b))&0x7fffffff
 return h%n

static func resolve(world_seed:int,record:Dictionary,source:String,place:String,here:String,authored:Dictionary={},generation:int=-1)->Dictionary:
 if source not in ["registry","room_duty","room_local","metro_named","ambient"]:return {}
 var id=str(record.get("id",""))
 if id.is_empty() or id=="trump-unique" or id.begins_with("citizen-extra-") or not record.get("alive",true):return {}
 if source=="ambient" and (not id.begins_with("ambient-") or place not in ["street","metro","interior"]):return {}
 if source=="registry" and (id.begins_with("duty-") or id.begins_with("local-") or id.begins_with("metro.")):return {}
 if source=="room_duty" and (place!="interior" or not id.begins_with("duty-")):return {}
 if source=="room_local" and (place!="interior" or not id.begins_with("local-")):return {}
 if source=="metro_named" and (place!="metro" or not id.begins_with("metro.") or not authored.has(id)):return {}
 var seed_key="%d|%s"%[world_seed,id]
 var raw_role:=str(record.get("occupation",record.get("role","resident")))
 var stable:Dictionary={"id":id,"name":str(record.get("name","")),"faction":str(record.get("faction","neutral")),
 "role":str(V4_ROLE.get(raw_role,raw_role)),"view":VIEWS[_roll(seed_key,"view",VIEWS.size())],
 "personal_fact":FACTS[_roll(seed_key,"fact",FACTS.size())],"relationship":TIES[_roll(seed_key,"ties",TIES.size())],
 "origin_district":str(record.get("home_district","")),"home_cell":str(record.get("home_cell","")),"voice":"","knows":[]}
 for key in ["name","voice","role","view","personal_fact","relationship","origin_district","faction","knows"]:
  if authored.get(id,{}).has(key):stable[key]=authored[id][key]
 if stable.faction not in FACTIONS:stable.faction="neutral"
 stable.place=place;stable.district=here
 return stable

# The emitted ID is always looked up in the authoritative case registry even when the room supplies a thin row.
# Never infer where someone lives from their current street, province owner, or last position.
static func registry(world_seed:int,row:Dictionary,cases,place:String,here:String,authored:Dictionary={},generation:int=-1)->Dictionary:
 var id=str(row.get("id",""))
 if cases==null or not cases.people.has(id):return {}
 var person:Dictionary=cases.people[id]
 var projected=resolve(world_seed,person,"registry",place,here,authored)
 if projected.is_empty():return {}
 if not authored.get(id,{}).has("origin_district") and person.has("home_cell"):
  projected.origin_district=cases.district(person.home_cell)
  var cell:Vector2i=person.home_cell
  projected.origin_key="g%ds%d.d%d.%d"%[generation,world_seed,floori(cell.x/2.0),floori(cell.y/2.0)] if generation>=0 else ""
 return projected
