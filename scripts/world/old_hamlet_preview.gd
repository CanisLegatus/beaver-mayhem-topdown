extends RefCounted

const Roads=preload("res://scripts/world/beaver_dam_preview.gd")
const Fixtures=preload("res://scripts/world/district_spacex_preview.gd")
const ART="district_hamlet/"
const SIGN=Vector2(39,350)

static func apply(model,cell:Vector2i):
 var o=Vector2(cell)*800
 var data=model.chunks[cell]
 model.district_preview={"theme":"neutral","zone":model.province(cell),"cell":cell,"origin":o,"spawn":o+Vector2(400,464)}
 data["district_preview"]=true
 data["district_theme"]="neutral"
 data["old_hamlet"]=true
 data.biome="suburb"
 data.props.clear()
 data.buildings=[
  building(model,cell,o+Vector2(82,71),Vector2(240,200),"izba","house",151),
  building(model,cell,o+Vector2(507,174),Vector2(240,160),"shop","barn",152),
  building(model,cell,o+Vector2(107,541),Vector2(200,160),"shed","shed",153)
 ]
 data["district_preview_roads"]=[
  Roads.lane(o,[Vector2(0,388),Vector2(121,389),Vector2(235,408),Vector2(322,434),Vector2(402,462),Vector2(519,472),Vector2(675,447),Vector2(699,444)],176),
  Roads.lane(o,[Vector2(402,462),Vector2(409,366),Vector2(422,276),Vector2(461,161),Vector2(493,81),Vector2(505,0)],91),
  Roads.lane(o,[Vector2(322,434),Vector2(382,521),Vector2(400,614),Vector2(408,716),Vector2(443,800)],91),
  Roads.lane(o,[Vector2(408,716),Vector2(520,706),Vector2(639,697),Vector2(695,704)],86),
  Roads.lane(o,[Vector2(675,447),Vector2(718,493),Vector2(739,552),Vector2(734,614),Vector2(699,665),Vector2(639,697)],86),
 ]
 data["district_join_ports"]=[Vector2(0,388),Vector2(505,0),Vector2(443,800)]
 data["district_preview_road_exclusion"]=[
  Rect2(o+Vector2(23,51),Vector2(339,291)),Rect2(o+Vector2(500,139),Vector2(291,206)),
  Rect2(o+Vector2(70,503),Vector2(295,238)),Rect2(o+Vector2(481,495),Vector2(303,166))
 ]
 for spec in [
  [Vector2(38,106),"tree_v3_1",.9],[Vector2(91,67),"tree_v3_3",1.01],[Vector2(181,50),"tree_v3_0",.86],
  [Vector2(283,65),"tree_v3_2",.9],[Vector2(350,151),"tree_v3_3",.78],[Vector2(550,96),"tree_v3_0",.86],
  [Vector2(689,106),"tree_v3_1",1.03],[Vector2(755,75),"tree_v3_2",1.19],[Vector2(766,155),"tree_v3_3",.94],
  [Vector2(32,590),"tree_v3_0",1.09],[Vector2(43,635),"tree_v3_2",.96],[Vector2(62,757),"tree_v3_3",1.02],
  [Vector2(754,780),"tree_v3_1",.78],[Vector2(637,782),"tree_v3_2",.72],[Vector2(524,790),"tree_v3_0",.78]
 ]:Fixtures.prop(data,o,spec[0],spec[1],spec[2])

static func main_lane(model,previous:Vector2,point:Vector2)->bool:
 var site:Dictionary=model.district_preview
 if site.get("theme","")!="neutral" or not Rect2(site.origin,Vector2.ONE*800).grow(2).has_point((previous+point)*.5):return false
 var points:PackedVector2Array=model.chunks[site.cell].district_preview_roads[0].points
 for i in range(1,points.size()):
  var a=points[i-1]
  var b=points[i]
  if Geometry2D.get_closest_point_to_segment(previous,a,b).distance_squared_to(previous)>2.0:continue
  if Geometry2D.get_closest_point_to_segment(point,a,b).distance_squared_to(point)<=2.0:return true
 return false

static func building(model,cell:Vector2i,at:Vector2,size:Vector2,role:String,kind:String,salt:int)->Dictionary:
 var b=Roads.building(model,cell,at,size,role,kind,salt)
 b.erase("beaver_dam_role")
 b["hamlet_role"]=role
 return b

