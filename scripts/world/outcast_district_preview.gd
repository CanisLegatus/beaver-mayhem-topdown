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
 # An exposed tear in the landscape, seen only after the frontier raid.
 canvas.draw_colored_polygon(Roads.shore_shape(p,Vector2(100,69)),Color(.10,.19,.15,.87))
 canvas.draw_colored_polygon(Roads.shore_shape(p+Vector2(1,-2),Vector2(74,54)),Color(.21,.32,.13,.86))
 canvas.draw_colored_polygon(Roads.shore_shape(p+Vector2(4,4),Vector2(59,42)),Color(.35,.39,.17,.81))
 for i in 28:
  var x=p+Vector2.from_angle(i*2.399963)*Vector2(67,48)*sqrt(float(i+1)/28.0)
  canvas.draw_circle(x,2.0+posmod(i*73,6),Color(.51,.52,.22,.11),true,-1,true)
  if i%3==0:canvas.draw_arc(x,2.0+i%5,0,TAU,9,Color(.53,.68,.29,.45),1.2,true)
 # Entrances are scar tissue, not planks. Rectangular door clearances stay put.
 for spec in [[Vector2(166,371),Vector2(54,33)],[Vector2(632,212),Vector2(53,26)],[Vector2(609,543),Vector2(56,34)]]:
  var center=o+spec[0]+Vector2(0,16)
  canvas.draw_colored_polygon(Roads.shore_shape(center,spec[1]),Color(.18,.22,.18,.84))
  for j in range(-4,5):
   var at=center+Vector2(j*8,0)
   canvas.draw_line(at-Vector2(0,14),at+Vector2(j*1.6,15),Color(.55,.48,.34,.35),2.4,true)

static func draw_growth(canvas,data):
 var o=Vector2(data.cell)*800
 var cluster=canvas.game.assets.get_texture("district_outcast/growth")
 # Their footprints live in unused verges and yards, never on a door or the driving graph.
 for spec in [
  [Vector2(246,638),Vector2(169,110),-.3],[Vector2(70,605),Vector2(81,50),.45],
  [Vector2(302,128),Vector2(109,73),-.8],[Vector2(434,282),Vector2(68,53),.5],
  [Vector2(799,326),Vector2(67,48),.7],[Vector2(650,706),Vector2(134,82),-.48],
  [Vector2(350,711),Vector2(67,43),1.0],[Vector2(746,286),Vector2(55,40),-.8]
 ]:
  var center=o+spec[0]
  if cluster:
   canvas.draw_set_transform(center,spec[2])
   canvas.draw_texture_rect(cluster,Rect2(-spec[1]*.5,spec[1]),false)
   canvas.draw_set_transform(Vector2.ZERO)
  for j in 17:
   var p=center+Vector2(sin(j*.91+spec[2])*55,cos(j*1.6)*33-j*1.2)
   canvas.draw_circle(p,3.8+j%4,Color(.43,.58,.24,.055),true,-1,true)
   if j%5==0:canvas.draw_circle(p,1.25,Color(.65,.75,.39,.3),true,-1,true)
 # Thin branching veins bleed onto but do not obstruct road margins.
 for spec in [[Vector2(295,482),-.7],[Vector2(444,314),2.6],[Vector2(734,578),2.25],[Vector2(397,672),-.7],[Vector2(482,192),2.6]]:
  var p=o+spec[0]
  for i in 5:
   var start=p+Vector2(i*3,i*4)
   var dt=Vector2.from_angle(spec[1]+(i-2)*.22)
   var mid=start+dt*(14.0+i*4.0)
   var end=mid+dt.rotated(.29)*(14.0+i*6.0)
   canvas.draw_polyline(PackedVector2Array([start,mid,end]),Color(.105,.18,.14,.75),3.5,true)
   canvas.draw_polyline(PackedVector2Array([start,mid,end]),Color(.36,.47,.29,.56),1.35,true)
