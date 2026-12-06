extends RefCounted

const Layouts=preload("res://scripts/world/layouts.gd")
const Fixtures=preload("res://scripts/world/district_spacex_preview.gd")
const POND=Vector2(566,226)
const POND_EXTENT=Vector2(204,151)
const CHUNK=800

static func apply(model,cell:Vector2i):
 var south=cell+Vector2i.DOWN
 var o=Vector2(cell)*CHUNK
 var q=Vector2(south)*CHUNK
 var core=model.chunks[cell]
 var yard=model.chunks[south]
 model.district_preview={"theme":"beaver","zone":model.province(cell),"cell":cell,"origin":o,"spawn":o+Vector2(345,492)}
 for data in [core,yard]:
  data["district_preview"]=true
  data["district_theme"]="beaver"
  data["beaver_dam_site"]="pond" if data.cell==cell else "yard"
  data.biome="town" if data.cell==cell else "suburb"
  data.props.clear();data.buildings.clear()
 core.buildings=[
  building(model,cell,o+Vector2(69,147),Vector2(240,200),"lodge","house",121),
  building(model,cell,o+Vector2(492,491),Vector2(280,200),"sawmill","barn",122)
 ]
 yard.buildings=[
  building(model,south,q+Vector2(81,108),Vector2(200,160),"bunkhouse","house",123)
 ]
 core["district_preview_roads"]=[
  lane(o,[Vector2(0,439),Vector2(147,430),Vector2(248,449),Vector2(342,479),Vector2(403,526),Vector2(420,608),Vector2(406,701),Vector2(381,800)],90),
  lane(o,[Vector2(342,479),Vector2(441,426),Vector2(535,400),Vector2(636,390),Vector2(800,396)],72),
  lane(o,[Vector2(406,701),Vector2(500,735),Vector2(624,743),Vector2(800,711)],70)
 ]
 yard["district_preview_roads"]=[
  lane(q,[Vector2(381,0),Vector2(353,83),Vector2(348,165),Vector2(359,243),Vector2(401,306),Vector2(468,354),Vector2(587,391),Vector2(800,420)],90),
  lane(q,[Vector2(401,306),Vector2(304,322),Vector2(183,312),Vector2(0,291)],69)
 ]
 core["district_join_ports"]=[Vector2(800,396),Vector2(800,711),Vector2(0,439),Vector2(381,800)]
 yard["district_join_ports"]=[Vector2(800,420),Vector2(0,291),Vector2(381,0)]
 core["district_preview_road_exclusion"]=[
  Rect2(o+Vector2(347,37),Vector2(447,332)),
  Rect2(o+Vector2(30,108),Vector2(307,298)),
  Rect2(o+Vector2(473,478),Vector2(315,223))
 ]
 yard["district_preview_road_exclusion"]=[
  Rect2(q+Vector2(40,18),Vector2(255,266)),Rect2(q+Vector2(460,48),Vector2(298,238))
 ]
 # Same water body is visible and physically impassable; the low timber deck
 # is outside the wet-core blockers, not painted over solid collision.
 core["district_water_blocks"]=[
  Rect2(o+POND+Vector2(-172,-61),Vector2(344,122)),
  Rect2(o+POND+Vector2(-124,-108),Vector2(253,213)),
  Rect2(o+POND+Vector2(-73,-130),Vector2(144,258))
 ]
 for spec in [
  [Vector2(26,98),"tree_v3_3",1.14],[Vector2(82,65),"tree_v3_2",.93],[Vector2(181,52),"tree_v3_1",.74],
  [Vector2(321,96),"tree_v3_3",.95],[Vector2(23,535),"tree_v3_0",.94],[Vector2(78,569),"tree_v3_2",.72],
  [Vector2(139,679),"tree_v3_1",1.05],[Vector2(232,744),"tree_v3_2",.93],[Vector2(743,52),"tree_v3_2",1.15],
  [Vector2(760,448),"bush",.69],[Vector2(748,461),"logs",.65],[Vector2(31,332),"flowers",.82],[Vector2(313,197),"bush",.9],
  [Vector2(298,580),"tree_v3_0",.8],[Vector2(22,702),"tree_v3_0",.85],[Vector2(140,391),"garden",.47]
 ]:Fixtures.prop(core,o,spec[0],spec[1],spec[2])
 for spec in [
  [Vector2(20,105),"tree_v3_1",.88],[Vector2(48,154),"tree_v3_3",1.02],[Vector2(167,45),"tree_v3_2",1.00],
  [Vector2(518,135),"logs",1.15],[Vector2(570,135),"logs",1.15],[Vector2(623,135),"logs",1.15],
  [Vector2(518,193),"timber",.94],[Vector2(600,191),"timber",.95],[Vector2(711,86),"tree_v3_0",.81],
  [Vector2(736,200),"bush",.97],[Vector2(753,92),"tree_v3_2",.91],
  [Vector2(179,425),"tree_v3_0",1.05],[Vector2(255,473),"tree_v3_3",.83],[Vector2(684,489),"tree_v3_1",1.12]
 ]:Fixtures.prop(yard,q,spec[0],spec[1],spec[2])

