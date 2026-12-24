extends RefCounted

const Layouts=preload("res://scripts/world/layouts.gd")
const Timber=preload("res://scripts/world/district_lumber_architecture.gd")
const ART="district_outcast/"
const KEYS=["floor_stone","floor_wood","floor_workshop","crate",ART+"altar",ART+"desk",ART+"bunk",ART+"basin"]

static func piece(key:String,x:float,y:float,w:float,h:float)->Dictionary:
 return {"type":key,"rect":Rect2(x,y,w,h)}

static func room(key:String,x:float,y:float,w:float,h:float)->Dictionary:
 return {"surface":key,"rect":Rect2(x,y,w,h)}

static func plan(info:Dictionary)->Dictionary:
 var size:Vector2=info.rect.size
 var role:String=info.outcast_role
 var door=Layouts.door(info)
 var gap=47.0
 var walls=[Rect2(0,0,size.x,9),Rect2(0,9,9,size.y-9),Rect2(size.x-9,9,9,size.y-9),
  Rect2(9,size.y-9,door.x-gap-9,9),Rect2(door.x+gap,size.y-9,size.x-door.x-gap-9,9)]
 var dividers=[]
 var rooms=[]
 var props=[]
 var lamps=[]
 match role:
  "lodge":
   dividers=[Rect2(99,9,8,90),Rect2(9,99,15,8),Rect2(82,99,25,8)]
   rooms=[room("plank",9,9,90,90),room("ash",107,9,124,80),room("plank",9,107,222,84),room("plank",107,89,124,18)]
   props=[piece(ART+"bunk",16,18,33,49),piece("wardrobe",67,15,23,29),piece("stove",192,19,32,28),
    piece("table",168,111,42,30),piece("chair",189,150,19,18)]
   lamps=[Vector2(74,76),Vector2(181,65)]
  "archive":
   dividers=[Rect2(83,9,8,75)]
   rooms=[room("stacks",9,9,74,127),room("mosaic",91,9,140,142),room("stacks",9,136,82,15)]
   props=[piece("wardrobe",17,15,42,25),piece("wardrobe",17,49,42,25),piece(ART+"desk",139,25,68,34),piece("chair",173,65,21,19),
    piece("crate",17,107,29,25)]
   lamps=[Vector2(47,94),Vector2(207,87)]
  "chapel":
   rooms=[room("ash",9,9,262,182),room("slate",93,14,97,177)]
   props=[piece(ART+"altar",94,22,92,42),piece(ART+"basin",24,43,43,31),piece("bar",24,112,47,19),
    piece("bar",208,112,48,19),piece("bar",24,147,47,19),piece("bar",208,147,48,19)]
   lamps=[Vector2(82,24),Vector2(198,24),Vector2(37,92),Vector2(239,92)]
 walls.append_array(dividers)
 return {"architecture":"outcast_district","role":role,"door":door,"walls":walls,"dividers":dividers,"rooms":rooms,"furniture":props,"lamps":lamps}

static func draw_interior(building,style:Dictionary,occupied:bool):
 var shell=Rect2(Vector2.ZERO,building.data.rect.size)
 var t=building.textures
 building.draw_rect(shell.grow(5),Color(.06,.08,.08,.34))
 building.draw_rect(shell,Color("282b30"))
 for bay in style.rooms:
  var r:Rect2=bay.rect
  if occupied:draw_living_floor(building,r,bay.surface,t)
  else:Timber.plank(building,r,t.get("floor_wood"),Color("baa589"),Color("776b55"))
 for item in building.furniture:
  var r:Rect2=item.rect
  var key:String=item.type
  if not occupied and key.begins_with(ART):key="bed" if key.ends_with("bunk") else "table"
  if occupied:
   key={"stove":ART+"basin","bed":ART+"bunk","console":ART+"desk","counter":ART+"desk","sensor":ART+"basin","logs":ART+"bunk","workbench":ART+"desk","sawmill_machine":ART+"altar","wardrobe":ART+"bunk","table":ART+"desk","chair":ART+"bunk","crate":ART+"basin","bar":ART+"bunk"}.get(key,key)
  building.draw_rect(Rect2(r.position+Vector2(3,4),r.size),Color(.08,.11,.08,.42))
  if occupied and key.begins_with("district_hamlet/"):
   key=ART+("bunk" if key.ends_with("bed") else "basin" if key.ends_with("stove") else "desk")
  if t.has(key):
   if occupied and item.type=="bar":
    building.draw_set_transform(r.get_center(),PI/2)
    building.draw_texture_rect(t[key],Rect2(-Vector2(r.size.y,r.size.x)*.5,Vector2(r.size.y,r.size.x)),false,Color("aebeb5"))
    building.draw_set_transform(Vector2.ZERO)
   else:building.draw_texture_rect(t[key],r.grow(1),false)
  else:building.draw_rect(r,Color("626765"))
 for r in building.walls:
  if occupied:draw_rib_wall(building,r)
  else:
   building.draw_rect(r.grow(1),Color("222629"))
   building.draw_rect(r.grow(-1),Color("8f8170"))
 var door:Vector2=style.door
 if occupied:
  for sign_value in [-1,1]:
   var side:float=float(sign_value)
   var start=door+Vector2(side*44,-5)
   var tendril=PackedVector2Array([start,start+Vector2(-side*4,11),start+Vector2(-side*13,19),start+Vector2(-side*20,20)])
   building.draw_polyline(tendril,Color("141918"),9,true)
   building.draw_polyline(tendril,Color("606b57"),3,true)
  for point in style.lamps:
   building.draw_circle(point,19,Color(.42,.85,.58,.075),true,-1,true)
   building.draw_circle(point,12,Color(.37,.80,.52,.11),true,-1,true)
   building.draw_circle(point,4,Color("3c5745"),true,-1,true)
   building.draw_circle(point+Vector2(-1,-1),2,Color("b1e6b6"),true,-1,true)
 else:building.draw_line(door-Vector2(34,3),door+Vector2(34,-3),Color("baa789"),3)

