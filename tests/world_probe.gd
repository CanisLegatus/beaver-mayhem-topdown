extends SceneTree
const Data=preload("res://scripts/world/world_data.gd")
func _initialize():
 for seed_value in [1,42,73421,8675309]:
  var d=Data.new();var t=Time.get_ticks_msec();d.generate(seed_value)
  var biomes={}
  for chunk in d.chunks.values():biomes[chunk.biome]=biomes.get(chunk.biome,0)+1
  print("SEED ",seed_value," biomes=",biomes," generation_ms=",Time.get_ticks_msec()-t," trump=",d.trump," spawn=",d.spawn)
 quit()
