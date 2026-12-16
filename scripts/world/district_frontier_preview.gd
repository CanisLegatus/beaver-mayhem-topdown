extends RefCounted

const THEMES=["beaver","neutral","outcast"]
const Layouts=preload("res://scripts/world/layouts.gd")
const SpaceX=preload("res://scripts/world/district_spacex_preview.gd")
const ART="district_frontier/"
const CELL_SIZE=800.0

static func apply(model,theme:String):
 if model.generation!=6 or theme not in THEMES:return
 var candidates:Array=[]
 var offset:int=model.province_offset
 if theme=="neutral":
  for y in range(offset+2,offset+12):candidates.append(Vector2i(offset-1,y))
 else:
  var bases:Array=model.bases.keys()
  bases.sort()
  for id in bases:
   var b=model.bases[id]
   if theme=="beaver" and model.owner_at(b.cell)=="beaver":candidates.append(b.cell+Vector2i(-1,0))
   elif theme=="outcast" and b.cell.x==offset+1:candidates.append(b.cell+Vector2i(-1,0))
 var protected=[model.trump.cell,model.tavern.cell]
 for person in model.investigation.people.values():
  if person.id.begins_with("witness-"):protected.append(person.cell)
 for cell in candidates:
  var origin=Vector2(cell)*CELL_SIZE
  if cell in protected or model.flooded(Rect2(origin,Vector2.ONE*CELL_SIZE)):continue
  if theme=="beaver":
   var south=cell+Vector2i.DOWN
   if south in protected or model.province(south)!=model.province(cell) or model.flooded(Rect2(origin+Vector2(0,CELL_SIZE),Vector2.ONE*CELL_SIZE)):continue
   preload("res://scripts/world/beaver_dam_preview.gd").apply(model,cell)
   return
  if theme=="outcast":
   preload("res://scripts/world/outcast_district_preview.gd").apply(model,cell)
   return
  preload("res://scripts/world/old_hamlet_preview.gd").apply(model,cell)
  return

static func populate(model,cell:Vector2i,o:Vector2,theme:String):
 var data=model.chunks[cell]
 var fallback=theme if theme!="outcast" else model.owner_at(cell)
 model.district_preview={"theme":theme,"zone":model.province(cell),"cell":cell,"origin":o,"spawn":o+Vector2(385,425)}
 data["district_preview"]=true
 data["district_theme"]=theme
 data["district_original"]=fallback
 data.biome="town" if theme=="beaver" else "suburb"
 data.buildings.clear()
 data.props.clear()
 data["district_preview_roads"]=[
  SpaceX.lane(o,[Vector2(0,456),Vector2(140,442),Vector2(252,420),Vector2(385,425),Vector2(494,450),Vector2(630,430),Vector2(800,386)],94),
  SpaceX.lane(o,[Vector2(385,425),Vector2(376,355),Vector2(391,295),Vector2(410,227),Vector2(438,146),Vector2(475,0)],62),
  SpaceX.lane(o,[Vector2(494,450),Vector2(480,530),Vector2(451,590),Vector2(457,688),Vector2(515,800)],62),
 ]
 for setup in [
  [Vector2(54,130),Vector2(240,160),"home",0],
  [Vector2(515,106),Vector2(240,200),"hall",1],
  [Vector2(53,559),Vector2(240,160),"home",2],
 ]:
  var b=model.building(o+setup[0],"house" if setup[2]=="home" else "barn",model.cell_seed(cell,101+setup[3]))
  b.rect.size=setup[1]
  b.form="rectangle"
  b.cells=Layouts.make(b.rect.size,b.form)
  b["frontier_art_role"]=setup[2]
  b["frontier_art_theme"]=theme
  data.buildings.append(b)
 data["district_preview_road_exclusion"]=[Rect2(o+Vector2(5,82),Vector2(337,300)),Rect2(o+Vector2(501,65),Vector2(292,300)),Rect2(o+Vector2(16,525),Vector2(323,265))]
 for spec in [
  [Vector2(30,70),"tree_v3_1",.86],[Vector2(128,70),"tree_v3_0",.78],[Vector2(285,76),"tree_v3_2",.97],
  [Vector2(736,42),"tree_v3_1",.83],[Vector2(329,190),"tree_v3_3",.66],
  [Vector2(761,565),"tree_v3_2",.83],[Vector2(725,725),"tree_v3_0",1.01],[Vector2(590,778),"tree_v3_1",.74],
  [Vector2(20,748),"bush",.82],[Vector2(45,355),"bush",.58],[Vector2(570,680),"bush",.7]
 ]:SpaceX.prop(data,o,spec[0],spec[1],spec[2])
 if theme=="beaver":
  for spec in [[Vector2(548,630),"logs",.83],[Vector2(620,655),"timber",.8],[Vector2(693,670),"stump",.69]]:
   SpaceX.prop(data,o,spec[0],spec[1],spec[2])
 else:
  for spec in [[Vector2(558,604),"well",.74],[Vector2(639,692),"undergrowth",.91]]:
   SpaceX.prop(data,o,spec[0],spec[1],spec[2])

