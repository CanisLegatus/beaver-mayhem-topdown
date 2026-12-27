extends SceneTree
const Coast=preload("res://scripts/world/north_coast.gd")
const Roads=preload("res://scripts/world/country_roads.gd")
class Land:
 var country=Roads.new()
 var chunks={}
func _initialize()->void:
 var land=Land.new()
 var anchors:=[]
 for site:Dictionary in Coast.ports():
  var x:float=site.x
  var anchor:=Vector2(x,5800.)
  anchors.append(land.country._preview_point(anchor))
  var dx:=floori(x/800.)
  land.chunks[Vector2i(dx,2)]={"buildings":[{"rect":Rect2(x-99.,1700.,198.,238.)}]}
 for i in range(1,anchors.size()):land.country._preview_add_edge(anchors[i-1],anchors[i],172.)
 var before=land.country.graph.get_point_ids().duplicate()
 var result:=Coast.attach_roads(land)
 var valid:=result.size()==5
 for site:Dictionary in Coast.ports():
  var link:Dictionary=result[site.id];valid=valid and link.connected and link.anchor in before
  var route:PackedVector2Array=link.route
  var box:Rect2=land.chunks[Vector2i(floori(float(site.x)/800.),2)].buildings[0].rect.grow(110.)
  for i in range(1,route.size()):
   for u in range(10):
    valid=valid and not box.has_point(route[i-1].lerp(route[i],u/10.))
  var found:=false
  for p:Vector2 in route:found=found or absf(p.x-float(site.x))>=225.
  valid=valid and found
 for i in range(1,anchors.size()):valid=valid and land.country.graph.are_points_connected(anchors[i-1],anchors[i])
 print("NORTH COAST ROADS (fixture, not baked data): ",valid)
 quit(int(not valid))
