extends SceneTree

const Pursuit=preload("res://scripts/interiors/pursuit.gd")
var checks:=0
var failures:=0
var sent:Array=[]
var routes:Array=[]
var blocked:=false
var admit:=true

func _initialize()->void:call_deferred("run")
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(what)
func actor(p:Vector2,hostile:=true,route_ok:=true)->Node2D:
 var node:=Node2D.new()
 root.add_child(node)
 node.position=p;node.set_meta("hostile",hostile);node.set_meta("route_ok",route_ok)
 return node
func eligible(node:Node2D)->bool:return node.get_meta("hostile",false)
func sight(_p:Vector2,dest:Vector2)->bool:return dest.y!=20.0
func route(node:Node2D,target:Vector2)->Array:
 routes.append(node)
 return [Vector2(45.0,-36.0),target] if node.get_meta("route_ok") else [target+Vector2(50,0)]
func move(node:Node2D,target:Vector2,dt:float)->void:
 if not blocked:node.global_position=node.global_position.move_toward(target,85.0*dt)
func enter(node:Node2D)->bool:
 if not admit:return false
 sent.append(node)
 return true
func act(p,seconds:float,id:="door-a")->void:
 for i in range(ceili(seconds*20.0)):p.advance(id,0.05,eligible,move,enter)

func run()->void:
 var p:=Pursuit.new()
 var portal:={"id":"door-a","approach":Vector2(110,0)}
 var visible:=actor(Vector2(15,0))
 var hidden:=actor(Vector2(15,8));hidden.hide()
 var wall:=actor(Vector2(15,20))
 var neutral:=actor(Vector2(15,30),false)
 var remote:=actor(Vector2(600,0))
 var no_route:=actor(Vector2(25,0),true,false)
 var doomed:=actor(Vector2(30,5))
 check(p.begin(portal,Vector2.ZERO,[visible,visible,hidden,wall,neutral,remote,no_route,doomed],eligible,sight,route)==2,"Only unique visible hostile actors with actual door paths queue")
 check(routes==[visible,no_route,doomed],"Hidden, occluded, neutral and distant bodies never request navigation")
 doomed.free()
 check(p.begin(portal,Vector2.ZERO,[],eligible,sight,route)==2,"A repeated mount cannot reset a pending entrance")
 act(p,1.0,"door-b")
 check(is_zero_approx(p.elapsed) and sent.is_empty(),"Unrelated entrance cannot advance or steal actors")
 act(p,0.50)
 check(visible.position==Vector2(15,0) and p.pending_count()==1,"Grace window; destroyed actor leaves the capture")
 blocked=true
 act(p,2.0)
 check(sent.is_empty() and visible.position==Vector2(15,0),"An elapsed timer may never teleport an obstructed pursuer")
 blocked=false;admit=false
 act(p,3.0)
 check(visible.position.distance_to(portal.approach)<=12.0 and sent.is_empty(),"Actor walks to precise approach; blocked room waits")
 admit=true
 act(p,1.0)
 check(sent==[visible] and p.pending_count()==0,"Actual actor crosses once without duplication")
 act(p,2.0)
 check(sent.size()==1,"Continued room time cannot re-enter an actor")
 check(p.cancel("door-b").is_empty() and p.entrance_id=="door-a","Wrong room exit does not clear the capture")
 check(p.cancel("door-a")==[visible] and p.entrance_id.is_empty(),"Correct room exit returns the exact crossed actor for cleanup")
 var early:=actor(Vector2(20,0))
 p.begin(portal,Vector2.ZERO,[early],eligible,sight,route)
 act(p,0.7)
 var exit_pose:=early.position
 check(p.cancel("door-a").is_empty(),"Early exit cancels uncrossed actors")
 act(p,2.0)
 check(early.position==exit_pose and sent.size()==1,"No movement or delayed entry after exit")
 early.position=Vector2(20,0)
 p.begin(portal,Vector2.ZERO,[early],eligible,sight,route)
 early.set_meta("hostile",false)
 act(p,2.0)
 check(p.pending_count()==0 and sent.size()==1,"Hostility changes while waiting abort the pursuit")
 p.cancel("door-a")
 early.set_meta("hostile",true)
 p.begin(portal,Vector2.ZERO,[early],eligible,sight,route)
 blocked=true
 act(p,15.0)
 check(p.pending_count()==0 and sent.size()==1,"Unreachable actors timeout without materializing in the room")
 p.cancel("door-a")
 blocked=false
 var adjacent:=actor(Vector2(111,0))
 p.begin(portal,Vector2.ZERO,[adjacent],eligible,sight,route)
 act(p,0.65)
 check(sent.size()==1 and adjacent.position.y<0.0,"Being next to the door cannot skip a path's required corner")
 act(p,3.0)
 check(sent==[visible,adjacent],"Approach completes after traversing the actual waypoint")
 print("INTERIOR_PURSUIT checks=",checks," failures=",failures)
 quit(1 if failures else 0)
