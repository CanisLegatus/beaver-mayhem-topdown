extends RefCounted
## Original district identity. Occupation is a state/visual layer, not a recipe.
## Each recipe has a different land-use mix and network priority, in percentages.
const RAW={
 "redneck":[
  ["timber_centre","centre",.72,18,"plaza,market,shop,civil_admin","suburb"],
  ["pine_suburb","suburb",.56,14,"cottage,garden,shop,metro","centre"],
  ["timber_yard","industry",.29,24,"sawmill,warehouse,loading_yard","woodland"],
  ["canal_wharf","waterworks",.34,16,"wharf,workshop,storage,walk","water"],
  ["forest_edge","woodland",.15,9,"managed_forest,lodge,lookout","industry"],
  ["crossroads","exchange",.63,23,"market,tavern,bus,shop","arterial"],
  ["farm_terraces","food",.25,10,"farmhouse,field,silo","suburb"],
  ["hill_hamlet","hamlet",.24,11,"cottage,well,orchard","woodland"],
  ["civic_green","civic",.48,15,"police,civil_admin,green","centre"],
  ["repair_lane","works",.38,19,"workshop,repair_yard,warehouse","arterial"],
 ],
 "beaver":[
  ["dam_town","centre",.66,13,"lodge,plaza,shop,sawmill","waterworks"],
  ["reed_clinic","civic",.43,12,"hospital,lodge,metro,garden","arterial"],
  ["levee_row","suburb",.52,14,"lodge,bunkhouse,garden,shop","centre"],
  ["beamed_mill","industry",.34,17,"sawmill,timber_drying,barn","woodland"],
  ["lock_bend","waterworks",.28,10,"lock,pump_house,levee,walk","water"],
  ["floodplain_farm","food",.24,8,"reeds,pond,farmhouse,barn","water"],
  ["river_market","exchange",.60,14,"market,shop,wharf,tavern","centre"],
  ["forest_rings","woodland",.17,8,"lodge,managed_forest,trail","industry"],
  ["bunkhouse_lane","workers",.57,11,"bunkhouse,lodge,shop,courtyard","industry"],
  ["watch_marsh","frontier",.18,10,"lookout,police,trail,levee","border"],
 ],
 "spacex":[
  ["orbital_exchange","centre",.75,24,"sx_lab,plaza,shop,metro","suburb"],
  ["crew_commons","suburb",.56,16,"housing,garden,shop,bus","centre"],
  ["engine_hangars","industry",.27,27,"sx_hangar,loading_yard,warehouse","arterial"],
  ["research_campus","research",.43,18,"sx_lab,testing_pad,courtyard","industry"],
  ["cargo_interchange","exchange",.51,28,"cargo,bus,customs,warehouse","arterial"],
  ["solar_field","utility",.12,11,"solar_field,sx_lab,substation","industry"],
  ["safety_ring","frontier",.19,19,"police,lookout,buffer","border"],
  ["water_recovery","waterworks",.32,12,"pump_house,garden,sx_lab","water"],
  ["medical_campus","civic",.41,18,"hospital,civil_admin,garden","suburb"],
  ["tooling_service","works",.41,22,"workshop,sx_hangar,shop","industry"],
 ],
 "neutral":[
  ["frontier_hamlet","hamlet",.20,7,"izba,well,tavern,orchard","frontier"],
  ["frontier_trade","exchange",.30,10,"shop,market,shed,well","frontier"],
 ],
}
static func get_profile(faction:String,id:String)->Dictionary:
 for row:Array in RAW.get(faction,[]):
  if row[0]!=id:continue
  return {"id":row[0],"faction":faction,"role":row[1],"density_target":row[2],
   "roads_percent":row[3],"parcel_uses":str(row[4]).split(","),"requires":row[5]}
 return {}
