extends RefCounted

const Layouts=preload("res://scripts/world/layouts.gd")
const Timber=preload("res://scripts/world/district_lumber_architecture.gd")
const ASSETS="district_beaver/"
const KEYS=["floor_wood","floor_workshop","floor_stone","roof_v3_0","roof_v3_2","workbench","sawmill_machine","logs","timber","crate","puddle"]

static func piece(key:String,x:float,y:float,w:float,h:float)->Dictionary:
 return {"type":key,"rect":Rect2(x,y,w,h)}

static func room(key:String,x:float,y:float,w:float,h:float)->Dictionary:
 return {"surface":key,"rect":Rect2(x,y,w,h)}

static func plan(info:Dictionary)->Dictionary:
 var size:Vector2=info.rect.size
 var role:String=info.beaver_dam_role
 var door=Layouts.door(info)
 var gap=54.0 if role=="sawmill" else 45.0
 var walls=[Rect2(0,0,size.x,9),Rect2(0,9,9,size.y-9),Rect2(size.x-9,9,9,size.y-9),
  Rect2(9,size.y-9,door.x-gap-9,9),Rect2(door.x+gap,size.y-9,size.x-door.x-gap-9,9)]
 var dividers=[]
 var rooms=[]
 var props=[]
 var rugs=[]
 var lamps=[]
 match role:
  "lodge":
   dividers=[Rect2(91,9,9,90),Rect2(9,99,16,8),Rect2(81,99,19,8),Rect2(158,112,73,8)]
   rooms=[room("cedar",9,9,82,90),room("pine",100,9,131,103),room("pine",9,107,149,84),room("hearth",158,120,73,71)]
   props=[piece("bed",15,15,32,49),piece("wardrobe",58,16,22,32),piece("table",156,38,53,35),
    piece("chair",157,80,20,19),piece("stove",198,128,26,28),piece("crate",200,168,16,16)]
   rugs=[Rect2(44,119,38,42),Rect2(123,18,81,18)]
   lamps=[Vector2(49,12),Vector2(202,122)]
  "sawmill":
   rooms=[room("cutting",9,9,91,182),room("aisle",100,9,88,182),room("sorting",188,9,83,182)]
   props=[piece("sawmill_machine",16,26,75,47),piece("workbench",20,113,68,31),piece("logs",199,24,62,28),
    piece("timber",201,65,56,31),piece("workbench",197,126,60,31),piece("crate",242,163,22,20)]
   lamps=[Vector2(49,11),Vector2(233,11)]
  "bunkhouse":
   dividers=[Rect2(94,9,8,47)]
   rooms=[room("cedar",9,9,85,72),room("cedar",102,9,89,72),room("pine",9,81,182,70)]
   props=[piece("bed",16,17,34,46),piece("bed",150,17,33,46),piece("wardrobe",65,14,20,33),
    piece("crate",19,107,23,22),piece("table",151,107,31,24)]
   rugs=[Rect2(61,74,71,29)]
   lamps=[Vector2(41,12),Vector2(158,12)]
 walls.append_array(dividers)
 return {"architecture":"beaver_dam","role":role,"door":door,"walls":walls,"dividers":dividers,"rooms":rooms,"furniture":props,"rugs":rugs,"lamps":lamps}

static func draw_interior(building,style:Dictionary):
 var size:Vector2=building.data.rect.size
 var shell=Rect2(Vector2.ZERO,size)
 var t=building.textures
 building.draw_rect(shell.grow(5),Color(.12,.08,.04,.32))
 building.draw_rect(shell,Color("3a281d"))
 for bay in style.rooms:
  var r:Rect2=bay.rect
  match bay.surface:
   "pine":Timber.plank(building,r,t.get("floor_wood"),Color("dbbc88"),Color("925f3d"))
   "cedar":Timber.plank(building,r,t.get("floor_wood"),Color("b79670"),Color("885d47"))
   "hearth":Timber.plank(building,r,t.get("floor_stone"),Color("b8a088"),Color("8b6e59"))
   "cutting":Timber.plank(building,r,t.get("floor_stone"),Color("958b79"),Color("6b6251"))
   "sorting":Timber.plank(building,r,t.get("floor_wood"),Color("af936d"),Color("795940"))
   "aisle":Timber.plank(building,r,t.get("floor_wood"),Color("d9b17c"),Color("856b4e"))
  if style.role=="sawmill" and bay.surface!="aisle":
   building.draw_line(r.position+Vector2(r.size.x-3,0),r.end-Vector2(3,0),Color(.83,.64,.34,.64),2)
 for rug in style.rugs:Timber.draw_rug(building,rug,Color("687a54") if style.role=="lodge" else Color("8f633f"))
 for item in building.furniture:
  var r:Rect2=item.rect
  building.draw_rect(Rect2(r.position+Vector2(3,4),r.size),Color(.13,.08,.04,.43))
  if t.has(item.type):building.draw_texture_rect(t[item.type],r.grow(1),false)
  else:building.draw_rect(r,Color("80684d"))
 for r in building.walls:
  building.draw_rect(r.grow(1),Color("33271d"))
  building.draw_rect(r.grow(-1),Color("bb9368"))
  if r.size.x>r.size.y:building.draw_line(r.position+Vector2(2,2),Vector2(r.end.x-2,r.position.y+2),Color("ddbb85"),1.7)
 for p in style.lamps:
  building.draw_circle(p+Vector2(0,9),15,Color(.94,.65,.25,.13))
  building.draw_rect(Rect2(p-Vector2(6,5),Vector2(12,5)),Color("795234"))
  building.draw_line(p-Vector2(5,2),p+Vector2(5,-2),Color("edc78d"),2)
 if style.role=="sawmill":
  for p in [Vector2(19,86),Vector2(210,108)]:
   for i in 12:
    var at=p+Vector2((i*71)%39,(i*17)%19)
    building.draw_line(at,at+Vector2(2,1.3),Color("ba9a66"),1)
 var d:Vector2=style.door
 building.draw_line(d-Vector2(37,3),d+Vector2(37,-3),Color("d4a970"),4)

static func draw_roof(roof,size:Vector2,style:Dictionary,bank):
 var texture=bank.get_texture(ASSETS+style.role)
 var bounds=Rect2(Vector2.ZERO,size)
 roof.draw_rect(bounds.grow(6),Color(.14,.08,.04,.36))
 roof.draw_rect(bounds.grow(2),Color("4e3428"))
 if texture:
  roof.draw_texture_rect(texture,bounds,false)
  return
 Timber.draw_roof(roof,size,{"farm":style.role=="sawmill","door":style.door},bank.get_texture("roof_v3_2"))

static func draw_exterior(building,style:Dictionary):
 var shell=Rect2(Vector2.ZERO,building.data.rect.size)
 building.draw_rect(shell.grow(5),Color(.12,.08,.04,.32))
 building.draw_rect(shell,Color("3a281d"))
 var d:Vector2=style.door
 building.draw_line(d-Vector2(37,3),d+Vector2(37,-3),Color("d4a970"),4)
