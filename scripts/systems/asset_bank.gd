extends RefCounted
# Keep immutable textures alive across streamed chunks to avoid repeated disk/decode stalls.
var textures={}
const CAMPUS_REGIONS=[Rect2(74,256,477,195),Rect2(698,107,483,461),Rect2(224,709,180,448),Rect2(743,741,394,391)]
const METROPOLIS_ATLASES:=["city30/metropolis-facades","city30/metropolis-terraces","civilian_beaver","civilian_redneck","civilian_worker","civilian_spacex","civilian_cook","district_outcast/resident","district_frontier/beaver_resident"]
var pending_atlases:Dictionary={}

func warm_metropolis_async()->void:
 for name:String in METROPOLIS_ATLASES:
  if textures.has(name) or pending_atlases.has(name):continue
  var path:="res://assets/"+name+".png"
  if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path)==OK:
   pending_atlases[name]=path

func poll_metropolis_textures()->bool:
 for name:String in pending_atlases.keys():
  var path:String=pending_atlases[name]
  var state:=ResourceLoader.load_threaded_get_status(path)
  if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
  if state==ResourceLoader.THREAD_LOAD_LOADED:
   var texture:=ResourceLoader.load_threaded_get(path)
   if texture is Texture2D:textures[name]=texture
  pending_atlases.erase(name)
 return pending_atlases.is_empty()

func warm():
 var names=["terrain_v3","tree","logs","crate","ground","forest_ground","field_ground","town_ground","water","shed","bed","table","bar","wardrobe","chair","stove","rocket","roadster"]
 names.append_array(["cybertruck","guard_drone","electric_drone","turret_base","turret_gun","hay","tractor","cart","stump","bush","rock","wheat","corn","fence","timber","flowers","well"])
 for i in range(8):names.append("tree_v3_"+str(i))
 for i in range(4):names.append("roof_v3_"+str(i))
 for type in ["player","lumberjack","engineer","musk","outcast","outcast_leader"]:
  names.append(type)
  for i in range(6):names.append(type+"_"+str(i))
 for type in ["trump","keeper"]:
  for i in range(3):names.append(type+"_"+str(i))
 names.append_array(["fallen_tree","roots","undergrowth","workbench","sawmill_machine","garden","projectile_log","projectile_axe","projectile_blueprint","turret_shell","fx_fire","fx_impact","fx_muzzle","fx_smoke","fx_jet","floor_wood","floor_stone","floor_workshop","wall_wood","coin","puddle","bridge","window_lamp"])
 for kind in ["resident","worker"]:
  for i in range(3):names.append(kind+"_"+str(i))
 names.append_array(["fx_dodge","fx_mist_trap","fx_mist_blast","fx_blind","fx_rage","projectile_mist","ui/outcast"])
 names.append_array(["road_dirt","road_crossing","npc_cook","npc_farmer"])
 for name in names:get_texture(name)
func get_texture(name:String):
 if not textures.has(name) and name.begins_with("tech_campus_"):
  var index=int(name.trim_prefix("tech_campus_"))
  var atlas=get_texture("spacex-campus-atlas-v1")
  if atlas!=null and index>=0 and index<CAMPUS_REGIONS.size():
   var sprite=AtlasTexture.new();sprite.atlas=atlas;sprite.region=CAMPUS_REGIONS[index];sprite.filter_clip=true
   textures[name]=sprite
 if not textures.has(name):
  var path="res://assets/"+name+".png"
  if ResourceLoader.exists(path):textures[name]=load(path)
 return textures.get(name)