static func draw_living_floor(canvas,r:Rect2,kind:String,assets:Dictionary):
 var palette:Array={
  "plank":["858777","29332b","3a5549"],"ash":["8b9780","303e29","486139"],
  "stacks":["728386","1f3535","476b6b"],"mosaic":["838f85","293d3b","557578"],
  "slate":["73998a","19332f","639888"]
 }[kind]
 Timber.plank(canvas,r,assets.get("floor_stone"),Color(palette[0]),Color(palette[1]))
 canvas.draw_rect(r,Color(Color(palette[1]),.31))
 var rng=RandomNumberGenerator.new()
 rng.seed=kind.hash()
 for i in maxi(4,int(r.get_area()/1120)):
  var p=r.position+Vector2(rng.randf_range(3,r.size.x-3),rng.randf_range(3,r.size.y-3))
  var q=(p+Vector2(rng.randf_range(-24,27),rng.randf_range(4,22))).clamp(r.position+Vector2.ONE*2,r.end-Vector2.ONE*2)
  var mid=p.lerp(q,.55)+Vector2(4,0)
  mid=mid.clamp(r.position+Vector2.ONE*2,r.end-Vector2.ONE*2)
  canvas.draw_polyline(PackedVector2Array([p,mid,q]),Color(.055,.105,.08,.65),3.7,true)
  canvas.draw_polyline(PackedVector2Array([p,mid,q]),Color(Color(palette[2]),.76),1.35,true)
  if i%4==0:canvas.draw_circle(p,1.8,Color(Color(palette[2]).lightened(.28),.72),true,-1,true)

static func draw_rib_wall(canvas,wall:Rect2):
 var horizontal=wall.size.x>wall.size.y
 var axis=Vector2.RIGHT if horizontal else Vector2.DOWN
 var cross=axis.orthogonal()
 var length=wall.size.x if horizontal else wall.size.y
 var center=wall.get_center()
 var base=center-axis*length*.5
 canvas.draw_rect(wall.grow(1),Color("151d1b"))
 canvas.draw_line(base,base+axis*length,Color("45544a"),7,true)
 for i in range(5,int(length)-3,9):
  var p=base+axis*i
  canvas.draw_line(p-cross*3.5,p+axis*4+cross*3,Color("859389").darkened((i%5)*.043),2.1,true)
  if i%4==0:canvas.draw_circle(p+cross*2,1.5,Color("8b9b66"),true,-1,true)

static func draw_roof(roof,size:Vector2,style:Dictionary,bank,occupied:bool):
 var texture=bank.get_texture(ART+style.role) if occupied else null
 var bounds=Rect2(Vector2.ZERO,size)
 if texture:
  var outer=bounds.grow_individual(24,22,24,16)
  roof.draw_texture_rect(texture,Rect2(outer.position+Vector2(4,8),outer.size),false,Color(.045,.065,.060,.5))
  roof.draw_texture_rect(texture,outer,false)
  return
 Timber.draw_roof(roof,size,{"farm":false,"door":style.door},bank.get_texture("roof_v3_2"))

# Unoccupied shell: occupied opaque roofs previously did not draw a floor at all.
static func draw_exterior(building,style:Dictionary):
 var shell=Rect2(Vector2.ZERO,building.data.rect.size)
 building.draw_rect(shell.grow(5),Color(.06,.08,.08,.34))
 building.draw_rect(shell,Color("282b30"))
 var door:Vector2=style.door
 building.draw_line(door-Vector2(34,3),door+Vector2(34,-3),Color("baa789"),3)
