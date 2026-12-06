extends RefCounted
var points=PackedVector2Array()
var index=0
var clock=0.0
var target=Vector2.INF
var revision=-1
var direct=false
var progress=Vector2.INF
var progress_time=0.0
var stalled=0.0
var detour_time=0.0
var bypass=Vector2.ZERO
var bypass_chosen=false
var lookahead_clock=0.0
var awaiting_path=false
func direction(game,pos:Vector2,goal:Vector2,dt:float)->Vector2:
 var result=route_direction(game,pos,goal,dt)
 progress_time+=dt;detour_time=maxf(0,detour_time-dt)
 if not progress.is_finite():progress=pos
 if progress_time>=.6:
  stalled=stalled+progress_time if pos.distance_to(progress)<8 and pos.distance_to(goal)>60 else 0.0
  progress=pos;progress_time=0.0
  if stalled>1.8:
   points.clear();index=0;clock=0;detour_time=.7;stalled=0.0;bypass=Vector2.ZERO;bypass_chosen=false
 if detour_time>0:
  if not bypass_chosen:
   bypass=choose_bypass(game,pos,goal,result);bypass_chosen=true
  if bypass!=Vector2.ZERO and game.level.planner.clear_body(game.level,pos,pos+bypass*40.0):return bypass
 else:bypass=Vector2.ZERO
 if is_instance_valid(game.strategy):
  var avoided=game.strategy.avoid(pos,result)
  if avoided.is_equal_approx(result) or not game.level.blocked(pos+avoided*30,18):return avoided
 return result
func choose_bypass(game,pos:Vector2,goal:Vector2,route:Vector2)->Vector2:
 var forward=(goal-pos).normalized()
 var best=Vector2.ZERO;var best_score=-INF
 for angle in [0.0,-.6,.6,-1.15,1.15,-1.7,1.7,PI]:
  var direction=forward.rotated(angle);var probe=pos+direction*92.0
  if game.level.blocked(probe,22) or not game.level.planner.clear_body(game.level,pos,probe):continue
  var score=direction.dot(forward)*.7+direction.dot(route)*.3
  if game.level.planner.clear_body(game.level,probe,probe.move_toward(goal,100.0)):score+=.6
  if score>best_score:best=direction;best_score=score
 return best

func route_direction(game,pos:Vector2,goal:Vector2,dt:float)->Vector2:
 clock-=dt;lookahead_clock-=dt
 var planner=game.level.planner
 var topology_changed=false
 if revision!=planner.revision and revision>=0:
  topology_changed=planner.route_changed(pos,goal,points,index,revision)
  if not topology_changed:revision=planner.revision
 var changed=revision<0 or topology_changed or goal.distance_to(target)>80
 var deviated=index<points.size() and points[index].distance_to(pos)>140
 var claimed=false
 if changed or (not awaiting_path and (deviated or (clock<=0 and (direct or points.is_empty() or index>=points.size())))):
  if game.level.is_processing():
   if not planner.claim_query():
    if index<points.size() and game.level.loaded.has(Vector2i(points[index]/800)):
     if not topology_changed or planner.clear_body(game.level,pos,points[index]):return (points[index]-pos).normalized()
    return Vector2.ZERO
   claimed=true
  target=goal;revision=planner.revision;clock=.35
  direct=planner.clear_body(game.level,pos,goal) and not game.level.blocked(pos.move_toward(goal,40),18)
  awaiting_path=not direct
  if topology_changed or direct:
   points=PackedVector2Array();index=0
 if awaiting_path:
  var paths=planner.request_paths(game.level,"agent:"+str(get_instance_id()),pos,[goal],claimed)
  if paths!=null:
   if not paths[0].is_empty() and not planner.clear_body(game.level,pos,paths[0][0]):
    paths[0]=PackedVector2Array()
   awaiting_path=false
   clock=.35
   points=paths[0]
   index=0
  elif index<points.size() and not game.level.loaded.has(Vector2i(points[index]/800)):
   return Vector2.ZERO
 if direct:return (goal-pos).normalized() if pos.distance_to(goal)>8 else Vector2.ZERO
 while index<points.size() and pos.distance_to(points[index])<7:index+=1
 if index<points.size():
  if index+2<points.size() and lookahead_clock<=0:
   lookahead_clock=.16
   if game.level.planner.clear_body(game.level,pos,points[index+2]):index+=2
  return (points[index]-pos).normalized()
 return Vector2.ZERO
