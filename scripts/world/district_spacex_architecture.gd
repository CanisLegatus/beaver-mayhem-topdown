extends RefCounted
## The two SpaceX pilot buildings. Plans contain only data; worker-thread
## navigation sees exactly the same walls and furniture as the visible rooms.
const Layouts=preload("res://scripts/world/layouts.gd")
const INK=Color("222e34")
const FRAME=Color("53666e")
const ILLUM=Color("8fe9e7")
const SAFETY=Color("e6b665")
const FONT_SIZE=12

static func supported(info:Dictionary)->bool:
 var role:String=info.get("district_role","")
 var size:Vector2=info.rect.size
 var expected=Vector2(280,200) if role=="sx_hangar" else Vector2(240,200)
 return role in ["sx_hangar","sx_lab"] and size==expected and info.get("form","")=="rectangle" and info.get("cells",[]).size()==int(size.x/40)*int(size.y/40)

static func piece(type:String,rect:Rect2)->Dictionary:
 return {"rect":rect,"type":type}

static func plan(info:Dictionary)->Dictionary:
 var size:Vector2=info.rect.size
 var door:Vector2=Layouts.door(info)
 var hangar:bool=info.district_role=="sx_hangar"
 var gap=59.0 if hangar else 48.0
 var walls=[Rect2(0,0,size.x,9),Rect2(0,9,9,size.y-9),Rect2(size.x-9,9,9,size.y-9),
  Rect2(9,size.y-9,door.x-gap-9,9),Rect2(door.x+gap,size.y-9,size.x-door.x-gap-9,9)]
 var dividers=[]
 var rooms=[]
 var props=[]
 if hangar:
  rooms=[{"rect":Rect2(9,9,72,182),"surface":"assembly"},
   {"rect":Rect2(81,9,118,182),"surface":"maneuver"},
   {"rect":Rect2(199,9,72,182),"surface":"service"}]
  props=[piece("bench",Rect2(13,13,57,29)),piece("cargo",Rect2(13,88,28,34)),
   piece("sensor",Rect2(13,146,37,29)),piece("cabinet",Rect2(224,14,39,26)),
   piece("cart",Rect2(237,84,29,39)),piece("bench",Rect2(223,154,42,29))]
 else:
  # Glass partitions give the clean bench and analysis bay their own rooms,
  # without a doorway narrower than a 40-unit navigation point plus padding.
  dividers=[Rect2(91,9,8,66),Rect2(91,151,8,40),Rect2(182,96,49,7)]
  rooms=[{"rect":Rect2(9,9,82,182),"surface":"analysis"},
   {"rect":Rect2(99,9,132,87),"surface":"clean"},
   {"rect":Rect2(99,103,132,88),"surface":"airlock"}]
  props=[piece("console",Rect2(13,13,62,28)),piece("seating",Rect2(14,142,27,42)),
   piece("hood",Rect2(112,12,65,27)),piece("cabinet",Rect2(201,14,25,42)),
   piece("display",Rect2(199,152,27,34))]
 walls.append_array(dividers)
 return {"architecture":"spacex","hangar":hangar,"door":door,"walls":walls,"dividers":dividers,"rooms":rooms,"furniture":props}

static func stripe(c,r:Rect2,primary:Color=SAFETY):
 c.draw_rect(r,INK)
 for i in range(ceili(r.size.x/8.0)):
  var x=r.position.x+float(i)*8.0
  var left=minf(4.0,r.end.x-x)
  if left>0.0:c.draw_rect(Rect2(x,r.position.y,left,r.size.y),primary)

static func plaque(c,at:Vector2,text:String,font_size:int=FONT_SIZE,ink:Color=Color("e3eded")):
 c.draw_string(ThemeDB.fallback_font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,ink)

