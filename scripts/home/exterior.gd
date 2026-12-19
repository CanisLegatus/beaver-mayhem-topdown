extends Node2D
## Durable seeded plot. It does not become an ordinary NPC residence.
const FOOTPRINT:=Vector2(176,149)
const WINDOW:=800
const ART="building_beaver_house"
const Residences=preload("res://scripts/home/residence_atlas.gd")
var site:Dictionary
var house:Texture2D
var caption_font:Font=preload("res://assets/ui/front_menu/menu-bold.ttf")

static func find_site(model, previous:Dictionary={}) -> Dictionary:
 if not model.district_preview.is_empty():return {}
 if previous.get("rect") is Rect2 and previous.get("cell") is Vector2i:
  var cell:Vector2i=previous.cell
  var rect:Rect2=previous.rect
  if rect.size.is_equal_approx(FOOTPRINT) and _valid(model,cell,rect):
   var restored:=_site(cell,rect)
   _join_road(model,restored,model.country.nearby_segments(cell))
   return restored
 var rng:=RandomNumberGenerator.new()
 rng.seed=model.world_seed ^ 0x347107D1
 var nearby:Array[Dictionary]=[]
 for cell in model.chunks:
  if model.owner_at(cell)!="beaver":continue
  # The eligible region is still stochastic. Mild spawn bias avoids making
  # first access an expedition across the entire map.
  var d:float=model.spawn.distance_to(Vector2(cell)*WINDOW+Vector2.ONE*400)
  nearby.append({"cell":cell,"score":d+rng.randf_range(0,4900)})
 nearby.sort_custom(func(a,b):return a.score<b.score)
 for with_road in [true,false]:
  for pair in nearby:
   var cell:Vector2i=pair.cell
   var origin:=Vector2(cell)*WINDOW
   var roads:Array=model.country.nearby_segments(cell)
   for i in range(18):
    var anchor:=origin+Vector2(rng.randf_range(125,675),rng.randf_range(110,555))
    var rect:=Rect2(anchor-FOOTPRINT*.5,FOOTPRINT)
    if not _valid(model,cell,rect):continue
    var access:=_site(cell,rect)
    if with_road and not _join_road(model,access,roads):continue
    return access
 return {}

static func _site(cell:Vector2i, rect:Rect2)->Dictionary:
 return {"cell":cell,"rect":rect,"door":Vector2(rect.get_center().x,rect.end.y+42.0),"path":Vector2.INF}

static func _join_road(model,access:Dictionary,roads:Array)->bool:
 if roads.is_empty():return model.generation<3
 var door:Vector2=access.door
 var candidate:=Vector2.INF
 var distance:=285.0
 for road in roads:
  var point:=Geometry2D.get_closest_point_to_segment(door,road.a,road.b)
  var d:=door.distance_to(point)
  if d<27.0 or d>=distance or point.y<door.y-24.0:continue
  var corridor:=Rect2(door,Vector2.ZERO).expand(point).grow(22.0)
  if model.flooded(corridor):continue
  var blocked:=false
  for x in range(floori(corridor.position.x/WINDOW),floori(corridor.end.x/WINDOW)+1):
   for y in range(floori(corridor.position.y/WINDOW),floori(corridor.end.y/WINDOW)+1):
    for building in model.chunks.get(Vector2i(x,y),{}).get("buildings",[]):
     if building.rect.grow(20.0).intersects(corridor):blocked=true
  if not blocked:
   distance=d;candidate=point
 if candidate==Vector2.INF:return false
 access.path=candidate
 return true

