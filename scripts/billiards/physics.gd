extends RefCounted
## Deterministic horizontal billiards on a 12 ft pyramid table, in metres and seconds.
## Balls are equal solid spheres, no scripted pots. Jump/massé and cloth deformation aren't modelled.
## Nominal dimensions: FBSR tournament equipment specifications.
## https://www.fbsrf.ru/sites/default/files/tehtrebovaniya_utv._prezidiumom_fbsr_21.12.2020-2_0.pdf
const HALF_WIDTH := 0.875
const HALF_LENGTH := 1.750
const RADIUS := 0.034
const MASS := 0.280
const DIAMETER := 2.0 * RADIUS
const CORNER_GAP := 0.072
const SIDE_GAP := 0.082
const CORNER_JAW := 0.005
const SIDE_JAW := 0.011
const POCKET_CENTERS := [
 Vector2(-0.9,-1.775), Vector2(0.9,-1.775),
 Vector2(-0.910,0.0), Vector2(0.910,0.0),
 Vector2(-0.9,1.775), Vector2(0.9,1.775),
]
const STEP := 1.0 / 240.0
const MAX_SPEED := 8.0
const BALL_RESTITUTION := 0.965
const RAIL_RESTITUTION := 0.78
const SLIDE_DECEL := 1.71
const ROLL_DECEL := 0.122
const SPIN_DECEL := 14.0
const START_SPOT := Vector2(0.0,1.04)
const RACK_APEX := Vector2(0.0,-0.83)
const EPS := 0.000001
const CORNER_CUT := (CORNER_GAP + 2.0*CORNER_JAW) * 0.7071067811865476 - CORNER_JAW
const SIDE_CUT := SIDE_GAP * 0.5 + SIDE_JAW

var balls: Array[Dictionary] = []
## Clear on each step call, ordered by collision time. Impulse is in N·s.
var events: Array[Dictionary] = []
var _rails: Array[Dictionary] = []
var _jaws: Array[Dictionary] = []
var _rest_time := 0.0

func _init() -> void:
 for side: float in [-1.0,1.0]:
  var x := side * HALF_WIDTH
  for end: float in [-1.0,1.0]:
   var z := end * HALF_LENGTH
   var lo := minf(end * SIDE_CUT, end * (HALF_LENGTH-CORNER_CUT))
   var hi := maxf(end * SIDE_CUT, end * (HALF_LENGTH-CORNER_CUT))
   _rails.append({"axis":0,"edge":x,"normal":Vector2(-side,0),"lo":lo,"hi":hi})
   _jaws.append({"point":Vector2(x+side*CORNER_JAW,z-end*CORNER_CUT),"radius":CORNER_JAW})
   _jaws.append({"point":Vector2(x+side*SIDE_JAW,end*SIDE_CUT),"radius":SIDE_JAW})
   _jaws.append({"point":Vector2(x-side*CORNER_CUT,z+end*CORNER_JAW),"radius":CORNER_JAW})
  _rails.append({"axis":1,"edge":side*HALF_LENGTH,"normal":Vector2(0,-side),
   "lo":-HALF_WIDTH+CORNER_CUT,"hi":HALF_WIDTH-CORNER_CUT})

func clear() -> void:
 balls.clear()
 events.clear()
 _rest_time=0.0

func setup_rack() -> void:
 clear()
 add_ball(START_SPOT,0)
 var spacing := DIAMETER + 0.00024
 for row in 5:
  for col in row+1:
   add_ball(RACK_APEX+Vector2((float(col)-0.5*float(row))*spacing,-float(row)*0.8660254037844386*spacing))

func add_ball(position:Vector2,id:int=-1) -> int:
 if id<0:
  id=0
  for b in balls:id=maxi(id,int(b.id)+1)
 if not position.is_finite() or not ball(id).is_empty():return -1
 balls.append({"id":id,"position":position,"velocity":Vector2.ZERO,"spin":Vector3.ZERO,
  "rotation":Quaternion.IDENTITY,"active":true})
 return id

func ball(id:int) -> Dictionary:
 for b in balls:
  if b.id==id:return b
 return {}

func can_place(position:Vector2,ignore_id:int=-1) -> bool:
 if not position.is_finite() or absf(position.x)>HALF_WIDTH-RADIUS or absf(position.y)>HALF_LENGTH-RADIUS:
  return false
 for b in balls:
  if b.active and b.id!=ignore_id and position.distance_squared_to(b.position)<DIAMETER*DIAMETER:
   return false
 return true

func place_ball(id:int,position:Vector2) -> bool:
 var b:=ball(id)
 if not can_place(position,id):return false
 if b.is_empty():return add_ball(position,id)>=0
 b.position=position
 b.velocity=Vector2.ZERO
 b.spin=Vector3.ZERO
 b.rotation=Quaternion.IDENTITY
 b.active=true
 return true

