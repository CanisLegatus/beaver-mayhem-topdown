extends RefCounted
var points=PackedVector2Array()
var index=0
var clock=0.0
var target=Vector2.INF
var revision=-1
var direct=false
func direction(game,pos:Vector2,goal:Vector2,dt:float)->Vector2:
 var result=route_direction(game,pos,goal,dt)
 if is_instance_valid(game.strategy):
  var avoided=game.strategy.avoid(pos,result)
  if not game.level.blocked(pos+avoided*30,18):return avoided
 return result
func route_direction(game,pos:Vector2,goal:Vector2,dt:float)->Vector2:
 clock-=dt
 var changed=revision!=game.level.nav_revision or goal.distance_to(target)>80
 var deviated=index<points.size() and points[index].distance_to(pos)>140
 if changed or deviated or (clock<=0 and (direct or points.is_empty() or index>=points.size())):
  target=goal;revision=game.level.nav_revision;clock=.35
  direct=game.level.planner.clear_body(game.level,pos,goal) and not game.level.blocked(pos.move_toward(goal,40),18)
  if not direct:points=game.level.planner.path(game.level,pos,goal);index=0
 if direct:return (goal-pos).normalized() if pos.distance_to(goal)>8 else Vector2.ZERO
 while index<points.size() and pos.distance_to(points[index])<7:index+=1
 if index<points.size():return (points[index]-pos).normalized()
 clock=0
 return Vector2.ZERO
