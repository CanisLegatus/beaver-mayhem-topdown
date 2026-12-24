extends Node3D
## Hinged doors are modeled leaves, not menu transitions. The station uses a planar
## pedestrian controller, so collision queries are in the same local XZ frame as it.
signal door_sound(cue: String, at: Vector3)

const RADIUS := .19
const LEAF_CLEARANCE := RADIUS + .04
const REACH := 1.52
const SWING := deg_to_rad(88.)
const SWING_SPEED := deg_to_rad(128.)
const DOORS := [
 ["wc",5.05,-4.35,1.18,"leafpublic","В уборную"],["staff",5.05,.95,1.18,"leafpublic","Служебное помещение"],
 ["cubicle_a",8.03,-6.15,.85,"leafcubicle","Кабинка"],["cubicle_b",8.03,-4.20,.85,"leafcubicle","Кабинка"],
 ["janitor",8.75,2.35,.86,"leafjanitor","Кладовая"]]
var leaves:Array[Dictionary]=[]
var walls:Array[Rect2]=[]
var active_count:=0

func rect(x0:float,x1:float,z0:float,z1:float)->void:
 walls.append(Rect2(Vector2(x0,z0),Vector2(x1-x0,z1-z0)))

func partition(x:float,lo:float,hi:float,indices:Array)->void:
 var cursor:=lo
 for i in indices:
  var row:Array=DOORS[i]
  var a:float=row[2]-row[3]*.5
  rect(x-.043,x+.043,cursor,a);cursor=row[2]+row[3]*.5
 rect(x-.043,x+.043,cursor,hi)

func install(owner_style:String,prefix:String)->void:
 partition(5.05,-7.68,4.03,[0,1]);partition(8.03,-7.46,-3.15,[2,3]);partition(8.75,1.58,3.87,[4])
 rect(5.05,10.94,-7.52,-7.44);rect(5.05,10.94,-1.38,-1.30);rect(5.05,10.94,3.84,3.92);rect(10.90,10.98,-7.5,3.88)
 rect(8.03,10.94,-5.21,-5.13);rect(8.03,10.94,-3.19,-3.11);rect(8.75,10.94,1.54,1.62)
 if owner_style=="beaver":
  # Door arcs and the aisle are unchanged; only the modeled bowl and sink footprints block feet.
  rect(9.78,10.89,-6.42,-5.95);rect(9.78,10.89,-4.45,-3.98)
  rect(5.89,6.65,-7.42,-6.91);rect(6.84,7.60,-7.42,-6.91)
 if owner_style=="neutral":
  rect(6.84,7.58,3.13,3.56);rect(6.38,6.70,3.14,3.54)
 for row in DOORS:
  var scene:=load(prefix+"near/"+str(row[4])+".scn") as PackedScene
  var pivot:=Node3D.new();pivot.name=str(row[0]);add_child(pivot)
  pivot.position=Vector3(row[1],0.,row[2]-row[3]*.5)
  pivot.add_child(scene.instantiate())
  leaves.append({"node":pivot,"p":Vector2(pivot.position.x,pivot.position.z),"width":float(row[3]),"a":0.,"goal":0.,"label":row[5],"blocked":false,"opening_sound_pending":false})

static func tip(leaf:Dictionary,angle:float,length:float)->Vector2:
 return leaf.p+Vector2(sin(angle),cos(angle))*length

static func distance_to_segment(p:Vector2,a:Vector2,b:Vector2)->float:
 return p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))

func blocks_leaf(p:Vector2)->bool:
 for leaf in leaves:
  var extension:float=leaf.width+LEAF_CLEARANCE
  if absf(p.x-leaf.p.x)>extension or absf(p.y-leaf.p.y)>extension:continue
  if distance_to_segment(p,leaf.p,tip(leaf,leaf.a,leaf.width-.03))<LEAF_CLEARANCE:return true
 return false

func permits(p:Vector2)->bool:
 if blocks_leaf(p):return false
 if p.x<4.74:return true
 if p.x>10.94-RADIUS or p.y< -7.46+RADIUS or p.y>3.88-RADIUS:return false
 for wall in walls:
  if wall.grow(RADIUS).has_point(p):return false
 return true

