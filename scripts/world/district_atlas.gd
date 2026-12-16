extends RefCounted
## Pure role assignment preceding the road graph. A province has at most one
## planned district, so rare types do not inflate the number of settlements.
const Profiles=preload("res://scripts/world/district_profiles.gd")
const FACTIONS=["redneck","beaver","spacex"]
const DIRS=[Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const WIDTH={
 "centre":88.,"suburb":68.,"industry":108.,"waterworks":52.,"woodland":48.,
 "exchange":96.,"food":58.,"hamlet":56.,"civic":82.,"works":94.,
 "workers":69.,"frontier":60.,"research":78.,"utility":62.,
}
## Anchor use; actual shell kind (if any); canonical footprint; distinctive geometry.
const RECIPES={
 "timber_centre":["plaza","",Vector2(196,134),"square"],
 "pine_suburb":["residential_row","house",Vector2(176,120),"row"],
 "timber_yard":["loading_yard","workshop",Vector2(214,126),"loading"],
 "canal_wharf":["river_berth","",Vector2(150,100),"berth"],
 "forest_edge":["forest_lodge","cabin",Vector2(120,100),"grove"],
 "crossroads":["wayside_tavern","tavern",Vector2(168,120),"crossing"],
 "farm_terraces":["terrace_field","",Vector2(202,116),"terraces"],
 "hill_hamlet":["orchard_square","",Vector2(144,144),"orchard"],
 "civic_green":["green_square","",Vector2(176,148),"green"],
 "repair_lane":["repair_shop","workshop",Vector2(128,120),"repair"],
 "dam_town":["dam_lodge","house",Vector2(168,128),"timber_court"],
 "reed_clinic":["clinic_garden","",Vector2(130,144),"clinic"],
 "levee_row":["levee_houses","house",Vector2(176,112),"levee"],
 "beamed_mill":["timber_drying","workshop",Vector2(216,106),"timber_rack"],
 "lock_bend":["lock_approach","",Vector2(162,94),"lock"],
 "floodplain_farm":["reed_field","",Vector2(180,116),"reeds"],
 "river_market":["riverside_tavern","tavern",Vector2(132,120),"river_market"],
 "forest_rings":["ring_grove","",Vector2(166,152),"rings"],
 "bunkhouse_lane":["workers_court","house",Vector2(208,128),"bunks"],
 "watch_marsh":["watch_cabin","cabin",Vector2(104,96),"watch"],
 "orbital_exchange":["orbital_square","",Vector2(208,138),"orbital"],
 "crew_commons":["crew_housing","house",Vector2(182,126),"crew"],
 "engine_hangars":["hangar_yard","barn",Vector2(220,142),"hangar"],
 "research_campus":["test_pad","workshop",Vector2(148,148),"test_grid"],
 "cargo_interchange":["cargo_staging","barn",Vector2(192,110),"cargo"],
 "solar_field":["solar_rows","",Vector2(168,154),"solar"],
 "safety_ring":["security_buffer","",Vector2(224,102),"buffer"],
 "water_recovery":["recovery_basin","",Vector2(142,128),"recovery"],
 "medical_campus":["campus_garden","",Vector2(184,132),"medical"],
 "tooling_service":["tooling_shop","workshop",Vector2(146,114),"tools"],
 "frontier_hamlet":["orchard_yard","",Vector2(130,114),"hamlet"],
 "frontier_trade":["roadside_market","",Vector2(154,108),"frontier_market"],
}

static func key(p:Vector2i)->String:return "zone-%d-%d"%[p.x,p.y]
static func coord(zone:String)->Vector2i:return Vector2i(int(zone.get_slice("-",1)),int(zone.get_slice("-",2)))

static func adjacent(owners:Dictionary,zone:String)->Array:
 var out=[]
 for d:Vector2i in DIRS:
  var id:=key(coord(zone)+d)
  if owners.has(id):out.append(id)
 return out

static func edge(owners:Dictionary,zone:String)->bool:
 var rows:=adjacent(owners,zone)
 return rows.size()<4 or rows.any(func(n):return owners[n]!=owners[zone])

static func primary(f:String,role:String)->String:
 for row:Array in Profiles.RAW[f]:
  if row[1]==role:return row[0]
 return ""

static func _tie(seed_value:int,zone:String,profile:String)->int:
 return posmod(hash([seed_value,zone,profile,"district-v9"]),10000)

static func _paired(seed_value:int,owners:Dictionary,free:Dictionary,out:Dictionary,f:String,a:String,b:String)->void:
 if a.is_empty() or b.is_empty():return
 var ranked=[]
 for z:String in free:
  for n:String in adjacent(owners,z):
   if not free.has(n):continue
   ranked.append({"a":z,"b":n,"score":_tie(seed_value,z,n+a)})
 if ranked.is_empty():return
 ranked.sort_custom(func(l,r):return l.score<r.score if l.score!=r.score else (l.a+"|"+l.b)<(r.a+"|"+r.b))
 var x:Dictionary=ranked[0]
 for slot in [[x.a,a,x.b],[x.b,b,x.a]]:
  out[slot[0]]=_spec(owners,slot[0],f,slot[1],slot[2],"paired roles across a real cardinal edge")
  free.erase(slot[0])

static func _spec(owners:Dictionary,zone:String,f:String,id:String,neighbor:String,reason:String)->Dictionary:
 var p:=Profiles.get_profile(f,id)
 var range_density:=Vector2(maxf(0.,p.density_target-.085),minf(1.,p.density_target+.085))
 var road_target:float=float(p.roads_percent)/100.
 return {"id":zone,"faction":f,"template_id":id,"role":p.role,"profile":p,"adjacent":adjacent(owners,zone),
  "required_edges":[] if neighbor.is_empty() else [{"to":neighbor,"mode":"road"}],
  "density_range":range_density,"road_fraction_range":Vector2(maxf(.025,road_target-.055),road_target+.055),
  "reason":reason,"street_width":WIDTH[p.role]}

static func _fit(owners:Dictionary,wet:Dictionary,plans:Dictionary,zone:String,p:Dictionary)->Dictionary:
 var rule:String=p.requires
 if rule=="water" and not wet.has(zone):return {}
 if rule=="border" and not edge(owners,zone):return {}
 if rule in ["centre","suburb","industry","woodland","waterworks"]:
  for other:String in adjacent(owners,zone):
   if plans.has(other) and plans[other].role==rule and owners[other]==owners[zone]:
    return {"to":other,"reason":"adjoins its "+rule}
  return {}
 return {"to":"","reason":"next to natural water" if rule=="water" else "frontier or faction boundary" if rule=="border" else "arterial frontage to be checked in bake"}

static func assign(seed_value:int,owners:Dictionary,wet:Dictionary)->Dictionary:
 var plans={}
 var zones:=owners.keys()
 zones.sort()
 for f:String in FACTIONS:
  var free={}
  for z:String in zones:
   if owners[z]==f:free[z]=true
  _paired(seed_value,owners,free,plans,f,primary(f,"centre"),primary(f,"suburb"))
  _paired(seed_value,owners,free,plans,f,primary(f,"industry"),primary(f,"woodland"))
  var once={}
  for plan:Dictionary in plans.values():
   if plan.faction==f:once[plan.template_id]=true
  while not free.is_empty():
   var best:Dictionary={}
   var lowest:=99999999
   for zone:String in free:
    for raw:Array in Profiles.RAW[f]:
     var p:=Profiles.get_profile(f,raw[0])
     var rule:=_fit(owners,wet,plans,zone,p)
     if rule.is_empty():continue
     var fee:=_tie(seed_value,zone,p.id)
     if once.has(p.id):fee+=10000
     if rule.reason=="arterial frontage to be checked in bake":fee+=1200
     if fee<lowest:
      lowest=fee;best={"zone":zone,"id":p.id,"link":rule.to,"why":rule.reason}
   if best.is_empty():break # absence is audited; never assign a false role
   plans[best.zone]=_spec(owners,best.zone,f,best.id,best.link,best.why)
   once[best.id]=true
   free.erase(best.zone)
 return plans

static func wet_zones(model)->Dictionary:
 var wet={}
 if model.river_points.is_empty():return wet
 if model.generation>=10:
  # Weather and boundaries exist before any address or road.
  for zone:String in model.owners:
   if model.flooded(model.topology.bounds(coord(zone)).grow(-40.)):wet[zone]=true
  return wet
 for zone:String in model.bases:
  var root:Vector2=Vector2(model.bases[zone].cell)*800.
  if model.flooded(Rect2(root-Vector2.ONE*760.,Vector2.ONE*2320.)):wet[zone]=true
 return wet
