extends RefCounted

const QuarterDressing=preload("res://scripts/world/quarter_dressing.gd")
const TECH_KEYS=["tech_campus_0","tech_campus_1","tech_campus_2","tech_campus_3"]

static func place(model):
 for data in model.chunks.values():
  if data.get("district_preview",false) or data.has("campaign_district"):continue
  var faction=model.owner_at(data.cell)
  if faction=="neutral":continue
  var rng=RandomNumberGenerator.new()
  rng.seed=model.cell_seed(data.cell,112)
  var border=model.country.nearby_segments(data.cell)
  var origin=Vector2(data.cell)*800
  var sites=[]
  var count=2 if faction!="redneck" else 1
  for i in range(10):
   if sites.size()>=count:break
   var point=origin+Vector2(rng.randf_range(145,655),rng.randf_range(145,655))
   var size=Vector2(205,155) if faction=="beaver" else Vector2(220,165)
   var patch=Rect2(point-size*.5,size)
   if model.flooded(patch) or blocked(model,data,patch,border,sites):continue
   sites.append({"faction":faction,"rect":patch,"variant":rng.randi_range(0,3)})
  data["district_sites"]=sites
  data.props=data.props.filter(func(prop):
   for site in sites:
    var core:Rect2=site.rect.grow(-27 if faction=="beaver" else 8)
    if core.has_point(prop.position):return false
   return true)

static func blocked(model,data,patch:Rect2,roads:Array,sites:Array)->bool:
 for building in data.buildings:
  if building.rect.grow(32).intersects(patch):return true
 for site in sites:
  if site.rect.grow(20).intersects(patch):return true
 var province=model.bases.get(model.province(data.cell),{})
 if not province.is_empty() and province.cell==data.cell:
  if province.rect.grow(55).intersects(patch) or province.parking.grow(45).intersects(patch):return true
 for road in roads:
  var position=patch.get_center()
  var closest=Geometry2D.get_closest_point_to_segment(position,road.a,road.b)
  var margin=patch.size.length()*.5+road.width*.5+18.0
  if position.distance_squared_to(closest)<margin*margin:return true
 return false

static func draw_ground(canvas,site):
 if site.has("render_variant"):
  QuarterDressing.draw_ground(canvas,site);return
 var rect:Rect2=site.rect;var center=rect.get_center()
 match site.faction:
  "beaver":
   var outline=PackedVector2Array()
   for i in range(12):
    var angle=float(i)*TAU/12.0
    var bend=.78+.22*sin(float(i)*2.91+site.variant)
    outline.append(center+Vector2.from_angle(angle)*rect.size*.5*bend)
   canvas.draw_colored_polygon(outline,Color("65806a"))
   var shallows=PackedVector2Array()
   for point in outline:shallows.append(center.lerp(point,.78))
   canvas.draw_colored_polygon(shallows,Color("456969"))
   for i in range(6):
    var point=outline[(i*5)%12].lerp(center,.15)
    canvas.draw_line(point-Vector2(5,7),point+Vector2(4,7),Color("a9ad63"),3)
    canvas.draw_line(point-Vector2(2,9),point+Vector2(-4,4),Color("788d48"),2)
  "redneck":
   canvas.draw_rect(rect,Color("9b947d"))
   canvas.draw_rect(rect.grow(-7),Color("63834e"))
   for i in range(5):
    var stripe=Rect2(rect.position+Vector2(13+i*39,8),Vector2(18,rect.size.y-16))
    canvas.draw_rect(stripe,Color("759456"))
   var walkway=Rect2(Vector2(center.x-10,rect.position.y),Vector2(20,rect.size.y))
   canvas.draw_rect(walkway,Color("b7aa94"))
  "spacex":
   canvas.draw_rect(rect,Color("293747"))
   canvas.draw_rect(rect.grow(-7),Color("364956"))
   canvas.draw_rect(rect.grow(-15),Color("4b7b86"),false,2)
   var accent=Color("25bde0") if site.variant%2==0 else Color("d35abc")
   var upper=rect.position+Vector2(16,13)
   canvas.draw_line(upper,upper+Vector2(54,0),accent,3)
   var lower=rect.end-Vector2(16,13)
   canvas.draw_line(lower,lower-Vector2(54,0),accent,3)

static func draw_objects(canvas,site):
 if site.has("render_variant"):return # Planned props already draw and collide natively.
 var rect:Rect2=site.rect;var center=rect.get_center()
 if site.faction=="redneck":
  for side in [-1.0,1.0]:
   var bench=center+Vector2(side*51,36)
   canvas.draw_rect(Rect2(bench-Vector2(17,5),Vector2(34,10)),Color("b38c60"))
   var hedge=center+Vector2(side*72,-45)
   canvas.draw_circle(hedge,13,Color("365e3c"))
   canvas.draw_arc(hedge,10,0.1,TAU*.55,12,Color("849953"),2,true)
 elif site.faction=="spacex":
  var image=canvas.game.assets.get_texture(TECH_KEYS[site.variant])
  if image==null:return
  var native=image.get_size()
  var size=native*(115.0/maxf(native.x,native.y))
  canvas.draw_texture_rect(image,Rect2(center-size*.5,size),false)

static func draw_front_yards(canvas,data,model):
 if model.owner_at(data.cell)!="redneck":return
 var roads=model.country.nearby_segments(data.cell)
 for home in data.buildings:
  if home.type not in ["house","mansion"]:continue
  var door=Vector2(home.rect.get_center().x,home.rect.end.y)
  if door.y+44>float((data.cell.y+1)*800) or model.country.blocks_prop(door+Vector2(0,30),roads):continue
  var porch=Rect2(door+Vector2(-43,0),Vector2(86,38))
  canvas.draw_rect(porch,Color("b29677"))
  canvas.draw_rect(porch,Color("c6b197"),false,2)
  for i in range(1,5):
   var start=porch.position+Vector2(i*17,1)
   canvas.draw_line(start,start+Vector2(0,36),Color("8f755c"),1)
