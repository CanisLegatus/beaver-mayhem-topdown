extends RefCounted

static func size_of(size:Vector2,turn:int)->Vector2:
 return Vector2(size.y,size.x) if turn%2 else size

static func transform_of(size:Vector2,turn:int)->Transform2D:
 match posmod(turn,4):
  1:return Transform2D(Vector2.DOWN,Vector2.LEFT,Vector2(size.y,0))
  2:return Transform2D(Vector2.LEFT,Vector2.UP,size)
  3:return Transform2D(Vector2.UP,Vector2.RIGHT,Vector2(0,size.x))
 return Transform2D.IDENTITY

static func facing(info:Dictionary)->Vector2:
 return info.get("entrance_normal",Vector2.DOWN)

static func local_door(info:Dictionary)->Vector2:
 if info.has("entrance_local"):return info.entrance_local
 if not info.get("cells",[]).is_empty():return preload("res://scripts/world/layouts.gd").door(info)
 return Vector2(120,info.rect.size.y)

# Canonical occupancy must use the same transform as rotated walls and doors.
static func contains(info:Dictionary,local:Vector2)->bool:
 var turn:int=info.get("district_turn",0)
 var layouts=preload("res://scripts/world/layouts.gd")
 if turn==0:return layouts.contains(info,local)
 var source:Vector2=info.get("district_source_size",info.rect.size)
 var p:=transform_of(source,turn).affine_inverse()*local
 return layouts.footprint_contains(source,info.get("form","rectangle"),p)

static func box(rect:Rect2,tx:Transform2D)->Rect2:
 var a=tx*rect.position
 var b=tx*rect.end
 return Rect2(a.min(b),a.max(b)-a.min(b))

static func rects(values:Array,tx:Transform2D)->Array:
 return values.map(func(r):return box(r,tx))

static func pieces(values:Array,tx:Transform2D)->Array:
 var result=[]
 for value in values:
  var item=value.duplicate(true)
  item.rect=box(value.rect,tx)
  result.append(item)
 return result

static func configure(info:Dictionary,source:Vector2,turn:int,mirror:bool):
 var layouts=preload("res://scripts/world/layouts.gd")
 var canonical={"rect":Rect2(Vector2.ZERO,source),"cells":layouts.make(source,"rectangle")}
 var door=layouts.door(canonical)
 if mirror:door.x=source.x-door.x
 var tx=transform_of(source,turn)
 info["district_turn"]=turn;info["district_source_size"]=source
 info["entrance_local"]=tx*door
 info["entrance_normal"]=tx.basis_xform(Vector2.DOWN)
