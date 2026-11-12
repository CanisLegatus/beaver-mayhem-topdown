extends RefCounted
# Keep immutable textures alive across streamed chunks to avoid repeated disk/decode stalls.
var textures={}
func warm():
 var names=["tree","logs","crate","ground","forest_ground","field_ground","town_ground","water","shed","bed","table","bar","wardrobe","chair","stove","rocket","roadster"]
 names.append_array(["cybertruck","guard_drone","electric_drone","turret_base","turret_gun","hay","tractor","cart","stump","bush","rock","wheat","corn","fence","timber","flowers","well"])
 for i in range(8):names.append("tree_v3_"+str(i))
 for i in range(4):names.append("roof_v3_"+str(i))
 for type in ["player","lumberjack","engineer","musk"]:
  names.append(type)
  for i in range(6):names.append(type+"_"+str(i))
 for type in ["trump","keeper"]:
  for i in range(3):names.append(type+"_"+str(i))
 for name in names:get_texture(name)
func get_texture(name:String):
 if not textures.has(name):
  var path="res://assets/"+name+".png"
  if ResourceLoader.exists(path):textures[name]=load(path)
 return textures.get(name)