func strike(id:int,direction:Vector2,speed:float,english:=Vector2.ZERO) -> bool:
 var b:=ball(id)
 if b.is_empty() or not b.active or moving() or not direction.is_finite() or not speed>0.0 or not is_finite(speed) or not english.is_finite() or direction.length_squared()<EPS:
  return false
 var v:=direction.normalized()*minf(MAX_SPEED,speed)
 # A cue impulse at an eccentric chalk-tip point changes angular momentum.
 var tip:=english.limit_length(1.0)
 var rolling_axis:=Vector3(v.y,0,-v.x)
 b.velocity=v
 b.spin=(rolling_axis*tip.y+Vector3.UP*v.length()*tip.x)*(1.23/RADIUS)
 return true

func moving() -> bool:
 for b in balls:
  if b.active and (b.velocity.length_squared()>EPS or Vector2(b.spin.x,b.spin.z).length_squared()>0.0004):return true
 return false

func step(delta:float) -> void:
 events.clear()
 if not is_finite(delta) or delta<=0.0:return
 _rest_time+=minf(delta,0.25)
 while _rest_time+EPS>=STEP:
  _rest_time=maxf(0.0,_rest_time-STEP)
  if moving():_substep(STEP)
  else:
   # A motionless ball may still spin around the vertical axis. This rotates
   # the graphics and decays naturally without keeping the turn locked.
   for b in balls:
    if b.active and absf(float(b.spin.y))>EPS:
     var spin:Vector3=b.spin
     spin.y=move_toward(spin.y,0.0,SPIN_DECEL*STEP)
     b.spin=spin
     b.rotation=(Quaternion(Vector3.UP,spin.y*STEP)*Quaternion(b.rotation)).normalized()

func _substep(dt:float) -> void:
 # Fractional-time hits are solved before advancing the remainder, including glancing hits.
 for b in balls:
  if b.active:_cloth(b,dt)
 var remaining:=dt
 var rounds:=0
 while remaining>EPS and rounds<32:
  var hit:=_first_hit(remaining)
  if hit.is_empty():
   _advance(remaining)
   break
  var t:=float(hit.time)
  _advance(t)
  remaining-=t
  match hit.kind:
   "ball":_collide_pair(balls[hit.a],balls[hit.b])
   "jaw":_collide_rail(balls[hit.a],(Vector2(balls[hit.a].position)-Vector2(_jaws[hit.b].point)).normalized())
   "rail":_collide_rail(balls[hit.a],_rails[hit.b].normal)
  rounds+=1
 if rounds>=32 and remaining>EPS:_advance(remaining)
 for b in balls:
  if b.active:_capture(b)

func _first_hit(limit:float) -> Dictionary:
 var best:=limit+EPS
 var ret:Dictionary={}
 for i in balls.size():
  var a:=balls[i]
  var va:Vector2=a.velocity
  if not a.active:continue
  var p:Vector2=a.position
  for j in range(i+1,balls.size()):
   var b:=balls[j]
   if not b.active:continue
   var diff:=Vector2(b.position)-p
   if absf(diff.x)>DIAMETER+MAX_SPEED*2.0*limit or absf(diff.y)>DIAMETER+MAX_SPEED*2.0*limit:continue
   var t:=_time_of_circle_hit(diff,Vector2(b.velocity)-va,DIAMETER,best)
   if t<best:best=t;ret={"kind":"ball","a":i,"b":j,"time":t}
  if va.length_squared()<EPS:continue
  # Only balls within this step's reach of the cushion need geometry queries.
  if absf(p.x) < HALF_WIDTH-RADIUS-MAX_SPEED*limit and absf(p.y) < HALF_LENGTH-RADIUS-MAX_SPEED*limit:
   continue
  for j in _rails.size():
   var rail:=_rails[j]
   var n:Vector2=rail.normal
   var approach:=va.dot(n)
   if approach>=-EPS:continue
   var axis:int=rail.axis
   var d:=(p[axis]-float(rail.edge))*n[axis]-RADIUS
   if d < -0.003:continue # Already in the throat; don't snap behind a cushion.
   var t:=maxf(0.0,-d/approach)
   if t>=best:continue
   var lengthwise:=p[1-axis]+va[1-axis]*t
   if lengthwise>=float(rail.lo) and lengthwise<=float(rail.hi):
    best=t;ret={"kind":"rail","a":i,"b":j,"time":t}
  for j in _jaws.size():
   var jaw:=_jaws[j]
   var t:=_time_of_circle_hit(p-Vector2(jaw.point),va,RADIUS+float(jaw.radius),best)
   if t<best:best=t;ret={"kind":"jaw","a":i,"b":j,"time":t}
 if best>limit:return {}
 return ret