func _visible(p:Vector2,h:Vector2,idx:int)->bool:
 for wall in walls:
  if wall.has_point(p) or wall.has_point(h):return false
  var a:=wall.position;var b:=wall.end;var c:=Vector2(b.x,a.y);var corner:=Vector2(a.x,b.y)
  if Geometry2D.segment_intersects_segment(p,h,a,c)!=null or Geometry2D.segment_intersects_segment(p,h,c,b)!=null or Geometry2D.segment_intersects_segment(p,h,b,corner)!=null or Geometry2D.segment_intersects_segment(p,h,corner,a)!=null:return false
 for j in leaves.size():
  if j==idx:continue
  var other:=leaves[j]
  if Geometry2D.segment_intersects_segment(p,h,other.p,tip(other,other.a,other.width))!=null:return false
 return true

func _reach_distance(p:Vector2,idx:int,limit:float)->float:
 var leaf:=leaves[idx]
 # The frame stays still while the handle swings out of sight. Either can
 # provide a legitimate target, but neither can be operated through a wall.
 var frame:Vector2=leaf.p+Vector2(0.,leaf.width*.5)
 var handle:=tip(leaf,leaf.a,leaf.width-.13)
 var d:=p.distance_to(frame)
 var h:=p.distance_to(handle)
 if minf(d,h)>limit:return INF
 var distance:=INF
 if d<=limit and _visible(p,frame,idx):distance=d
 if h<distance and h<=limit and _visible(p,handle,idx):distance=h
 return distance

func eligible(p:Vector2)->int:
 if p.x<3.4 or p.y>4.04:return -1
 var best:=REACH;var idx:=-1
 for i in leaves.size():
  var distance:=_reach_distance(p,i,best)
  if distance<best:best=distance;idx=i
 return idx

func reachable(p:Vector2,idx:int,grace:=0.)->bool:
 return idx>=0 and idx<leaves.size() and _reach_distance(p,idx,REACH+grace)<INF

func _clear_swing(l:Dictionary,p:Vector2,dest:float)->bool:
 if not p.is_finite():return true
 var start:float=l.a
 for k in range(1,13):
  var end:=tip(l,lerpf(start,dest,float(k)/12.),l.width-.03)
  if distance_to_segment(p,l.p,end)<LEAF_CLEARANCE:return false
 return true

func toggle(idx:int,p:Vector2)->void:
 if idx<0 or idx>=leaves.size():return
 var l:=leaves[idx]
 l.blocked=false
 if not is_zero_approx(l.goal):
  l.goal=0.
  l.opening_sound_pending=false
 else:
  # Resume an interrupted swing in the same direction. If the leaf is still
  # closed and the player is in its normal arc, open away from them.
  var dir:=1. if l.a>=0. else -1.
  if is_zero_approx(l.a) and not _clear_swing(l,p,SWING) and _clear_swing(l,p,-SWING):dir=-1.
  l.goal=dir*SWING
  l.opening_sound_pending=true
 active_count=leaves.size()

func advance(dt:float,p:Vector2)->void:
 if active_count==0:return
 active_count=0
 for l in leaves:
  var old:float=l.a
  if is_equal_approx(old,l.goal):continue
  active_count+=1
  var dest:=move_toward(old,l.goal,SWING_SPEED*dt)
  # Never pass the avatar even if it obstructs a leaf halfway through its swing.
  var pieces:=maxi(1,ceili(absf(dest-old)/deg_to_rad(2.)))
  l.blocked=false
  for k in pieces:
   var a:=lerpf(old,dest,float(k+1)/pieces)
   if p.is_finite() and distance_to_segment(p,l.p,tip(l,a,l.width-.03))<LEAF_CLEARANCE:
    l.blocked=true
    break
   l.a=a;l.node.rotation.y=a
  if is_equal_approx(old,l.a):continue
  var h:=tip(l,l.a,l.width-.13)
  var at:=to_global(Vector3(h.x,1.05,h.y))
  if l.opening_sound_pending:
   l.opening_sound_pending=false
   door_sound.emit("annex_open",at)
  elif is_zero_approx(l.goal) and is_zero_approx(l.a):
   door_sound.emit("annex_close",at)