static func lane(origin:Vector2,anchors:Array,width:float)->Dictionary:
 var curve=Curve2D.new()
 for i in anchors.size():
  var p:Vector2=anchors[i]
  var tangent:Vector2=(anchors[mini(i+1,anchors.size()-1)]-anchors[maxi(i-1,0)])*.14
  curve.add_point(origin+p,-tangent,tangent)
 curve.bake_interval=24.0
 var sampled=curve.get_baked_points()
 # Keep authored junctions as exact shared nodes and avoid dense path nodes.
 var result=PackedVector2Array()
 var traveled=0.0
 for i in sampled.size():
  if i>0:traveled+=sampled[i].distance_to(sampled[i-1])
  var exact=false
  for p in anchors:
   if sampled[i].distance_squared_to(origin+p)<.0001:exact=true;break
  if i==0 or i==sampled.size()-1 or exact or traveled>=36.0:
   result.append(sampled[i]);traveled=0
 # Curve2D's bake does not guarantee control points; add a sorted point when
 # needed so side roads actually join the arterial at its intended node.
 for p in anchors:
  var at:Vector2=origin+p
  if at in result:continue
  var nearest=INF
  var insertion=1
  for i in range(1,result.size()):
   var distance=Geometry2D.get_closest_point_to_segment(at,result[i-1],result[i]).distance_squared_to(at)
   if distance<nearest:nearest=distance;insertion=i
  result.insert(insertion,at)
 return {"points":result,"width":width}

static func building(model,cell:Vector2i,at:Vector2,size:Vector2,role:String,kind:String,salt:int)->Dictionary:
 var b=model.building(at,kind,model.cell_seed(cell,salt))
 b.rect.size=size
 b.form="rectangle"
 b.cells=Layouts.make(size,"rectangle")
 b["beaver_dam_role"]=role
 return b

static func shore_shape(center:Vector2,extent:Vector2)->PackedVector2Array:
 var outline=PackedVector2Array()
 for i in 48:
  var angle=i*TAU/48.0
  var radius=1.0+.10*sin(angle*3.0+.8)+.065*cos(angle*5.0)
  outline.append(center+Vector2.from_angle(angle)*extent*radius)
 return outline