func _time_of_circle_hit(delta:Vector2,v:Vector2,r:float,limit:float) -> float:
 var slope:=delta.dot(v)
 if slope>=-EPS:return INF
 var distance:=delta.length_squared()-r*r
 if distance<=0.0:return 0.0
 var speed:=v.length_squared()
 if speed<EPS or distance> -2.0*slope*limit:return INF
 var discriminant:=slope*slope-speed*distance
 if discriminant<0.0:return INF
 return distance/(-slope+sqrt(discriminant))

func _advance(dt:float) -> void:
 if dt<=0.0:return
 for b in balls:
  if not b.active:continue
  b.position+=Vector2(b.velocity)*dt
  var omega:Vector3=b.spin
  var radians:=omega.length()*dt
  if radians>EPS:b.rotation=(Quaternion(omega.normalized(),radians)*Quaternion(b.rotation)).normalized()

func _cloth(b:Dictionary,dt:float) -> void:
 var v:Vector2=b.velocity
 var w:Vector3=b.spin
 var slip:=v+Vector2(w.z,-w.x)*RADIUS
 if slip.length_squared()>0.000004:
  var dv:=-slip.limit_length(minf(SLIDE_DECEL*dt,slip.length()/3.5))
  v+=dv
  w+=Vector3(-dv.y,0,dv.x)*(2.5/RADIUS)
 else:
  v=v.move_toward(Vector2.ZERO,ROLL_DECEL*dt)
  w.x=v.y/RADIUS;w.z=-v.x/RADIUS
 w.y=move_toward(w.y,0.0,SPIN_DECEL*dt)
 if v.length_squared()<0.000004 and Vector2(w.x,w.z).length_squared()<0.012:
  v=Vector2.ZERO;w.x=0;w.z=0
 b.velocity=v;b.spin=w

func _collide_pair(a:Dictionary,b:Dictionary) -> void:
 var offset:=Vector2(b.position)-Vector2(a.position)
 var n:=offset.normalized()
 if n.is_zero_approx():n=Vector2.RIGHT
 var t:=Vector2(-n.y,n.x)
 var dv:=Vector2(b.velocity)-Vector2(a.velocity)
 var approach:=dv.dot(n)
 if approach >= -EPS:return
 var jn:=-(1.0+BALL_RESTITUTION)*approach*0.5
 var wa:Vector3=a.spin
 var wb:Vector3=b.spin
 var relative_tangent:=dv.dot(t)+(wa.y+wb.y)*RADIUS
 var jt:=clampf(-relative_tangent/7.0,-0.035*jn,0.035*jn)
 var impulse:=n*jn+t*jt
 a.velocity-=impulse;b.velocity+=impulse
 var yaw:=Vector3.UP*(jt*2.5/RADIUS)
 a.spin=wa+yaw;b.spin=wb+yaw
 var correction:=n*maxf(0.0,(DIAMETER-offset.length())*0.5+EPS)
 a.position-=correction;b.position+=correction
 events.append({"kind":"ball","ball":a.id,"other":b.id,"position":(a.position+b.position)*0.5,"impulse":MASS*jn,"pocket":-1})

func _collide_rail(b:Dictionary,n:Vector2) -> void:
 var v:Vector2=b.velocity
 var normal_speed:=v.dot(n)
 if normal_speed>=-EPS:return
 var jn:=-(1.0+RAIL_RESTITUTION)*normal_speed
 var t:=Vector2(-n.y,n.x)
 var w:Vector3=b.spin
 var tangent_speed:=v.dot(t)+w.y*RADIUS
 var jt:=clampf(-tangent_speed/3.5,-0.17*jn,0.17*jn)
 b.velocity=v+n*jn+t*jt
 w.y+=jt*2.5/RADIUS
 b.spin=w
 b.position+=n*EPS
 events.append({"kind":"rail","ball":b.id,"other":-1,"position":b.position-n*RADIUS,"impulse":MASS*jn,"pocket":-1})

func _capture(b:Dictionary) -> void:
 var p:Vector2=b.position
 var x:=absf(p.x)
 var z:=absf(p.y)
 var pocket:=-1
 # Cross an actual throat, not a proximity trigger on the playing surface.
 if x>=HALF_WIDTH+SIDE_JAW+0.013 and z<SIDE_GAP*0.5:
  pocket=2 if p.x<0.0 else 3
 elif x>HALF_WIDTH-0.037 and z>HALF_LENGTH-0.037 and (x-HALF_WIDTH)+(z-HALF_LENGTH)>0.017:
  pocket=(0 if p.y<0.0 else 4)+(0 if p.x<0.0 else 1)
 if pocket>=0:
  events.append({"kind":"pocket","ball":b.id,"other":-1,"position":p,"impulse":MASS*Vector2(b.velocity).length(),"pocket":pocket})
  b.active=false;b.velocity=Vector2.ZERO;b.spin=Vector3.ZERO
