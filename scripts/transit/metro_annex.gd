extends Node3D
## Hinged doors are modeled leaves, not menu transitions. The station uses a planar
## pedestrian controller, so collision queries are in the same local XZ frame as it.
const RADIUS := .19
const DOORS := [
 ["wc",5.05,-4.35,1.18,"leafpublic","В уборную"],["staff",5.05,.95,1.18,"leafpublic","Служебное помещение"],
 ["cubicle_a",8.03,-6.15,.85,"leafcubicle","Кабинка"],["cubicle_b",8.03,-4.20,.85,"leafcubicle","Кабинка"],
 ["janitor",8.75,2.35,.86,"leafjanitor","Кладовая"]]
var leaves:Array[Dictionary]=[]
var walls:Array[Rect2]=[]
var player:=Vector2.INF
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
 if owner_style=="neutral":
  rect(6.84,7.58,3.13,3.56);rect(6.38,6.70,3.14,3.54)
 for row in DOORS:
  var scene:=load(prefix+"near/"+str(row[4])+".scn") as PackedScene
  var pivot:=Node3D.new();pivot.name=str(row[0]);add_child(pivot)
  pivot.position=Vector3(row[1],0.,row[2]-row[3]*.5)
  pivot.add_child(scene.instantiate())
  leaves.append({"node":pivot,"p":Vector2(pivot.position.x,pivot.position.z),"width":float(row[3]),"a":0.,"goal":0.,"label":row[5]})

static func tip(leaf:Dictionary,angle:float,length:float)->Vector2:
 return leaf.p+Vector2(sin(angle),cos(angle))*length

static func distance_to_segment(p:Vector2,a:Vector2,b:Vector2)->float:
 return p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))

func permits(p:Vector2)->bool:
 if p.x<4.74:return true
 if p.x>10.94-RADIUS or p.y< -7.46+RADIUS or p.y>3.88-RADIUS:return false
 for wall in walls:
  if wall.grow(RADIUS).has_point(p):return false
 for leaf in leaves:
  if distance_to_segment(p,leaf.p,tip(leaf,leaf.a,leaf.width-.03))<RADIUS+.04:return false
 return true

func eligible(p:Vector2)->int:
 if p.x<3.4 or p.y>4.04:return -1
 var best:=1.52;var idx:=-1
 for i in leaves.size():
  var leaf:=leaves[i];var h:=tip(leaf,leaf.a,leaf.width-.13)
  var d:=p.distance_to(h)
  if d>=best:continue
  var clear:=true
  for wall in walls:
   if wall.has_point(p) or wall.has_point(h):clear=false;break
   var a:=wall.position;var b:=wall.end;var c:=Vector2(b.x,a.y);var corner:=Vector2(a.x,b.y)
   if Geometry2D.segment_intersects_segment(p,h,a,c)!=null or Geometry2D.segment_intersects_segment(p,h,c,b)!=null or Geometry2D.segment_intersects_segment(p,h,b,corner)!=null or Geometry2D.segment_intersects_segment(p,h,corner,a)!=null:clear=false;break
  if not clear:continue
  for j in leaves.size():
   if i==j:continue
   var other:=leaves[j]
   if Geometry2D.segment_intersects_segment(p,h,other.p,tip(other,other.a,other.width))!=null:clear=false;break
  if clear:best=d;idx=i
 return idx

func toggle(idx:int)->void:
 if idx<0 or idx>=leaves.size():return
 var l:=leaves[idx];l.goal=0. if l.goal>0. else deg_to_rad(88.);active_count=leaves.size()

func advance(dt:float,p:Vector2)->void:
 if active_count==0:return
 active_count=0
 for l in leaves:
  var old:float=l.a
  if is_equal_approx(old,l.goal):continue
  active_count+=1
  var dest:=move_toward(old,l.goal,deg_to_rad(128.)*dt)
  # Never pass the avatar even if it obstructs a leaf halfway through its swing.
  var pieces:=maxi(1,ceili(absf(dest-old)/deg_to_rad(2.)))
  for k in pieces:
   var a:=lerpf(old,dest,float(k+1)/pieces)
   if p.is_finite() and distance_to_segment(p,l.p,tip(l,a,l.width-.03))<RADIUS+.045:break
   l.a=a;l.node.rotation.y=a
