extends RefCounted

const BuildingGeometry=preload("res://scripts/world/building_geometry.gd")
const Navigation=preload("res://scripts/world/navigation.gd")
const Obstacles=preload("res://scripts/world/obstacles.gd")

class Data extends RefCounted:
 var data:Dictionary
 var buildings=[]
 var props=[]
 var decorations=[]
 var nav:AStarGrid2D
 var reachable={}

static func prepare(info:Dictionary,seed_value:int):
 var geometry=Data.new()
 geometry.data=info
 for record in info.buildings:
  var building=BuildingGeometry.new()
  building.setup(record)
  geometry.buildings.append(building)
 for prop in info.props:
  geometry.props.append({"rect":Obstacles.prop_bounds(prop),"type":prop.type,"scale":prop.scale,"angle":prop.get("angle",0),"regional_art":prop.get("regional_art",""),"regional_extent":prop.get("regional_extent",0.0),"outcast_grading":prop.get("outcast_grading",false)})
 Navigation.repair(geometry)
 var rng=RandomNumberGenerator.new()
 rng.seed=seed_value
 var base=Vector2(info.cell)*800
 for i in range(15):
  geometry.decorations.append(Rect2(base+Vector2(rng.randf_range(0,780),rng.randf_range(0,780)),Vector2(rng.randf_range(15,65),rng.randf_range(4,13))))
 return geometry
