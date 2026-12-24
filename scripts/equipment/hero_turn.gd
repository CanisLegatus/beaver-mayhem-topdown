extends RefCounted
## Standard ID 4, yaw in the atlas, never a screen-space rotation of the body.
const ATLAS=preload("res://assets/hero_directional/classic.webp")
const REG=preload("res://scripts/equipment/hero_regions.gd").R
const C:=144
const CUT:=112
const GE:=104
const LH:=40
const ORIGIN:=Vector2(-72,-72)
const BEARINGS:=[Vector2.DOWN,Vector2(.707,.707),Vector2.RIGHT,Vector2(.707,-.707),Vector2.UP,Vector2(-.707,-.707),Vector2.LEFT,Vector2(-.707,.707)]
# Authored socket positions in 144px reference space; case, hairline and mitts vary with yaw.
const HAT_X:=[0,5,11,7,0]
const HAT_Y:=[49,49,47,45,43]
const HAND_X:=[0,16,30,20,0]
const HAND_Y:=[92,91,88,84,86]
var bearing:=0
var upper:=0
var legs:=0
var frame:=0
var phase:=0.0
var speed:=0.0
var bob:=0.0
var distance_walked:=0.0
var last_walk:=Vector2.DOWN
static func octant(direction:Vector2,previous:int)->int:
 if direction.length_squared()<.001:return previous
 var a:float=atan2(direction.x,direction.y)/(.25*PI)
 # A little hysteresis prevents eight-direction shimmer near sector boundaries.
 if absf(wrapf(a-previous,-4.,4.))<.555:return previous
 return posmod(roundi(a),8)
func advance(delta_position:Vector2,dt:float,aim:Vector2,combat:bool)->void:
 var dist:=delta_position.length()
 speed=dist/maxf(dt,.00001)
 var moving:=speed>7.5 and dist<80.
 if moving:
  last_walk=delta_position.normalized()
  bearing=octant(last_walk,bearing)
  # Unit is world distance per complete left-right stride. Continuous phase,
  # no foot-skating when collision stops displacement, no idle treadmill.
  distance_walked+=dist
  phase=fposmod(phase+dist/82.,1.)
  frame=1+int(phase*8.)
  bob=sin(phase*TAU*2.)*1.35
 else:
  frame=0;bob=0.
 legs=bearing;upper=bearing
 if not combat:return
 var target:=octant(aim,upper)
 if not moving:
  upper=target;legs=target;return
 var gap:=posmod(target-legs+4,8)-4
 if absi(gap)>=3:
  # Backpedal instead of folding a waist through a half turn.
  legs=posmod(legs+4,8);frame=1+posmod(8-(frame-1),8)
  gap=posmod(target-legs+4,8)-4
 upper=posmod(legs+clampi(gap,-1,1),8)
static func canonical(q:int)->int:return q if q<=4 else 8-q
static func flip(q:int)->float:return 1. if q<=4 else -1.
func paint(canvas:CanvasItem,kit,aim:Vector2,base:=Transform2D.IDENTITY,tint:=Color.WHITE)->void:
 var lower:=canonical(legs);var up:=canonical(upper)
 var coat:int=clampi(kit.coat,0,2);var upper_key:int=0 if frame==0 else 1+int((frame-1)/2)
 var row:int=15+coat if kit.combat else coat*5+upper_key
 var ay:=flip(upper)
 var hand:=Vector2(HAND_X[up]*ay,HAND_Y[up]-72+bob)
 var rear:bool=kit.combat and aim.y<-.3 and up>=3
 canvas.draw_set_transform_matrix(base)
 if rear:_item(canvas,kit,aim,hand,tint)
 canvas.draw_set_transform_matrix(base*Transform2D(0.,Vector2(flip(legs),1.),0.,Vector2.ZERO))
 _part(canvas,90+(coat*5+lower)*9+frame,ORIGIN+Vector2(0,GE),tint)
 canvas.draw_set_transform_matrix(base*Transform2D(0.,Vector2(ay,1.),0.,Vector2(0,bob)))
 _part(canvas,row*5+up,ORIGIN,tint)
 if kit.hat>0:
  var h:int=clampi(kit.hat-1,0,2)
  var size:=Vector2(62,41)
  var loc:=Vector2(HAT_X[up],HAT_Y[up]-72)-Vector2(size.x/2,size.y)
  _part(canvas,225+h*5+up,loc,tint,size/Vector2(80,54))
 canvas.draw_set_transform_matrix(base)
 if kit.combat and not rear:_item(canvas,kit,aim,hand,tint)
func _item(canvas:CanvasItem,kit,aim:Vector2,hand:Vector2,tint:Color)->void:
 const S:=.69
 # Retain exact physical equipment art and alignment with projectile direction.
 kit._held(canvas,Rect2(hand-Vector2(128,164)*S,Vector2(256,256)*S),aim.angle()-PI*.5,0.,tint)

func _part(canvas:CanvasItem,key:int,origin:Vector2,tint:Color,s:=Vector2.ONE)->void:
 var part:Array=REG[key]
 var region:=Rect2(part[0])
 canvas.draw_texture_rect_region(ATLAS,Rect2(origin+Vector2(part[1])*s,region.size*s),region,tint)