static func _valid(model,cell:Vector2i,rect:Rect2)->bool:
 if not model.chunks.has(cell) or model.owner_at(cell)!="beaver":return false
 var apron:=Rect2(rect.position-Vector2(30,26),rect.size+Vector2(60,112))
 if not Rect2(Vector2(cell)*WINDOW,Vector2.ONE*WINDOW).grow(-12).encloses(apron):return false
 if model.flooded(apron) or apron.grow(44).has_point(model.spawn):return false
 var data:Dictionary=model.chunks[cell]
 for b in data.buildings:
  if b.rect.grow(25).intersects(apron):return false
 for lot in data.get("district_sites",[]):
  if lot.rect.grow(15).intersects(apron):return false
 for key in ["case_building","settlement_center"]:
  if data.get(key) is Rect2 and data[key].intersects(apron):return false
 var base:Dictionary=model.bases.get(model.province(cell),{})
 if not base.is_empty() and base.cell==cell:
  if base.rect.grow(55).intersects(apron) or base.parking.grow(45).intersects(apron):return false
 for clue in model.investigation.clues.values():
  if apron.grow(35).has_point(clue.position):return false
 if apron.grow(35).has_point(model.trump.position):return false
 for road in model.country.nearby_segments(cell):
  var near:=Geometry2D.get_closest_point_to_segment(rect.get_center(),road.a,road.b)
  if near.distance_to(rect.get_center())<footprint_radius()+float(road.width)*.5+10.0:return false
 return true

static func footprint_radius()->float:
 return FOOTPRINT.length()*.5

static func clear_apron(model, chosen:Dictionary)->void:
 var rect:Rect2=chosen.rect
 var apron:=Rect2(rect.position-Vector2(26,20),rect.size+Vector2(52,101))
 var door:Vector2=chosen.door
 var path:Vector2=chosen.path
 var cells:Array=[chosen.cell]
 if path!=Vector2.INF:
  var path_cell:=Vector2i((path/WINDOW).floor())
  if not path_cell in cells:cells.append(path_cell)
 for cell in cells:
  if model.chunks.has(cell):
   model.filter_props(model.chunks[cell],func(p):return not apron.has_point(p.position) and (path==Vector2.INF or Geometry2D.get_closest_point_to_segment(p.position,door,path).distance_to(p.position)>30.0))

func setup(game, chosen:Dictionary)->void:
 site=chosen
 var faction:=str(site.get("faction","beaver"))
 var key:="building_"+faction+"_house" if site.has("residence_id") else ART
 house=game.assets.get_texture(key)
 z_index=int(site.rect.end.y/(64. if game.level.model.generation==12 else 32.))+20
 queue_redraw()

func _draw()->void:
 if site.is_empty():return
 var rect:Rect2=site.rect
 var door:Vector2=site.door
 var road:Vector2=site.path
 if road!=Vector2.INF:
  draw_line(door,road,Color("#4b3b27"),37,true)
  draw_line(door,road,Color("#8d704c"),25,true)
  var span:=door.distance_to(road)
  var aside:=door.direction_to(road).orthogonal()
  for i in range(1,ceili(span/8)):
   var p:=door.lerp(road,float(i)*8.0/span)+aside*sin(float(i)*13.36)*9.0
   draw_circle(p,1.3,Color("#a7885d"))
 var porch:=Rect2(door-Vector2(36,55),Vector2(72,77))
 draw_style_box(_plank(),porch)
 for i in range(7):
  var y:=porch.position.y+7+i*10
  draw_line(Vector2(porch.position.x+5,y),Vector2(porch.end.x-5,y),Color("#79512e"),1)
 if house:
  var frame:=Rect2(rect.get_center()-Vector2(108,105),Vector2(216,216))
  draw_texture_rect(house,frame,false)
 var plaque:=Rect2(door+Vector2(47,-8),Vector2(110,34))
 draw_style_box(_plank(),plaque)
 draw_string(caption_font,plaque.position+Vector2(16,23),"МОЙ ДОМ",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("#ffe9ba"))

func _plank()->StyleBoxFlat:
 var s:=StyleBoxFlat.new()
 s.bg_color=Color(str(site.get("wall","533620")))
 s.border_color=Color(str(site.get("accent","ca985d")))
 s.set_border_width_all(2)
 s.set_corner_radius_all(7)
 return s
