extends RefCounted
## Five authored orthographic views; mirror the three oblique/profile views.
## Direction is relative to the actual camera, not an axis in the station.
const ATLAS=preload("res://assets/metro/crowd/station_actors.webp")
const KINDS:={"beaver":0,"engineer":1,"lumberjack":2}
const CELL:=192
const HEIGHT_M:=1.65
static var tiles:Dictionary={}

static func sector(heading:Vector3,to_eye:Vector3,prior:=-1)->int:
 var h:=Vector2(heading.x,heading.z)
 var eye:=Vector2(to_eye.x,to_eye.z)
 if h.length_squared()<.00001 or eye.length_squared()<.00001:return maxi(0,prior)
 var side:=-eye.angle_to(h)
 # Keep left/right continuity along diagonal sector boundaries.
 if prior>=0 and absf(wrapf(side-float(prior)*TAU/8.,-PI,PI))<TAU/16.+.048:return prior
 return posmod(roundi(side/(TAU/8.)),8)

static func draw(sprite:Sprite3D,kind:String,heading:Vector3,to_eye:Vector3)->bool:
 if not KINDS.has(kind):return false
 var prev:=int(sprite.get_meta(&"direction_sector",-1))
 var next:=sector(heading,to_eye,prev)
 if prev==next:return true
 var col:=mini(next,8-next)
 var row:=int(KINDS[kind])
 var key:=row*5+col
 if not tiles.has(key):
  var t:=AtlasTexture.new()
  t.atlas=ATLAS;t.region=Rect2(col*CELL,row*CELL,CELL,CELL);t.filter_clip=true
  tiles[key]=t
 sprite.texture=tiles[key]
 sprite.pixel_size=HEIGHT_M/float(CELL)
 sprite.flip_h=next>4
 sprite.set_meta(&"direction_sector",next)
 return true
