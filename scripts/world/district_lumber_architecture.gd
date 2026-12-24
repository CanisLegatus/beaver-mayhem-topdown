extends RefCounted
## The two authored floorplans for the opt-in lumber district.
## Geometry is plain data: chunk streaming can prepare it on a worker.
const Layouts=preload("res://scripts/world/layouts.gd")

static func supported(info:Dictionary)->bool:
 var role:String=info.get("district_role","")
 var size:Vector2=info.rect.size
 var minimum=Vector2(200,160) if role=="cottage" else Vector2(240,200)
 return role in ["cottage","farmhouse"] and info.get("form","")=="rectangle" and size.x>=minimum.x and size.y>=minimum.y and not info.get("cells",[]).is_empty()

static func plan(info:Dictionary)->Dictionary:
 var size:Vector2=info.rect.size
 var door=Layouts.door(info)
 var farm=info.district_role=="farmhouse"
 var opening=47 if farm else 59
 var walls=[Rect2(0,0,size.x,9),Rect2(0,0,9,size.y),Rect2(size.x-9,0,9,size.y),
  Rect2(0,size.y-9,door.x-opening,9),Rect2(door.x+opening,size.y-9,size.x-door.x-opening,9)]
 var splits=[]
 var rooms=[]
 var props=[]
 var rugs=[]
 var lights=[]
 if farm:
  # Narrow bedroom and broad eat-in kitchen; the open center is a real aisle.
  splits=[Rect2(94,9,8,66),Rect2(94,137,8,size.y-146),Rect2(175,99,size.x-184,8)]
  rooms=[{"rect":Rect2(9,9,85,size.y-18),"surface":"washed_pine"},
   {"rect":Rect2(102,9,size.x-111,90),"surface":"gray_tile"},
   {"rect":Rect2(102,107,size.x-111,size.y-116),"surface":"warm_oak"}]
  props=[piece("bed",Rect2(14,15,32,49)),piece("wardrobe",Rect2(15,100,23,29)),
   piece("stove",Rect2(size.x-38,17,24,28)),piece("table",Rect2(size.x-60,size.y-69,43,38))]
  rugs=[{"rect":Rect2(22,76,45,17),"accent":Color("9e7756")},{"rect":Rect2(size.x-75,size.y-78,63,56),"accent":Color("ae754b")}]
  lights=[Vector3(43,5,0),Vector3(size.x-52,5,0),Vector3(size.x-5,size.y-58,1),Vector3(5,72,-1)]
 else:
  # Two rooms with a wide cased opening rather than a copy of the farm plan.
  splits=[Rect2(80,9,8,70)]
  rooms=[{"rect":Rect2(9,9,71,100),"surface":"washed_pine"},
   {"rect":Rect2(88,9,size.x-97,size.y-18),"surface":"warm_oak"},
   {"rect":Rect2(9,109,79,size.y-118),"surface":"warm_oak"}]
  props=[piece("bed",Rect2(13,16,30,44)),piece("wardrobe",Rect2(14,81,22,30)),
   piece("stove",Rect2(size.x-36,15,23,27)),piece("chair",Rect2(size.x-36,84,24,30))]
  rugs=[{"rect":Rect2(18,119,51,21),"accent":Color("9a6250")},{"rect":Rect2(size.x-77,58,57,20),"accent":Color("526b5c")}]
  lights=[Vector3(45,5,0),Vector3(size.x-54,5,0),Vector3(size.x-5,66,1),Vector3(5,65,-1)]
 walls.append_array(splits)
 return {"farm":farm,"door":door,"walls":walls,"dividers":splits,"rooms":rooms,"furniture":props,"rugs":rugs,"windows":lights}

static func piece(type:String,rect:Rect2)->Dictionary:
 return {"rect":rect,"type":type}

static func draw_interior(building,style:Dictionary,shell_only:=false):
 var s:Vector2=building.data.rect.size
 var t=building.textures
 var shell=Rect2(Vector2.ZERO,s)
 building.draw_rect(shell.grow(6),Color(0.08,.06,.035,.16))
 building.draw_rect(shell,Color("584435"))
 if shell_only:
  draw_porch(building,style,t.get("floor_workshop"))
  return
 for room in style.rooms:
  var r:Rect2=room.rect
  match room.surface:
   "washed_pine":
    plank(building,r,t.get("floor_wood"),Color("c4bcb0"),Color("ac8e75"))
   "warm_oak":
    plank(building,r,t.get("floor_wood"),Color("e9be8f"),Color("a36c48"))
   "gray_tile":
    tile(building,r)
 for rug in style.rugs:draw_rug(building,rug.rect,rug.accent)
 for item in building.furniture:
  var rect:Rect2=item.rect
  building.draw_rect(Rect2(rect.position+Vector2(2,3),rect.size),Color(.14,.08,.04,.45))
  if t.has(item.type):building.draw_texture_rect(t[item.type],rect.grow(2),false)
 for rect in building.walls:
  building.draw_rect(rect.grow(1),Color("3c2c26"))
  building.draw_rect(rect.grow(-1),Color("a88366" if style.farm else "b99574"))
  if rect.size.x>rect.size.y:
   building.draw_line(rect.position+Vector2(2,2),Vector2(rect.end.x-2,rect.position.y+2),Color("e2be94"),2)
 for window in style.windows:
  var p=Vector2(window.x,window.y)
  var is_side:bool=window.z!=0
  var rail=Vector2(0,1) if is_side else Vector2(1,0)
  building.draw_line(p-rail*12,p+rail*12,Color("473b2d"),7)
  building.draw_line(p-rail*10,p+rail*10,Color("ccae7f"),4)
  building.draw_line(p-rail*8,p+rail*8,Color("e3bf7b"),2)
  var inwards=Vector2(-window.z,0) if is_side else Vector2(0,1)
  building.draw_line(p+inwards*5-rail*7,p+inwards*5+rail*7,Color(1.0,.76,.39,.42),2)
 draw_porch(building,style,t.get("floor_workshop"))