static func floor_zone(c,r:Rect2,surface:String):
 var swatches={"assembly":Color("596970"),"maneuver":Color("43545a"),
  "service":Color("586367"),"analysis":Color("354f58"),"clean":Color("a8b8b8"),"airlock":Color("667c81")}
 var tint:Color=swatches[surface]
 c.draw_rect(r,tint)
 var clean=surface=="clean"
 var pitch=16.0 if clean else 24.0
 for i in range(1,ceili(r.size.x/pitch)):
  var x=r.position.x+i*pitch
  c.draw_line(Vector2(x,r.position.y),Vector2(x,r.end.y),tint.darkened(.11),1)
 for i in range(1,ceili(r.size.y/pitch)):
  var y=r.position.y+i*pitch
  c.draw_line(Vector2(r.position.x,y),Vector2(r.end.x,y),tint.darkened(.11),1)
 if clean:c.draw_rect(r.grow(-3),Color("c4d2d0"),false,1)
 if surface=="analysis":
  c.draw_rect(Rect2(r.position+Vector2(6,68),Vector2(65,49)),Color("28434e"))
  c.draw_rect(Rect2(r.position+Vector2(7,69),Vector2(63,47)),Color("496e75"),false,1)
 if surface=="airlock":
  c.draw_rect(Rect2(Vector2(111,157),Vector2(57,30)),Color("465a64"))
  for x in range(117,165,4):
   c.draw_line(Vector2(x,160),Vector2(x,184),Color("5d747d"),1)

static func draw_interior(building,style:Dictionary):
 var s:Vector2=building.data.rect.size
 var shell=Rect2(Vector2.ZERO,s)
 building.draw_rect(Rect2(Vector2(3,5),s).grow(3),Color(0.06,0.12,0.17,0.45))
 building.draw_rect(shell,INK)
 for room in style.rooms:
  floor_zone(building,room.rect,room.surface)
 var x:float=style.door.x
 if style.hangar:
  for lane in [80.0,199.0]:
   for i in range(8):
    var y=23.0+i*19.0
    building.draw_line(Vector2(lane,y),Vector2(lane,y+10.0),SAFETY,2)
  for y in [56.0,107.0,158.0]:
   building.draw_polyline(PackedVector2Array([Vector2(x-8,y+7),Vector2(x,y),Vector2(x+8,y+7)]),Color("72898b"),2,true)
  plaque(building,Vector2(92,35),"01 / CLEAR",11,Color("d4ddd8"))
  plaque(building,Vector2(15,76),"ASSEMBLY",9,Color("c3d0ca"))
  plaque(building,Vector2(203,73),"SERVICE",9,Color("c3d0ca"))
 else:
  for y in [48.0,76.0,103.0,130.0]:
   building.draw_line(Vector2(104,y),Vector2(108,y),ILLUM,1)
  plaque(building,Vector2(15,58),"ANALYSIS",9,Color("c0d8d6"))
  plaque(building,Vector2(117,59),"CLEAN BENCH",10,Color("31484d"))
  plaque(building,Vector2(111,143),"DECON",10,Color("c8d7d6"))
 for item in building.furniture:
  draw_prop(building,item)
 for wall in building.walls:
  var is_glass=wall in building.dividers
  building.draw_rect(wall,INK)
  building.draw_rect(wall.grow(-1),Color("7aadad") if is_glass else FRAME)
  if wall.size.x>wall.size.y:
   building.draw_line(wall.position+Vector2(2,2),Vector2(wall.end.x-2,wall.position.y+2),Color("c0cdca"),1)
  else:
   building.draw_line(wall.position+Vector2(2,2),Vector2(wall.position.x+2,wall.end.y-2),Color("c0cdca"),1)
 stripe(building,Rect2(x-37,s.y-6,74,5),SAFETY if style.hangar else ILLUM)
 for side in [-1,1]:
  var mark=Vector2(x+side*(59 if style.hangar else 48),s.y-4)
  building.draw_circle(mark,3,SAFETY if style.hangar else ILLUM)

