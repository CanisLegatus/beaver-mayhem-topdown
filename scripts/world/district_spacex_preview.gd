extends RefCounted

const Layouts=preload("res://scripts/world/layouts.gd")
const ZONE="zone-2-2"
const CAMPUS=Vector2i(10,10)
const APRON=Vector2i(11,10)
const CONCRETE=Color("65737c")
const SEAMS=Color("50606b")
const PAINT=Color("d9e8e9")
const SERVICE=Color("86c9da")
const CAUTION=Color("dbb36d")

static func apply(model):
 var base=model.bases.get(ZONE,{})
 if model.world_seed!=42 or model.generation!=6 or base.is_empty() or base.cell!=CAMPUS or model.owner_at(CAMPUS)!="spacex":return
 var story=[model.trump.cell,model.tavern.cell]
 for person in model.investigation.people.values():
  if person.id.begins_with("witness-"):story.append(person.cell)
 if CAMPUS in story or APRON in story or model.flooded(Rect2(Vector2(CAMPUS)*800,Vector2(1600,800))):return
 var o=Vector2(CAMPUS)*800
 var east=Vector2(APRON)*800
 model.district_preview={"zone":ZONE,"theme":"spacex","origin":o,"spawn":o+Vector2(392,455)}
 base["district_preview"]=true
 base["district_theme"]="spacex"
 var core=model.chunks[CAMPUS]
 var apron=model.chunks[APRON]
 for chunk in [core,apron]:
  chunk["district_preview"]=true
  chunk["district_theme"]="spacex"
  chunk.buildings.clear()
  chunk.props.clear()
  chunk["district_sites"]=[]
 core.biome="town"
 apron.biome="field"
 core.buildings.append(building(model,o+Vector2(20,80),Vector2(280,200),"sx_hangar",81))
 core.buildings.append(building(model,o+Vector2(480,100),Vector2(240,200),"sx_lab",83))
 core["district_preview_roads"]=[
  lane(o,[Vector2(50,450),Vector2(350,450),Vector2(650,450),Vector2(800,450)],132),
  lane(o,[Vector2(350,50),Vector2(350,450),Vector2(350,750)],98)
 ]
 apron["district_preview_roads"]=[
  lane(east,[Vector2(0,450),Vector2(550,450),Vector2(750,450)],132),
  lane(east,[Vector2(550,450),Vector2(550,350)],108)
 ]
 # Reserve the forecourts and the real research apron before the underlying
 # grid lays out legacy routes. Only the authored freight entrances go in.
 core["district_preview_road_exclusion"]=[
  Rect2(o+Vector2(5,310),Vector2(305,85)),Rect2(o+Vector2(391,325),Vector2(407,70))
 ]
 apron["district_preview_road_exclusion"]=[
  Rect2(east+Vector2(67,50),Vector2(456,346)),Rect2(east+Vector2(585,50),Vector2(190,346)),
  Rect2(east+Vector2(0,325),Vector2(520,70))
 ]
 for piece in [[Vector2(32,709),"tree_v3_2",.87],[Vector2(760,46),"tree_v3_3",.82],[Vector2(770,114),"tree_v3_2",.68],[Vector2(35,770),"bush",.82]]:
  prop(core,o,piece[0],piece[1],piece[2])
 for piece in [
  [Vector2(670,142),"tech_campus_3",.95],[Vector2(670,225),"tech_campus_3",.95],
  [Vector2(478,125),"tech_campus_0",.77],[Vector2(477,186),"tech_campus_2",.66],
  [Vector2(24,607),"tree_v3_2",.80],[Vector2(752,732),"tree_v3_3",.86]
 ]:
  prop(apron,east,piece[0],piece[1],piece[2])

static func building(model,at:Vector2,size:Vector2,role:String,salt:int)->Dictionary:
 var b=model.building(at,"house",model.cell_seed(CAMPUS,salt))
 b.rect.size=size
 b.form="rectangle"
 b.cells=Layouts.make(size,b.form)
 b["district_role"]=role
 return b

static func lane(o:Vector2,offsets:Array,width:float)->Dictionary:
 var points=PackedVector2Array()
 for p in offsets:points.append(o+p)
 return {"points":points,"width":width}

static func prop(chunk:Dictionary,origin:Vector2,p:Vector2,kind:String,scale_value:float):
 chunk.props.append({"position":origin+p,"type":kind,"scale":scale_value,"angle":0.0,"district_preview":true})

