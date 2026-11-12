extends SceneTree
func components(map):
 var seen={};var sizes=[]
 for cell in map:
  if seen.has(cell):continue
  var frontier=[cell];seen[cell]=true;var index=0
  while index<frontier.size():
   var p=frontier[index];index+=1
   for step in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
    var q=p+step
    if map.has(q) and map[q]==map[cell] and not seen.has(q):seen[q]=true;frontier.append(q)
  sizes.append(frontier.size())
 return sizes
func _initialize():
 var old_count=0;var new_count=0
 for value in range(1,21):
  var noise=FastNoiseLite.new();noise.seed=value;noise.frequency=.26
  var old={};var current={}
  var d=preload("res://scripts/world/world_data.gd").new();d.generate(value)
  for y in range(2,13):
   for x in range(2,14):
    var p=Vector2i(x,y);var n=noise.get_noise_2d(x,y)
    old[p]="field" if n<-.12 else "town" if n>.17 else "suburb" if n>.015 else "forest"
    current[p]=d.chunks[p].biome
  old_count+=components(old).size();new_count+=components(current).size()
 print("REGIONS 20 seeds interior: old_components=",old_count," new_components=",new_count," average_region_area_ratio=",float(old_count)/new_count," characteristic_linear_ratio=",sqrt(float(old_count)/new_count))
 quit()