static func draw_prop(c,item:Dictionary):
 var r:Rect2=item.rect
 var p=r.position
 var center=r.get_center()
 c.draw_rect(Rect2(p+Vector2(3,4),r.size),Color(0.035,0.085,0.105,0.48))
 c.draw_rect(r,INK)
 c.draw_rect(r.grow(-2),Color("687d82"))
 var end=r.end
 match item.type:
  "bench","console","display":
   var monitor=Rect2(p+Vector2(4,4),Vector2(r.size.x-8,maxf(9.0,r.size.y*.32)))
   c.draw_rect(monitor,Color("253e49"))
   c.draw_rect(monitor.grow(-2),Color("4c929a"))
   c.draw_line(monitor.get_center()+Vector2(-monitor.size.x*.29,0),monitor.get_center()+Vector2(monitor.size.x*.28,0),ILLUM,1)
   for i in range(maxi(2,int(r.size.x/10.0))):
    c.draw_circle(p+Vector2(6+i*7,end.y-p.y-6),1.2,SAFETY if i==1 else Color("add3d0"))
   c.draw_line(Vector2(p.x+3,end.y-2),end-Vector2(3,2),Color("344a53"),2)
  "cargo","cabinet":
   var lid=Rect2(p+Vector2(3,3),r.size-Vector2(6,6))
   c.draw_rect(lid,Color("829091") if item.type=="cabinet" else Color("a99d76"))
   c.draw_rect(lid,Color("465957"),false,1)
   for yy in [lid.position.y+5,lid.end.y-5]:
    c.draw_line(Vector2(lid.position.x+1,yy),Vector2(lid.end.x-1,yy),FRAME,2)
   c.draw_rect(Rect2(center-Vector2(5,2),Vector2(10,4)),INK)
  "sensor":
   c.draw_rect(r.grow(-3),Color("b1bebd"))
   c.draw_arc(center,10,0,TAU,20,Color("425e65"),3,true)
   c.draw_circle(center,4,Color("5da7ae"))
   for ox in [-1,1]:
    c.draw_rect(Rect2(center+Vector2(ox*13-2,-10),Vector2(4,20)),INK)
  "cart":
   c.draw_rect(r.grow(-4),Color("ad8551"))
   for y in [p.y+9,end.y-9]:
    c.draw_line(Vector2(p.x+5,y),Vector2(end.x-5,y),Color("d9b271"),2)
   c.draw_rect(Rect2(center-Vector2(4,5),Vector2(8,10)),FRAME)
   for dx in [-1,1]:
    for dy in [-1,1]:
     c.draw_circle(center+Vector2(dx*(r.size.x*.5-3),dy*(r.size.y*.5-5)),2.5,INK)
  "hood":
   c.draw_rect(r.grow(-2),Color("d3dcdb"))
   c.draw_rect(Rect2(p+Vector2(5,5),Vector2(r.size.x-10,13)),Color("4c6c72"))
   c.draw_line(p+Vector2(7,7),Vector2(end.x-7,p.y+7),ILLUM,1)
   for i in range(4):
    var vial=p+Vector2(12+i*9,13)
    c.draw_circle(vial,2,Color("aae3d2") if i%2==0 else Color("e4b46e"))
  "seating":
   c.draw_rect(r.grow(-3),Color("4f8d91"))
   c.draw_line(Vector2(p.x+4,center.y),Vector2(end.x-4,center.y),INK,2)
   c.draw_line(p+Vector2(5,4),Vector2(p.x+5,end.y-4),Color("7bb8b6"),2)