static func draw_ground(canvas,data):
 var o=Vector2(data.cell)*CHUNK
 if data.beaver_dam_site=="yard":
  yard(canvas,Rect2(o+Vector2(463,68),Vector2(253,175)))
  porch(canvas,Rect2(o+Vector2(133,250),Vector2(101,38)))
  return
 yard(canvas,Rect2(o+Vector2(37,128),Vector2(304,270)))
 yard(canvas,Rect2(o+Vector2(472,480),Vector2(314,249)))
 var center=o+POND
 canvas.draw_colored_polygon(shore_shape(center,POND_EXTENT+Vector2(24,22)),Color("516343"))
 canvas.draw_colored_polygon(shore_shape(center,POND_EXTENT+Vector2(11,10)),Color("77906a"))
 canvas.draw_colored_polygon(shore_shape(center,POND_EXTENT),Color("43877e"))
 var polygon=shore_shape(center,POND_EXTENT-Vector2(9,8))
 var water=canvas.game.assets.get_texture("water")
 if water:
  var uv=PackedVector2Array()
  for p in polygon:uv.append(p/155.0)
  canvas.draw_polygon(polygon,PackedColorArray([Color("67aaaa")]),uv,water)
 else:canvas.draw_colored_polygon(polygon,Color("3a7979"))
 canvas.draw_colored_polygon(shore_shape(center+Vector2(23,-7),POND_EXTENT*.74),Color(.16,.42,.45,.28))
 for i in 25:
  var a=i*2.399963
  var at=center+Vector2.from_angle(a)*POND_EXTENT*(.72*sqrt(float(i+1)/25.0))
  canvas.draw_line(at,at+Vector2(10+5*cos(a),1),Color(.59,.86,.81,.45),1.3,true)
 for i in 27:
  var side=Vector2.from_angle(i*2.399963)
  var p=center+side*POND_EXTENT*(1.025+.045*cos(i*12.23))
  for stem in 4:
   var at=p+Vector2(stem*2.7-4,2*cos(i+stem))
   canvas.draw_line(at,at+Vector2((stem-2)*1.6,-7-stem*2),Color("677547").lightened(stem*.11),1.6,true)
 porch(canvas,Rect2(o+Vector2(542,345),Vector2(71,52)))
 porch(canvas,Rect2(o+Vector2(146,331),Vector2(98,49)))
 porch(canvas,Rect2(o+Vector2(591,681),Vector2(95,42)))
 var wheel=canvas.game.assets.get_texture("district_beaver/wheel")
 if wheel:
  canvas.draw_texture_rect(wheel,Rect2(o+Vector2(668,318),Vector2(65,65)),false)
 for i in 8:
  var base=o+Vector2(669+i*13,349+i*3)
  canvas.draw_line(base-Vector2(0,7),base+Vector2(0,7),Color("594134"),5,true)
  canvas.draw_circle(base-Vector2(0,4),2.6,Color("c89862"))

static func yard(canvas,box:Rect2):
 var points=PackedVector2Array([box.position+Vector2(18,0),box.position+Vector2(box.size.x-14,0),box.end-Vector2(0,17),box.end-Vector2(19,0),box.position+Vector2(8,box.size.y),box.position+Vector2(0,34)])
 canvas.draw_colored_polygon(points,Color(.39,.31,.20,.42))
 var rng=RandomNumberGenerator.new()
 rng.seed=int(box.position.x*37+box.position.y)
 for i in 94:
  var p=box.position+Vector2(rng.randf_range(14,box.size.x-16),rng.randf_range(10,box.size.y-12))
  canvas.draw_line(p,p+Vector2(rng.randf_range(1,6),rng.randf_range(-2,2)),Color(.29,.22,.14,rng.randf_range(.15,.43)),1,true)

static func porch(canvas,box:Rect2):
 canvas.draw_rect(box.grow(3),Color("503c29"))
 canvas.draw_rect(box,Color("987753"))
 for i in range(6,int(box.size.y),7):
  var y=box.position.y+i
  canvas.draw_line(Vector2(box.position.x,y),Vector2(box.end.x,y),Color("654c34"),1.4)
 for x in [box.position.x+4,box.end.x-4]:
  canvas.draw_line(Vector2(x,box.position.y),Vector2(x,box.end.y),Color("bd9b62"),2)