static func draw_ground(canvas,data):
 var o=Vector2(data.cell)*800
 for spec in [[Vector2(191,203),Vector2(168,153)],[Vector2(209,616),Vector2(158,116)],[Vector2(628,297),Vector2(161,134)]]:
  for scale in [1.12,1.04,.96]:
   canvas.draw_colored_polygon(Roads.shore_shape(o+spec[0],spec[1]*scale),Color(.46,.43,.28,.14))
 var beds=o+Vector2(539,555)
 for row in 5:
  for j in 17:
   if (j*17+row*7)%29<3:continue
   var p=beds+Vector2(j*10.4,row*17.0-j*.94+2.5*sin(j*.7+row))
   var fill=Color("564e34").lightened(((j*19+row*13)%11)*.016)
   canvas.draw_line(p,p+Vector2(12,-1),Color(fill,.70),10.0,true)
   if (j+row*3)%3!=0:
    canvas.draw_line(p-Vector2(1,1),p+Vector2(4,-6),Color("7d7950").darkened((j%4)*.06),2.2,true)
 var apple=canvas.game.assets.get_texture(ART+"orchard")
 if apple:
  for spec in [[Vector2(663,514),Vector2(124,101),.53],[Vector2(497,575),Vector2(98,81),.84],[Vector2(636,580),Vector2(104,88),.98],[Vector2(350,103),Vector2(85,67),.74]]:
   var p=o+spec[0]
   canvas.draw_set_transform(p,spec[2])
   canvas.draw_texture_rect(apple,Rect2(-spec[1]*.5,spec[1]),false,Color("d9d4ad"))
   canvas.draw_set_transform(Vector2.ZERO)
 for spec in [[Vector2(38,173),Vector2(38,286)],[Vector2(76,80),Vector2(181,80)],[Vector2(220,80),Vector2(321,87)],
  [Vector2(471,506),Vector2(471,626)],[Vector2(481,653),Vector2(569,649)],[Vector2(613,645),Vector2(717,640)],
  [Vector2(40,510),Vector2(91,510)],[Vector2(45,715),Vector2(158,727)]]:
  fence(canvas,o+spec[0],o+spec[1])
 for spec in [[Vector2(203,283),Vector2(48,17)],[Vector2(635,348),Vector2(109,16)],[Vector2(209,709),Vector2(73,18)]]:
  var r=Rect2(o+spec[0]-spec[1]*.5,spec[1])
  canvas.draw_rect(r,Color("565047"))
  for i in range(2,int(r.size.y),4):
   canvas.draw_line(r.position+Vector2(0,i),r.position+Vector2(r.size.x,i),Color("8f8878"),1.8,true)

static func draw_verges(canvas,data):
 var o=Vector2(data.cell)*800
 # Sparse tufts at the shoulder and in the deep ruts, not an all-over lawn.
 for spec in [[Vector2(143,389),Vector2(144,26),.17],[Vector2(493,478),Vector2(166,29),-.10],[Vector2(639,456),Vector2(102,27),-.15],[Vector2(392,555),Vector2(120,26),1.44]]:
  var p=o+spec[0]
  for i in 28:
   var local=Vector2((i*71)%int(spec[1].x)-spec[1].x*.5,(i*37)%28-14)
   if i%7==0 or absf(local.y)>9:
    var at=p+local.rotated(spec[2])
    canvas.draw_line(at,at+Vector2(-1+(i%4),-3-(i%4)),Color(.47,.46,.25,.44),1.25,true)
 # Wet wheel ruts in the mud. Low contrast highlights communicate damp ground.
 for spec in [[Vector2(135,383),Vector2(92,16),.14],[Vector2(537,464),Vector2(86,15),-.18],[Vector2(400,571),Vector2(51,11),1.40]]:
  canvas.draw_set_transform(o+spec[0],spec[2])
  canvas.draw_colored_polygon(Roads.shore_shape(Vector2.ZERO,spec[1]*.5),Color(.24,.25,.20,.53))
  canvas.draw_line(Vector2(-spec[1].x*.27,-1),Vector2(spec[1].x*.33,-2),Color(.68,.68,.53,.32),1.6,true)
  canvas.draw_set_transform(Vector2.ZERO)

static func fence(canvas,a:Vector2,b:Vector2):
 var d=b-a
 for step in range(0,int(d.length()),8):
  var i=float(step)/d.length()
  if step%24==0 or (step*13)%29>=6:
   var p=a+d*i+Vector2(sin(step*.5)*2,0)
   var end=p+Vector2(1+(step%3),-10+(step%5))
   canvas.draw_line(p+Vector2(2,1),end+Vector2(2,1),Color(.15,.16,.11,.44),4.8,true)
   canvas.draw_line(p,end,Color("817962").darkened((step%7)*.043),3.7,true)
