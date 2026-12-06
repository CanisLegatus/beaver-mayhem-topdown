extends RefCounted
# Test district only. This candidate fixes the parcels first, then gives the
# roads, houses and useful props a shared plan. Never applied to normal worlds.
const Layouts=preload("res://scripts/world/layouts.gd")
const SEED=42
const ZONE="zone-4-4"
const VILLAGE=Vector2i(16,16)
const FARM=Vector2i(17,16)
const LABEL="Pine Creek · district preview"

static func apply(model):
 var base=model.bases.get(ZONE,{})
 if model.world_seed!=SEED or model.generation!=6 or base.is_empty() or base.cell!=VILLAGE or model.owner_at(VILLAGE)!="redneck":return
 var story=[model.trump.cell,model.tavern.cell]
 for person in model.investigation.people.values():
  if person.id.begins_with("witness-"):story.append(person.cell)
 if VILLAGE in story or FARM in story or model.flooded(Rect2(Vector2(VILLAGE)*800,Vector2(1600,800))):return
 var origin=Vector2(VILLAGE)*800
 var east=Vector2(FARM)*800
 model.district_preview={"zone":ZONE,"spawn":origin+Vector2(402,443),"origin":origin}
 base["district_preview"]=true
 var village=model.chunks[VILLAGE]
 var farm=model.chunks[FARM]
 for chunk in [village,farm]:
  chunk["district_preview"]=true
  chunk.buildings.clear()
  chunk.props.clear()
  chunk["district_sites"]=[]
 village.biome="suburb"
 farm.biome="field"
 village.buildings.append(house(model,origin+Vector2(80,120),Vector2(200,160),"cottage",11))
 village.buildings.append(house(model,origin+Vector2(480,80),Vector2(240,200),"farmhouse",27))
 village["district_preview_roads"]=[
  lane(origin,[Vector2(50,450),Vector2(350,450),Vector2(650,450),Vector2(800,450)],124),
  lane(origin,[Vector2(350,50),Vector2(350,450),Vector2(350,750)],92)
 ]
 farm["district_preview_roads"]=[
  lane(east,[Vector2(0,450),Vector2(550,450),Vector2(750,450)],124),
  lane(east,[Vector2(550,450),Vector2(550,350)],92)
 ]
 # Reserve the frontage for gardens and pedestrian paths. Without this,
 # the stock 100-unit grid can draw a second parallel street at y=350.
 village["district_preview_road_exclusion"]=[Rect2(origin+Vector2(0,320),Vector2(311,71)),Rect2(origin+Vector2(389,320),Vector2(411,71))]
 farm["district_preview_road_exclusion"]=[
  Rect2(east+Vector2(65,66),Vector2(407,263)),Rect2(east+Vector2(570,106),Vector2(220,227)),
  Rect2(east+Vector2(0,320),Vector2(509,71)),Rect2(east+Vector2(590,320),Vector2(210,71))
 ]
 for data in [
  [Vector2(53,53),"tree_v3_3",1.17], [Vector2(277,42),"tree_v3_2",.95],
  [Vector2(741,54),"tree_v3_3",1.10], [Vector2(767,314),"tree_v3_2",.82],
  [Vector2(36,563),"tree_v3_2",1.0], [Vector2(32,746),"tree_v3_3",.97],
  [Vector2(93,331),"bush",.8], [Vector2(258,327),"bush",.78],
  [Vector2(499,328),"bush",.76], [Vector2(694,326),"bush",.83],
  [Vector2(34,315),"flowers",.78], [Vector2(742,348),"flowers",.8]
 ]:
  prop(village,origin,data[0],data[1],data[2])
 for data in [
  [Vector2(47,73),"tree_v3_2",1.0],[Vector2(30,610),"tree_v3_3",1.07],
  [Vector2(128,752),"tree_v3_2",1.11],[Vector2(721,90),"tree_v3_3",.94],
  [Vector2(689,223),"tractor",1.1],[Vector2(608,186),"cart",.88],
  [Vector2(720,184),"hay",.85],[Vector2(691,177),"hay",.85],
  [Vector2(617,317),"well",.9],[Vector2(738,675),"bush",.88]
 ]:
  prop(farm,east,data[0],data[1],data[2])
 # Leave the sightlines and foot paths empty; no tools sprinkled in the woods.

static func house(model,position:Vector2,size:Vector2,role:String,salt:int)->Dictionary:
 var b=model.building(position,"house",model.cell_seed(VILLAGE,salt))
 b.rect.size=size
 b.form="rectangle"
 b.cells=Layouts.make(size,b.form)
 b["district_role"]=role
 return b

static func lane(origin:Vector2,offsets:Array,width:float)->Dictionary:
 var points=PackedVector2Array()
 for point in offsets:points.append(origin+point)
 return {"points":points,"width":width}

static func prop(chunk:Dictionary,origin:Vector2,at:Vector2,kind:String,scale_value:float):
 chunk.props.append({"position":origin+at,"type":kind,"scale":scale_value,"angle":0.0,"district_preview":true})

