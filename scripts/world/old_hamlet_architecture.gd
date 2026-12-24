extends RefCounted

const Layouts=preload("res://scripts/world/layouts.gd")
const Timber=preload("res://scripts/world/district_lumber_architecture.gd")
const ART="district_hamlet/"
const KEYS=["floor_stone","floor_wood","floor_workshop","crate",ART+"stove",ART+"counter",ART+"bed",ART+"bench"]

static func piece(key:String,x:float,y:float,w:float,h:float)->Dictionary:
 return {"type":key,"rect":Rect2(x,y,w,h)}

static func room(key:String,x:float,y:float,w:float,h:float)->Dictionary:
 return {"surface":key,"rect":Rect2(x,y,w,h)}

static func plan(info:Dictionary)->Dictionary:
 var size:Vector2=info.rect.size
 var role:String=info.hamlet_role
 var door=Layouts.door(info)
 var gap=47.0 if role!="shop" else 52.0
 var walls=[Rect2(0,0,size.x,9),Rect2(0,9,9,size.y-9),Rect2(size.x-9,9,9,size.y-9),
  Rect2(9,size.y-9,door.x-gap-9,9),Rect2(door.x+gap,size.y-9,size.x-door.x-gap-9,9)]
 var dividers=[]
 var rooms=[]
 var props=[]
 var rugs=[]
 match role:
  "izba":
   dividers=[Rect2(95,9,8,86),Rect2(9,94,12,8),Rect2(79,94,24,8),Rect2(160,94,71,8)]
   rooms=[room("bedroom",9,9,86,85),room("hearth",103,9,128,85),room("bare",9,102,222,89)]
   props=[piece(ART+"bed",15,15,32,55),piece("wardrobe",62,17,22,29),piece(ART+"stove",167,15,49,53),
    piece("table",175,124,39,29),piece("chair",184,159,18,18)]
   rugs=[Rect2(54,118,35,48)]
  "shop":
   dividers=[Rect2(9,65,57,8),Rect2(178,65,53,8)]
   rooms=[room("storage",9,9,222,56),room("linoleum",9,73,222,78)]
   props=[piece("wardrobe",16,15,37,29),piece("wardrobe",177,16,45,24),piece(ART+"counter",61,17,67,31),
    piece("crate",17,98,22,24),piece("crate",193,91,25,26)]
  "shed":
   rooms=[room("clay",9,9,182,142)]
   props=[piece(ART+"bench",19,17,73,38),piece("wardrobe",144,17,37,30),
    piece("crate",18,90,25,27),piece("crate",148,99,26,27)]
 walls.append_array(dividers)
 return {"architecture":"old_hamlet","role":role,"door":door,"walls":walls,"dividers":dividers,"rooms":rooms,"furniture":props,"rugs":rugs}

static func draw_interior(building,style:Dictionary):
 var shell=Rect2(Vector2.ZERO,building.data.rect.size)
 var t=building.textures
 building.draw_rect(shell.grow(5),Color(.14,.11,.08,.28))
 building.draw_rect(shell,Color("3d362e"))
 for bay in style.rooms:
  var r:Rect2=bay.rect
  var palette:Array={
   "bedroom":["floor_wood","b29d7c","78614f"],"hearth":["floor_stone","c0b9a1","9b8064"],
   "bare":["floor_wood","ae9275","715a45"],"storage":["floor_wood","918875","6d6252"],
   "linoleum":["floor_workshop","848f89","687471"],"clay":["floor_stone","a29473","6c5a40"]
  }[bay.surface]
  Timber.plank(building,r,t.get(palette[0]),Color(palette[1]),Color(palette[2]))
  wear(building,r,bay.surface)
  if bay.surface=="linoleum":
   for x in range(int(r.position.x)+7,int(r.end.x)-4,18):
    for y in range(int(r.position.y)+5,int(r.end.y)-4,17):
     var p=Vector2(x,y)
     building.draw_rect(Rect2(p,Vector2(12,10)),Color(.29,.48,.43,.28 if (x+y)%3==0 else .13))
 for r in style.rugs:
  Timber.draw_rug(building,r,Color("766157"))
 for item in building.furniture:
  var r:Rect2=item.rect
  building.draw_rect(Rect2(r.position+Vector2(2,4),r.size),Color(.21,.17,.12,.43))
  if t.has(item.type):building.draw_texture_rect(t[item.type],r.grow(1),false)
  else:building.draw_rect(r,Color("806e58"))
 for w in building.walls:
  building.draw_rect(w.grow(1),Color("37332e"))
  building.draw_rect(w.grow(-1),Color("898578") if style.role=="shop" else Color("8a775f"))
  if w.size.x>w.size.y:building.draw_line(w.position+Vector2(2,2),Vector2(w.end.x-2,w.position.y+2),Color("b8ad96"),1.35)
 var d:Vector2=style.door
 building.draw_line(d-Vector2(35,3),d+Vector2(35,-3),Color("b0a58c"),3.5)

static func wear(canvas,r:Rect2,surface:String):
 var rng=RandomNumberGenerator.new()
 rng.seed=surface.hash()
 for i in maxi(4,int(r.get_area()/320)):
  var p=r.position+Vector2(rng.randf_range(3,r.size.x-3),rng.randf_range(3,r.size.y-3))
  var q=(p+Vector2(rng.randf_range(1,11),rng.randf_range(-4,3))).clamp(r.position+Vector2.ONE*2,r.end-Vector2.ONE*2)
  canvas.draw_line(p,q,Color(.16,.15,.13,rng.randf_range(.15,.43)),1.0,true)

static func draw_roof(roof,size:Vector2,style:Dictionary,bank):
 var texture=bank.get_texture(ART+style.role)
 var bounds=Rect2(Vector2.ZERO,size)
 roof.draw_rect(bounds.grow(5),Color(.11,.12,.09,.38))
 roof.draw_rect(bounds,Color("625e50"))
 if texture:
  roof.draw_texture_rect(texture,bounds,false)
  if style.role=="shop":
   roof.draw_rect(Rect2(73,size.y-15,100,14),Color("5d776b"))
   roof.draw_string(ThemeDB.fallback_font,Vector2(82,size.y-5),"МАГАЗИН",HORIZONTAL_ALIGNMENT_LEFT,89,10,Color("c4c0a3"))
  return
 Timber.draw_roof(roof,size,{"farm":false,"door":style.door},bank.get_texture("roof_v3_2"))

static func draw_exterior(building,style:Dictionary):
 var shell=Rect2(Vector2.ZERO,building.data.rect.size)
 building.draw_rect(shell.grow(5),Color(.14,.11,.08,.28))
 building.draw_rect(shell,Color("3d362e"))
 var d:Vector2=style.door
 building.draw_line(d-Vector2(35,3),d+Vector2(35,-3),Color("b0a58c"),3.5)
