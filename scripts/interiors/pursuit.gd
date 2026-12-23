extends RefCounted
## A single doorway session. No global updates, spawned enemies or copies.
## `eligible` supplied by the game is its real live hostile relationship check.
const DEFAULT_VIEW_RANGE:=520.0
const WAYPOINT_RADIUS:=8.0
const DOOR_RADIUS:=12.0
const START_DELAY:=0.55
const STEP_STAGGER:=0.14
const GIVE_UP_AFTER:=14.0
const MAX_FRAME_ADVANCE:=0.1

var entrance_id:=""
var approach:=Vector2.INF
var elapsed:=0.0
var _pending:Dictionary={}
var _inside:Dictionary={}

func begin(portal:Dictionary,observer:Vector2,actors:Array,eligible:Callable,sight:Callable,route:Callable,view_range:=DEFAULT_VIEW_RANGE,tracked:Callable=Callable())->int:
 # A remount (e.g. service panel) must not reset which actors already entered.
 if not entrance_id.is_empty():return _pending.size() if portal.get("id","")==entrance_id else 0
 var entry_id:=str(portal.get("id",""))
 var destination:Variant=portal.get("approach",Vector2.INF)
 if entry_id.is_empty() or not (destination is Vector2) or not destination.is_finite() or not observer.is_finite():return 0
 if not eligible.is_valid() or not sight.is_valid() or not route.is_valid() or view_range<=0.0:return 0
 entrance_id=entry_id;approach=destination;elapsed=0.0
 for actor in actors:
  if not is_instance_valid(actor) or not (actor is Node2D):continue
  var id:int=actor.get_instance_id()
  if _pending.has(id) or not _live(actor) or not actor.is_visible_in_tree() or not eligible.call(actor):continue
  var origin:Vector2=actor.global_position
  if not origin.is_finite() or origin.distance_squared_to(observer)>view_range*view_range:continue
  if not sight.call(observer,origin) and not (tracked.is_valid() and tracked.call(actor)):continue
  var waypoints:=_checked_path(route.call(actor,approach),approach)
  if waypoints.is_empty():continue
  _pending[id]={"actor":weakref(actor),"points":waypoints,"index":0,"start":START_DELAY+STEP_STAGGER*_pending.size()}
 return _pending.size()

func reinforce(actor,route:Callable)->bool:
 if entrance_id.is_empty() or not _live(actor):return false
 var id:int=actor.get_instance_id()
 if _pending.has(id) or _inside.has(id):return false
 var waypoints:=_checked_path(route.call(actor,approach),approach)
 if waypoints.is_empty():return false
 _pending[id]={"actor":weakref(actor),"points":waypoints,"index":0,"start":elapsed+STEP_STAGGER*_pending.size(),"until":elapsed+GIVE_UP_AFTER+actor.position.distance_to(approach)/60.0}
 return true

func _checked_path(route:Variant,target:Vector2)->PackedVector2Array:
 var result:=PackedVector2Array()
 if not (route is PackedVector2Array or route is Array) or route.is_empty():return result
 for point in route:
  if not (point is Vector2) or not point.is_finite():return PackedVector2Array()
  result.append(point)
 if result[-1].distance_squared_to(target)>DOOR_RADIUS*DOOR_RADIUS:return PackedVector2Array()
 return result

func _live(actor)->bool:
 return is_instance_valid(actor) and actor.is_inside_tree() and not actor.is_queued_for_deletion()

## `move` must move the same actor with the outside collision/navigation
## rules, even if the rest of the world is paused. It can leave a blocked
## actor stationary; route progress uses the real pose, never an ETA alone.
## `enter` is the actual room bridge. Return false if entry is blocked; the
## actor stays at the threshold and retries on a later frame.
func advance(portal_id:String,dt:float,eligible:Callable,move:Callable,enter:Callable)->Array:
 var crossed:Array=[]
 if portal_id!=entrance_id or entrance_id.is_empty() or not is_finite(dt) or dt<=0.0:return crossed
 if not eligible.is_valid() or not move.is_valid() or not enter.is_valid():return crossed
 var step:=minf(dt,MAX_FRAME_ADVANCE)
 elapsed+=step
 for id in _pending.keys():
  if entrance_id!=portal_id:break
  var record:Dictionary=_pending[id]
  if elapsed>=record.get("until",GIVE_UP_AFTER):
   _pending.erase(id);continue
  var actor=record.actor.get_ref()
  if not _live(actor) or not eligible.call(actor) or not actor.global_position.is_finite():
   _pending.erase(id)
   continue
  if elapsed<record.start:continue
  var points:PackedVector2Array=record.points
  var index:int=record.index
  while index<points.size() and actor.global_position.distance_squared_to(points[index])<=WAYPOINT_RADIUS*WAYPOINT_RADIUS:index+=1
  record.index=index
  if index<points.size():
   move.call(actor,points[index],step)
  elif actor.global_position.distance_squared_to(approach)>DOOR_RADIUS*DOOR_RADIUS:
   move.call(actor,approach,step)
  if not _live(actor) or not eligible.call(actor):
   _pending.erase(id)
   continue
  # Don't skip an intermediate turn when the actor happens to be near the door.
  if index<points.size()-1 or actor.global_position.distance_squared_to(approach)>DOOR_RADIUS*DOOR_RADIUS:continue
  if not enter.call(actor):continue
  if entrance_id!=portal_id:break
  _inside[id]=record.actor
  _pending.erase(id)
  crossed.append(actor)
  if entrance_id!=portal_id:break
 return crossed

func pending_count()->int:return _pending.size()

## Called before releasing the room. Uncrossed actors simply resume their
## real outdoor pose; crossed actors are returned for room-owned cleanup.
func cancel(portal_id:String)->Array:
 var crossed:Array=[]
 if portal_id!=entrance_id or entrance_id.is_empty():return crossed
 for ref in _inside.values():
  var actor=ref.get_ref()
  if _live(actor):crossed.append(actor)
 _inside.clear();_pending.clear();entrance_id="";elapsed=0.0;approach=Vector2.INF
 return crossed
