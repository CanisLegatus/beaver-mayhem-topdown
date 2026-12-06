extends RefCounted

const Roads=preload("res://scripts/world/beaver_dam_preview.gd")
const Fixtures=preload("res://scripts/world/district_spacex_preview.gd")

static func apply(model,cell:Vector2i):
 var o=Vector2(cell)*800
 var data=model.chunks[cell]
 model.district_preview={"theme":"outcast","zone":model.province(cell),"cell":cell,"origin":o,"spawn":o+Vector2(377,543)}
 data["district_preview"]=true
 data["district_theme"]="outcast"
 data["district_original"]=model.owner_at(cell)
 data["outcast_site"]=true
 data.biome="suburb"
 data.props.clear()
 data.buildings=[
  building(model,cell,o+Vector2(57,167),Vector2(240,200),"lodge","house",131),
  building(model,cell,o+Vector2(494,48),Vector2(240,160),"archive","workshop",132),
  building(model,cell,o+Vector2(465,340),Vector2(280,200),"chapel","barn",133)
 ]
 # Three genuine trails meet at the court, with the shrine off the vehicle route.
 data["district_preview_roads"]=[
  Roads.lane(o,[Vector2(0,491),Vector2(136,484),Vector2(236,496),Vector2(334,554),Vector2(412,595),Vector2(503,628),Vector2(643,629),Vector2(800,598)],81),
  Roads.lane(o,[Vector2(412,595),Vector2(379,512),Vector2(364,418),Vector2(371,310),Vector2(408,240),Vector2(419,151),Vector2(411,0)],62),
  Roads.lane(o,[Vector2(408,240),Vector2(538,248),Vector2(648,250),Vector2(800,250)],60),
  Roads.lane(o,[Vector2(503,628),Vector2(468,704),Vector2(443,800)],63)
 ]
 data["district_join_ports"]=[Vector2(0,491),Vector2(800,598),Vector2(411,0),Vector2(800,250),Vector2(443,800)]
 data["district_preview_road_exclusion"]=[
  Rect2(o+Vector2(18,108),Vector2(310,327)),
  Rect2(o+Vector2(465,24),Vector2(307,186)),
  Rect2(o+Vector2(448,324),Vector2(328,258)),
  Rect2(o+Vector2(34,610),Vector2(332,166))
 ]
 for spec in [
  [Vector2(31,130),"tree_v3_3",1.14],[Vector2(89,96),"tree_v3_0",.98],[Vector2(210,63),"tree_v3_1",1.2],
  [Vector2(293,92),"tree_v3_2",.9],[Vector2(342,120),"tree_v3_3",.82],[Vector2(755,91),"tree_v3_3",1.0],
  [Vector2(750,282),"tree_v3_1",.74],[Vector2(283,745),"tree_v3_3",1.22],[Vector2(164,737),"tree_v3_2",1.08],
  [Vector2(87,705),"tree_v3_1",1.2],[Vector2(32,611),"bush",.82],[Vector2(577,739),"tree_v3_0",1.1],
  [Vector2(730,702),"tree_v3_2",.81],[Vector2(643,746),"tree_v3_3",1.1]
 ]:
  Fixtures.prop(data,o,spec[0],spec[1],spec[2])
  data.props[-1]["outcast_grading"]=true

static func building(model,cell:Vector2i,at:Vector2,size:Vector2,role:String,kind:String,salt:int)->Dictionary:
 var b=Roads.building(model,cell,at,size,role,kind,salt)
 b.erase("beaver_dam_role")
 b["outcast_role"]=role
 return b

static func draw_ground(canvas,data):
 var o=Vector2(data.cell)*800
 for spec in [
  [Vector2(173,279),Vector2(170,170)],[Vector2(630,113),Vector2(153,107)],[Vector2(611,449),Vector2(160,139)],
  [Vector2(265,643),Vector2(102,79)]
 ]:
  for factor in [1.11,1.04,.98,.92]:
   canvas.draw_colored_polygon(Roads.shore_shape(o+spec[0],spec[1]*factor),Color(.15,.16,.17,.14))
 var p=o+Vector2(265,642)
 var rng=RandomNumberGenerator.new()
 rng.seed=634
 for i in 105:
  var x=p+Vector2.from_angle(rng.randf()*TAU)*Vector2(92,70)*sqrt(rng.randf())
  canvas.draw_line(x,x+Vector2(rng.randf_range(3,10),rng.randf_range(-4,3)),Color(.63,.67,.64,.24),1.2,true)
 # A low ring of worn paving stones. It is not a wall or an altar collision prop.
 for i in 32:
  var a=i*TAU/32
  if i in [3,4,5,11,12]:continue
  var x=p+Vector2.from_angle(a)*Vector2(72,52)
  canvas.draw_circle(x+Vector2(0,2),5.5,Color("24282c"),true,-1,true)
  canvas.draw_circle(x,4.7,Color("59605e").lightened(rng.randf_range(-.12,.1)),true,-1,true)
 for spec in [[Vector2(125,372),Vector2(104,46)],[Vector2(570,211),Vector2(91,26)],[Vector2(553,543),Vector2(116,34)]]:
  var r=Rect2(o+spec[0],spec[1])
  canvas.draw_rect(r,Color("42484a"))
  for y in range(4,int(r.size.y),7):
   canvas.draw_line(r.position+Vector2(1,y),r.position+Vector2(r.size.x-1,y),Color("555e5d"),1.1,true)
 # Ground mist: soft ribbons below play silhouettes, not opaque strips on top of them.
 for i in 11:
  var x=o+Vector2(35+((i*113)%687),117+((i*71)%607))
  for j in 7:
   canvas.draw_line(x+Vector2(j*8,j*1.1),x+Vector2(65+j*7.7,1+j*1.1),Color(.55,.65,.66,.018),5.0,true)