static func plank(canvas,r:Rect2,tex,tint:Color,underlay:Color):
 canvas.draw_rect(r,underlay)
 if tex:canvas.draw_texture_rect_region(tex,r,Rect2(r.position*2.15,r.size*2.15),tint,false,false)

static func tile(canvas,r:Rect2):
 canvas.draw_rect(r,Color("514e47"))
 var step=12
 for y in range(ceili(r.size.y/step)):
  for x in range(ceili(r.size.x/step)):
   var p=r.position+Vector2(x,y)*step
   var tile_r=Rect2(p+Vector2.ONE*.6,Vector2(step-1.2,step-1.2)).intersection(r)
   var shade=Color("908678").lightened(float(posmod(x*11+y*7,5))*0.034)
   canvas.draw_rect(tile_r,shade)
   if tile_r.size.x>3:canvas.draw_line(tile_r.position,tile_r.position+Vector2(tile_r.size.x,0),shade.lightened(.11),1)

static func draw_rug(canvas,r:Rect2,accent:Color):
 canvas.draw_rect(Rect2(r.position+Vector2(1,2),r.size),Color(.12,.06,.04,.5))
 canvas.draw_rect(r,Color("382d26"))
 canvas.draw_rect(r.grow(-1),accent.darkened(.18))
 canvas.draw_rect(r.grow(-4),Color("dbc39e"),false,1)
 canvas.draw_rect(r.grow(-5.4),accent.darkened(.27),false,1)
 var center=r.get_center()
 var half=Vector2(minf(11,r.size.x*.25),minf(8,r.size.y*.32))
 for offset in [-1,0,1]:
  var p=center+Vector2(half.x*offset*1.35,0)
  canvas.draw_colored_polygon(PackedVector2Array([p-Vector2(half.x*.66,0),p-Vector2(0,half.y),p+Vector2(half.x*.66,0),p+Vector2(0,half.y)]),Color("cdaa81").darkened(.13 if offset!=0 else 0.0))

static func draw_porch(canvas,style:Dictionary,tex):
 var p:Vector2=style.door
 var width=98 if style.farm else 90
 var rect=Rect2(p+Vector2(-width*.5,0),Vector2(width,24))
 canvas.draw_rect(Rect2(rect.position+Vector2(3,3),rect.size+Vector2(0,5)),Color(.11,.08,.04,.38))
 canvas.draw_rect(rect,Color("514234"))
 if tex:canvas.draw_texture_rect_region(tex,rect.grow(-2),Rect2(Vector2.ZERO,rect.size*2),Color("b29a7d"),false,false)
 for i in [3,0]:
  var y=rect.end.y+i
  canvas.draw_line(Vector2(p.x-28,y),Vector2(p.x+29,y),Color("ccad83").darkened(i*.09),2)
 canvas.draw_line(p+Vector2(-25,-1),p+Vector2(25,-1),Color("e6c594"),2)
 for i in [-1,1]:
  var center=p+Vector2(i*(width*.5-7),16)
  canvas.draw_rect(Rect2(center-Vector2(5,5),Vector2(10,10)),Color("453125"))
  canvas.draw_rect(Rect2(center-Vector2(4,4),Vector2(8,8)),Color("9b6143"))
  canvas.draw_circle(center,3.8,Color("66734b"))
  canvas.draw_circle(center-Vector2(2,1),2.1,Color("8e8d55"))

