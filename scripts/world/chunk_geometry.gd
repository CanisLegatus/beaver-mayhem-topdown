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
 # An ocean-only page is one navigation rectangle, no flood-fill or terrain
 # decoration generation. It remains impassable to top-down pedestrians.
 if info.get("water_only",false):
  var nav:=AStarGrid2D.new();nav.region=Rect2i(0,0,20,20)
  nav.cell_size=Vector2(40,40);nav.offset=Vector2(info.cell)*800+Vector2(20,20)
  nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES;nav.update()
  nav.fill_solid_region(nav.region,true)
  geometry.nav=nav
  return geometry
 for record in info.buildings:
  var building=BuildingGeometry.new()
  building.setup(record)
  geometry.buildings.append(building)
 for prop in info.props:
  geometry.props.append({"rect":Obstacles.prop_bounds(prop),"type":prop.type,"scale":prop.scale,"angle":prop.get("angle",0),"regional_art":prop.get("regional_art",""),"regional_extent":prop.get("regional_extent",0.0),"outcast_grading":prop.get("outcast_grading",false)})
 Navigation.repair(geometry)
 if info.get("coastal",false):
  var coast=preload("res://scripts/world/north_coast.gd")
  for y in 20:
   for x in 20:
    var at:=Vector2(info.cell)*800.+Vector2(x*40+20,y*40+20)
    if coast.water(at,17.) or coast.structure_blocked(at,17.):geometry.nav.set_point_solid(Vector2i(x,y),true)
  geometry.reachable.clear()
  return geometry
 var rng=RandomNumberGenerator.new()
 rng.seed=seed_value
 var base=Vector2(info.cell)*800
 for i in range(15):
  geometry.decorations.append(Rect2(base+Vector2(rng.randf_range(0,780),rng.randf_range(0,780)),Vector2(rng.randf_range(15,65),rng.randf_range(4,13))))
 return geometry