static func draw_ground(canvas,data):
 var o=Vector2(data.cell)*800
 if data.cell==CAMPUS:
  var west=Rect2(o+Vector2(12,66),Vector2(302,340))
  var east=Rect2(o+Vector2(460,84),Vector2(280,324))
  concrete(canvas,west)
  concrete(canvas,east)
  walk(canvas,Rect2(o+Vector2(121,271),Vector2(88,121)))
  walk(canvas,Rect2(o+Vector2(576,302),Vector2(88,91)))
  for x in [57.0,265.0,495.0,710.0]:
   lamp(canvas,o+Vector2(x,382))
  paint_label(canvas,o+Vector2(37,315),"01 / HANGAR",CAUTION)
  paint_label(canvas,o+Vector2(488,345),"02 / MATERIALS LAB",SERVICE)
  crossing(canvas,o+Vector2(618,397))
  # Paved, walkable transition from road to the existing control HQ entrance.
  concrete(canvas,Rect2(o+Vector2(108,501),Vector2(176,143)))
  canvas.draw_line(o+Vector2(190,507),o+Vector2(190,522),SERVICE,3)
 elif data.cell==APRON:
  calibration_yard(canvas,o)

static func concrete(canvas,r:Rect2):
 canvas.draw_rect(r.grow(6),Color("404c54"))
 canvas.draw_rect(r,CONCRETE)
 canvas.draw_rect(r.grow(-3),Color("aebfc2"),false,1.0)
 for x in range(54,int(r.size.x),54):
  canvas.draw_line(r.position+Vector2(x,0),r.position+Vector2(x,r.size.y),SEAMS,1)
 for y in range(51,int(r.size.y),51):
  canvas.draw_line(r.position+Vector2(0,y),r.position+Vector2(r.size.x,y),SEAMS,1)
 for i in range(12):
  var loc=r.position+Vector2(13+fposmod(i*113.17,maxf(1.0,r.size.x-22)),12+fposmod(i*39.65,maxf(1.0,r.size.y-18)))
  canvas.draw_line(loc,loc+Vector2(12+(i%3)*3,0),Color(.20,.27,.31,.16),1)

static func walk(canvas,r:Rect2):
 canvas.draw_rect(r,Color("798991"))
 for offset in [4.0,r.size.x-4.0]:
  canvas.draw_line(r.position+Vector2(offset,0),r.position+Vector2(offset,r.size.y),SERVICE,1.7)
 for y in range(16,int(r.size.y),19):
  var at=r.position+Vector2(r.size.x*.5,y)
  canvas.draw_line(at-Vector2(6,0),at+Vector2(6,0),Color(PAINT,.52),1.5)

static func crossing(canvas,at:Vector2):
 for x in range(-24,28,8):
  canvas.draw_rect(Rect2(at+Vector2(x,0),Vector2(4,17)),Color(PAINT,.8))

static func paint_label(canvas,at:Vector2,label:String,tint:Color):
 var width=minf(163,label.length()*7.7+13.0)
 canvas.draw_rect(Rect2(at-Vector2(4,11),Vector2(width,17)),Color("394a54"))
 canvas.draw_string(ThemeDB.fallback_font,at+Vector2(3,1),label,HORIZONTAL_ALIGNMENT_LEFT,int(width)-4,11,tint)

static func lamp(canvas,at:Vector2):
 canvas.draw_rect(Rect2(at-Vector2(4,3),Vector2(8,7)),Color("38434b"))
 canvas.draw_circle(at,2.1,Color("b1edf0"))

static func calibration_yard(canvas,o:Vector2):
 var field=Rect2(o+Vector2(76,68),Vector2(661,300))
 concrete(canvas,field)
 var center=o+Vector2(293,218)
 # In-world paint: an open test area, not an actual navigation or launch system.
 canvas.draw_circle(center,111,Color("546671"))
 canvas.draw_circle(center,103,Color("637581"))
 canvas.draw_arc(center,100,0,TAU,104,Color(PAINT,.85),2.3,true)
 for i in range(16):
  var angle=float(i)*TAU/16.0
  var axis=Vector2.from_angle(angle)
  canvas.draw_line(center+axis*91,center+axis*104,Color(CAUTION,.82),2.1,true)
 canvas.draw_arc(center,37,0,TAU,48,Color(PAINT,.54),1.5,true)
 canvas.draw_line(center-Vector2(17,0),center+Vector2(17,0),PAINT,2)
 canvas.draw_line(center-Vector2(0,17),center+Vector2(0,17),PAINT,2)
 paint_label(canvas,o+Vector2(103,91),"TEST APRON / 03",CAUTION)
 paint_label(canvas,o+Vector2(245,344),"CALIBRATION",SERVICE)
 var equipment=Rect2(o+Vector2(615,107),Vector2(98,189))
 canvas.draw_rect(equipment,Color("52636b"))
 canvas.draw_rect(equipment,Color(SERVICE,.58),false,2)
 canvas.draw_line(o+Vector2(615,194),o+Vector2(713,194),Color(SERVICE,.46),1.5)
 paint_label(canvas,o+Vector2(621,317),"POWER",SERVICE)
 var staging=Rect2(o+Vector2(433,102),Vector2(83,131))
 canvas.draw_rect(staging,Color("566b76"))
 canvas.draw_rect(staging,Color(CAUTION,.75),false,1.5)
 paint_label(canvas,o+Vector2(439,249),"STAGING",CAUTION)
 walk(canvas,Rect2(o+Vector2(510,330),Vector2(78,66)))
 for x in range(101,730,45):
  lamp(canvas,o+Vector2(x,359))