static func draw_roof(roof,size:Vector2,style:Dictionary):
 var r=Rect2(Vector2.ZERO,size)
 roof.draw_rect(Rect2(Vector2(7,10),size).grow(2),Color(0.07,0.13,0.16,0.36))
 roof.draw_rect(r.grow(2),INK)
 roof.draw_rect(r,Color("74868c"))
 if style.hangar:
  roof.draw_rect(r.grow(-9),Color("91a0a4"))
  # Alternating folded seams and continuous skylight read as one arched bay.
  for x in range(13,int(size.x)-10,12):
   roof.draw_rect(Rect2(float(x),10,1.5,size.y-22),Color("66797e"))
   roof.draw_rect(Rect2(float(x)+2,10,1.0,size.y-22),Color("aebbbd"))
  roof.draw_rect(Rect2(10,111,size.x-20,50),Color("687a80"))
  roof.draw_rect(Rect2(10,111,size.x-20,3),Color("a9b5b6"))
  for i in range(6):
   var skylight=Rect2(19.0+i*41.0,58,33,25)
   roof.draw_rect(skylight.grow(2),Color("3b535d"))
   roof.draw_rect(skylight,Color("5d8793"))
   roof.draw_line(skylight.position+Vector2(3,5),Vector2(skylight.end.x-3,skylight.position.y+5),Color("8fbfc5"),1.5,true)
  plaque(roof,Vector2(23,146),"HANGAR 01",25)
  plaque(roof,Vector2(179,142),"ASSEMBLY",11,Color("c4dddd"))
 else:
  roof.draw_rect(r.grow(-8),Color("b2bebd"))
  roof.draw_rect(Rect2(13,14,86,143),Color("859da1"))
  roof.draw_rect(Rect2(19,20,74,130),Color("485f69"))
  for i in range(5):
   var frame=Rect2(23,24.0+i*25.0,66,21)
   roof.draw_rect(frame,Color("6d929b"))
   roof.draw_rect(Rect2(frame.position+Vector2(3,3),Vector2(60,4)),Color("a7c7c9"))
   roof.draw_line(Vector2(58,frame.position.y),Vector2(58,frame.end.y),Color("405b65"),1)
  roof.draw_rect(Rect2(110,66,116,76),Color("9eafaf"))
  roof.draw_rect(Rect2(112,68,112,72),Color("58777c"),false,1)
  roof.draw_line(Vector2(118,87),Vector2(218,87),Color("d8e2de"),1)
  plaque(roof,Vector2(119,109),"MATERIALS",16,Color("283d46"))
  plaque(roof,Vector2(119,130),"LAB / 02",15,Color("294b56"))
  fan(roof,Vector2(194,43))
  fan(roof,Vector2(159,43))
 var x:float=style.door.x
 stripe(roof,Rect2(x-47,size.y-13,94,5),SAFETY if style.hangar else ILLUM)
 roof.draw_rect(Rect2(x-55,size.y-7,110,7),Color("344b54"))
 roof.draw_line(Vector2(x-44,size.y-3),Vector2(x+44,size.y-3),SAFETY if style.hangar else ILLUM,2)
 for xx in [5,size.x-5]:
  roof.draw_rect(Rect2(float(xx)-2.5,6,5,size.y-12),FRAME)
 roof.draw_line(Vector2(7,6),Vector2(size.x-7,6),Color("c1caca"),2)

static func fan(c,p:Vector2):
 c.draw_rect(Rect2(p-Vector2(15,15),Vector2(30,30)),Color("6d8085"))
 c.draw_rect(Rect2(p-Vector2(13,13),Vector2(26,26)),Color("9ba9a9"))
 c.draw_circle(p,10,Color("2e4750"))
 for i in range(4):
  var direction=Vector2.from_angle(i*TAU/4.0)
  c.draw_line(p+direction*2,p+direction*8+direction.orthogonal()*2,Color("94a6aa"),3,true)
 c.draw_circle(p,2,Color("bfcecb"))

static func draw_exterior(building,style:Dictionary):
 var s:Vector2=building.data.rect.size
 building.draw_rect(Rect2(Vector2(3,5),s).grow(3),Color(0.06,0.12,0.17,0.45))
 building.draw_rect(Rect2(Vector2.ZERO,s),INK)
 var x:float=style.door.x
 stripe(building,Rect2(x-37,s.y-6,74,5),SAFETY if style.hangar else ILLUM)
 for side in [-1,1]:
  var mark=Vector2(x+side*(59 if style.hangar else 48),s.y-4)
  building.draw_circle(mark,3,SAFETY if style.hangar else ILLUM)