static func draw_roof(roof,size:Vector2,style:Dictionary,tex):
 if not tex:return
 var farm:bool=style.farm
 var shell=Rect2(Vector2.ZERO,size).grow(5)
 var color=Color("cc956e") if farm else Color("b1c1c6")
 var wood=Color("e4c69d") if farm else Color("d3cbbb")
 # Layered silhouette, modelled top-down. Each roof plane is lit differently.
 for i in [3,2,1]:
  var off=Vector2(5,8)*float(i)*.45
  roof.draw_rect(Rect2(shell.position+off,shell.size).grow(float(i)),Color(.10,.09,.07,.17))
 roof.draw_rect(shell.grow(2),Color("312d28"))
 roof.draw_rect(shell,wood.darkened(.34))
 var ridge=shell.get_center().y-2
 var north=Rect2(shell.position+Vector2(2,2),Vector2(shell.size.x-4,ridge-shell.position.y-2))
 var south=Rect2(Vector2(shell.position.x+2,ridge),Vector2(shell.size.x-4,shell.end.y-ridge-2))
 roof.draw_texture_rect_region(tex,north,Rect2(Vector2.ZERO,north.size*2.45),color.lightened(.10),false,false)
 roof.draw_texture_rect_region(tex,south,Rect2(Vector2(0,85),south.size*2.45),color.darkened(.29),false,false)
 roof.draw_line(Vector2(shell.position.x+2,ridge),Vector2(shell.end.x-2,ridge),Color("3b332f"),7)
 roof.draw_line(Vector2(shell.position.x+2,ridge-2),Vector2(shell.end.x-2,ridge-2),wood.darkened(.10),1.6,true)
 for plane in [north,south]:
  roof.draw_line(plane.position,plane.position+Vector2(plane.size.x,0),Color(wood,.48),1,true)
 for x in [shell.position.x+1,shell.end.x-1]:
  roof.draw_line(Vector2(x,shell.position.y+1),Vector2(x,shell.end.y-1),wood.darkened(.12),2.2,true)
  roof.draw_line(Vector2(x,shell.position.y+2),Vector2(x,ridge-2),wood.lightened(.16),1,true)
 roof.draw_line(Vector2(shell.position.x,shell.end.y-1),Vector2(shell.end.x,shell.end.y-1),wood.darkened(.22),2,true)
 if farm:
  draw_lower_gable(roof,tex,Vector2(style.door.x,ridge+18),Vector2(53,size.y-ridge-5),color,wood)
  draw_vent(roof,Vector2(size.x*.77,size.y*.24),Color("bfa789"))
 else:
  draw_vent(roof,Vector2(size.x*.35,size.y*.23),Color("c8beaa"))
 chimney(roof,Vector2(size.x*(.23 if farm else .76),ridge-12),wood)

static func draw_lower_gable(roof,tex,p:Vector2,size:Vector2,tint:Color,trim:Color):
 var points=PackedVector2Array([p,p+Vector2(size.x*.5,size.y*.46),p+Vector2(size.x*.5,size.y),p+Vector2(-size.x*.5,size.y),p+Vector2(-size.x*.5,size.y*.46)])
 var shadow=PackedVector2Array()
 var uv=PackedVector2Array()
 for point in points:
  shadow.append(point+Vector2(3,5))
  uv.append((point-p+Vector2(size.x*.5,0))*2.5/tex.get_size())
 roof.draw_colored_polygon(shadow,Color(.11,.08,.06,.45))
 roof.draw_polygon(points,PackedColorArray([tint.lightened(.12),tint.darkened(.22),tint.darkened(.18),tint,tint.lightened(.1)]),uv,tex)
 roof.draw_polyline(PackedVector2Array([points[4],points[0],points[1],points[2],points[3],points[4]]),trim.darkened(.16),1.4,true)
 roof.draw_line(p+Vector2(0,1),p+Vector2(0,size.y),trim.darkened(.25),2.2,true)

static func chimney(roof,p:Vector2,trim:Color):
 roof.draw_rect(Rect2(p+Vector2(3,4),Vector2(19,23)),Color(.09,.07,.05,.42))
 roof.draw_rect(Rect2(p,Vector2(15,18)),Color("675448"))
 roof.draw_rect(Rect2(p-Vector2(1,2),Vector2(16,16)),Color("a87460"))
 roof.draw_rect(Rect2(p-Vector2(2,3),Vector2(18,12)),trim.darkened(.10))
 roof.draw_rect(Rect2(p+Vector2(2,0),Vector2(10,6)),Color("392f29"))
 roof.draw_line(p+Vector2(2,11),p+Vector2(13,11),Color("db9e82"),1.1)

static func draw_vent(roof,p:Vector2,trim:Color):
 roof.draw_rect(Rect2(p+Vector2(1,2),Vector2(16,12)),Color(.10,.075,.05,.35))
 roof.draw_rect(Rect2(p,Vector2(14,10)),trim)
 roof.draw_rect(Rect2(p+Vector2(2,2),Vector2(10,6)),Color("494442"))
 for y in [4,6]:roof.draw_line(p+Vector2(2,y),p+Vector2(12,y),trim.darkened(.22),1)

static func draw_exterior(building,style:Dictionary):
 var shell=Rect2(Vector2.ZERO,building.data.rect.size)
 building.draw_rect(shell.grow(6),Color(0.08,.06,.035,.16))
 building.draw_rect(shell,Color("584435"))
 draw_porch(building,style,building.textures.get("floor_workshop"))
