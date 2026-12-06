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
  var palette:Array={
   "plank":["floor_wood","a89987","504d49"],"ash":["floor_stone","a29fa0","605b5a"],
   "stacks":["floor_wood","7d9589","414c48"],"mosaic":["floor_workshop","969594","515456"],
   "slate":["floor_stone","81a9a9","3a5454"]
  }[bay.surface]
  if not occupied:palette=["floor_wood","baa589","776b55"]
  Timber.plank(building,r,t.get(palette[0]),Color(palette[1]),Color(palette[2]))
  if occupied and bay.surface=="slate":
   for x in [r.position.x+4,r.end.x-4]:
    building.draw_line(Vector2(x,r.position.y),Vector2(x,r.end.y-4),Color("607775"),1.4)
  if occupied and bay.surface=="mosaic":
   for x in range(int(r.position.x)+14,int(r.end.x)-9,18):
    for y in range(int(r.position.y)+12,int(r.end.y)-8,17):
     var p=Vector2(x,y)
     building.draw_polyline(PackedVector2Array([p+Vector2(-3,0),p+Vector2(0,-2),p+Vector2(3,0),p+Vector2(0,2),p+Vector2(-3,0)]),Color(.51,.68,.65,.38),1)
 for item in building.furniture:
  var r:Rect2=item.rect
  building.draw_rect(Rect2(r.position+Vector2(3,4),r.size),Color(.10,.12,.12,.38))
  var key:String=item.type
  if not occupied and key.begins_with(ART):key="bed" if key.ends_with("bunk") else "table"
  if t.has(key):
   var ink=Color("939da1") if occupied and style.role=="chapel" and key=="bar" else Color.WHITE
   building.draw_texture_rect(t[key],r.grow(1),false,ink)
  else:building.draw_rect(r,Color("626765"))
 for r in building.walls:
  building.draw_rect(r.grow(1),Color("222629"))
  building.draw_rect(r.grow(-1),Color("6d7777") if occupied else Color("8f8170"))
  if r.size.x>r.size.y:building.draw_line(r.position+Vector2(2,2),Vector2(r.end.x-2,r.position.y+2),Color("98a4a0") if occupied else Color("b4a694"),1.5)
 if occupied:
  for p in style.lamps:
   building.draw_circle(p,19,Color(.35,.68,.63,.055),true,-1,true)
   building.draw_circle(p,12,Color(.43,.75,.66,.085),true,-1,true)
   building.draw_rect(Rect2(p-Vector2(4,4),Vector2(8,7)),Color("484743"))
   building.draw_circle(p-Vector2(0,1),2,Color("b1e6ce"),true,-1,true)
 var d:Vector2=style.door
 building.draw_line(d-Vector2(34,3),d+Vector2(34,-3),Color("8da5a2") if occupied else Color("baa789"),3)

static func draw_roof(roof,size:Vector2,style:Dictionary,bank,occupied:bool):
 var texture=bank.get_texture(ART+style.role) if occupied else null
 var bounds=Rect2(Vector2.ZERO,size)
 if texture:
  roof.draw_rect(bounds.grow(4),Color(.08,.10,.11,.44))
  roof.draw_rect(bounds,Color("333c3d"))
  roof.draw_texture_rect(texture,bounds,false)
  return
 Timber.draw_roof(roof,size,{"farm":false,"door":style.door},bank.get_texture("roof_v3_2"))