static func draw_ground(canvas,data):
 var origin=Vector2(data.cell)*800
 if data.cell==VILLAGE:
  yard(canvas,origin,Rect2(53,99,252,238),Rect2(162,277,36,113))
  yard(canvas,origin,Rect2(460,69,279,269),Rect2(598,277,45,113))
  for at in [Vector2(51,345),Vector2(292,346),Vector2(443,346),Vector2(728,348)]:
   flowerbed(canvas,origin+at)
  asphalt_apron(canvas,origin+Vector2(180,512))
 elif data.cell==FARM:
  field(canvas,origin+Vector2(74,76))
  var farmyard=Rect2(origin+Vector2(513,132),Vector2(235,231))
  canvas.draw_rect(farmyard.grow(6),Color("8b7550"))
  canvas.draw_rect(farmyard,Color("ac9065"))
  var texture=canvas.game.assets.get_texture("road_dirt")
  if texture:canvas.draw_texture_rect(texture,farmyard,true,Color(1.0,.95,.8,.42))
  canvas.draw_rect(Rect2(origin+Vector2(505,351),Vector2(92,36)),Color("aa9471"))
  rail(canvas,origin+Vector2(519,135),origin+Vector2(746,135),7)
  rail(canvas,origin+Vector2(746,143),origin+Vector2(746,351),7)
  rail(canvas,origin+Vector2(520,137),origin+Vector2(520,297),5)

static func yard(canvas,origin:Vector2,lawn:Rect2,path:Rect2):
 lawn.position+=origin;path.position+=origin
 canvas.draw_rect(lawn.grow(3),Color("89955b"))
 var tex=canvas.game.assets.get_texture("ground_redneck")
 if tex:canvas.draw_texture_rect(tex,lawn,true,Color(1.02,1.08,.88))
 else:canvas.draw_rect(lawn,Color("929c65"))
 canvas.draw_rect(path.grow(3),Color("8d795c"))
 canvas.draw_rect(path,Color("c4b38d"))
 var lines=int(path.size.y/15)
 for i in range(lines):canvas.draw_line(path.position+Vector2(2,7+i*15),path.position+Vector2(path.size.x-2,7+i*15),Color("a7987a"),1)
 rail(canvas,Vector2(lawn.position.x,lawn.end.y),Vector2(path.position.x-14,lawn.end.y),3)
 rail(canvas,Vector2(path.end.x+14,lawn.end.y),lawn.end,3)

static func flowerbed(canvas,at:Vector2):
 canvas.draw_rect(Rect2(at-Vector2(8,8),Vector2(71,17)),Color("6d6446"))
 for i in range(7):
  var loc=at+Vector2(i*9,cos(i*1.7)*2)
  canvas.draw_circle(loc,5,Color("5d7544"))
  canvas.draw_circle(loc-Vector2(0,2),2.6,Color("e9ab6e") if i%2==0 else Color("e6c27a"))

static func field(canvas,p:Vector2):
 var rect=Rect2(p,Vector2(387,246))
 canvas.draw_rect(rect.grow(6),Color("867b4d"))
 canvas.draw_rect(rect,Color("937754"))
 for i in range(11):
  var row=Rect2(p+Vector2(12,10+i*20),Vector2(rect.size.x-24,12))
  canvas.draw_rect(row,Color("6d623a"))
  var start=row.position+Vector2(1,5)
  canvas.draw_line(start,start+Vector2(row.size.x-1,0),Color("a6a55e"),4)
  for j in range(25):
   var plant=start+Vector2(5+j*14,cos(j*1.72+i)*2.1)
   canvas.draw_circle(plant,2.1,Color("c4b875") if j%3==0 else Color("82954f"))
 rail(canvas,p+Vector2(-1,2),p+Vector2(rect.size.x,2),12)
 rail(canvas,p+Vector2(-2,2),p+Vector2(-2,rect.size.y),8)

static func rail(canvas,a:Vector2,b:Vector2,steps:int):
 canvas.draw_line(a+Vector2(2,4),b+Vector2(2,4),Color(.20,.17,.10,.26),5)
 canvas.draw_line(a,b,Color("806044"),4)
 canvas.draw_line(a-Vector2(0,1.5),b-Vector2(0,1.5),Color("b69061"),1.4)
 for i in range(steps+1):
  var at=a.lerp(b,float(i)/steps)
  canvas.draw_rect(Rect2(at-Vector2(3,3),Vector2(6,7)),Color("6d4c32"))
  canvas.draw_rect(Rect2(at-Vector2(2,2),Vector2(3,3)),Color("c9a771"))

static func asphalt_apron(canvas,center:Vector2):
 var rect=Rect2(center-Vector2(61,14),Vector2(122,46))
 canvas.draw_rect(rect,Color("969084"))
 for x in range(10,120,21):
  canvas.draw_line(rect.position+Vector2(x,0),rect.position+Vector2(x,46),Color("b5ae9f"),1)
