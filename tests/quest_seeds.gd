extends SceneTree
func _initialize():
 var data=preload("res://scripts/world/world_data.gd").new();var candidates=[]
 for value in range(1,101):
  data.generate(value)
  candidates.append({"seed":value,"distance":data.tavern.position.distance_to(data.trump.position),"spawn":data.spawn,"trump":data.trump.position})
 candidates.sort_custom(func(a,b):return a.distance<b.distance)
 for item in candidates.slice(0,8):print(item)
 quit()