static func settle(game):
 var model=game.level.model
 var preview=model.district_preview
 var cell:Vector2i=preview.cell
 var prefix="citizen-%d-%d-"%[cell.x,cell.y]
 var names={"beaver":["Alder Lockkeeper","Reed Timberwright","Pike Sawkeeper","Hazel"],"neutral":["Agafya","Stepan","Vera"],"outcast":["The Veil Keeper","The Silt Reader","The Drowned Clerk","The Quiet One"]}
 var slots=[Vector2(184,344),Vector2(593,370),Vector2(170,519),Vector2(573,507)]
 if preview.theme=="beaver":
  slots=[Vector2(193,392),Vector2(648,711),Vector2(567,390),Vector2(532,748)]
 elif preview.theme=="neutral":
  slots=[Vector2(213,364),Vector2(647,420)]
  names.neutral=["Агафья","Степан"]
 elif preview.theme=="outcast":
  slots=[Vector2(201,429),Vector2(570,276),Vector2(598,584),Vector2(331,627)]
 for i in slots.size():
  var p=model.investigation.people.get(prefix+str(i),{})
  if p.is_empty():continue
  model.investigation.move_person(p,preview.origin+slots[i])
  p.cell=cell
  p.district=model.investigation.district(cell)
  p.name=names[preview.theme][i]
  p.faction=preview.theme
 for chunk in game.level.loaded.values():
  for npc in chunk.npcs:
   if not npc.case_id.begins_with(prefix):continue
   var resident=model.investigation.people.get(npc.case_id,{})
   if resident.is_empty():continue
   npc.position=resident.position
   npc.configure_person(resident)

static func active_theme(game,data:Dictionary)->String:
 var theme:String=data.get("district_theme","")
 if theme=="outcast":
  if not is_instance_valid(game.strategy) or not game.strategy.state.has_outcast_occupation(game.level.model.province(data.cell)):
   return "neutral"
 return theme

static func draw_ground(canvas,data):
 var o=Vector2(data.cell)*CELL_SIZE
 var theme=active_theme(canvas.game,data)
 var color:Color={"beaver":Color("737455"),"neutral":Color("686d55"),"outcast":Color("2b2830")}[theme]
 for spot in [Rect2(34,106,282,227),Rect2(506,84,274,264),Rect2(36,535,276,204)]:
  var points=PackedVector2Array()
  for i in 28:
   var axis=Vector2.from_angle(i*TAU/28.0)
   var at=spot.get_center()+axis*spot.size*.63*(.96+.04*sin(i*1.7))
   points.append(o+at)
  canvas.draw_colored_polygon(points,Color(color,.74))
 match theme:
  "beaver":
   var pond=o+Vector2(668,575)
   canvas.draw_circle(pond,104,Color("858b55"),true,-1,true)
   canvas.draw_circle(pond,92,Color("426b68"),true,-1,true)
   canvas.draw_circle(pond+Vector2(-8,7),74,Color("526e62"),true,-1,true)
   for i in 12:
    var p=pond+Vector2.from_angle(i*TAU/12)*78
    canvas.draw_line(p,p+Vector2(19,1),Color("88a198"),1.7,true)
  "neutral":
   for i in 6:
    var p=o+Vector2(599+i*16,556+i*6)
    canvas.draw_line(p,p+Vector2(-10,83),Color("56583d"),6,true)
    for j in 5:canvas.draw_circle(p+Vector2(-j*2,j*16),3,Color("838b52"))
  "outcast":
   for i in 10:
    var p=o+Vector2(30+((53+i*73)%720),64+((105+i*47)%680))
    canvas.draw_line(p,p+Vector2(52+sin(i)*43,-22),Color(.64,.62,.7,.14),10,true)

static func texture(theme:String,role:String)->String:
 return ART+theme+"_"+role
