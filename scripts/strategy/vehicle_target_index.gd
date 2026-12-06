extends RefCounted
# Per-physics-frame spatial snapshot shared by all nearby fighters. A moved vehicle updates
# its bucket immediately so AI before and after the vehicle's tick sees the correct position.
const CELL=650.0
var frame=-1
var source_size=-1
var buckets={}
var entries={}

func bucket(pos:Vector2)->Vector2i:return Vector2i((pos/CELL).floor())

func rebuild(nodes:Dictionary,physics_frame:int):
 frame=physics_frame;source_size=nodes.size()
 buckets.clear();entries.clear()
 var ordinal=0
 for node in nodes.values():
  if is_instance_valid(node) and not node.is_queued_for_deletion():
   var key=bucket(node.position)
   var entry={"node":node,"ordinal":ordinal,"cell":key}
   entries[node]=entry
   add(key,entry)
  ordinal+=1

func add(key:Vector2i,entry:Dictionary):
 if not buckets.has(key):buckets[key]=[]
 buckets[key].append(entry)

func moved(node):
 if not entries.has(node):return
 var entry=entries[node]
 var previous:Vector2i=entry.cell
 var key=bucket(node.position)
 if previous==key:return
 buckets[previous].erase(entry)
 if buckets[previous].is_empty():buckets.erase(previous)
 entry.cell=key
 add(key,entry)

func nearby(nodes:Dictionary,pos:Vector2,radius_squared:float,physics_frame:int)->Array:
 if frame!=physics_frame or source_size!=nodes.size():rebuild(nodes,physics_frame)
 if buckets.is_empty() or radius_squared<=0:return []
 var radius=sqrt(radius_squared)
 var first=bucket(pos-Vector2.ONE*radius);var last=bucket(pos+Vector2.ONE*radius)
 var eligible=[]
 for y in range(first.y,last.y+1):
  for x in range(first.x,last.x+1):
   for entry in buckets.get(Vector2i(x,y),[]):
    var node=entry.node
    if is_instance_valid(node) and node.position.distance_squared_to(pos)<radius_squared:eligible.append(entry)
 # Preserve Dictionary insertion order for strictly equal-distance targets.
 if eligible.size()>1:eligible.sort_custom(func(a,b):return a.ordinal<b.ordinal)
 return eligible.map(func(entry):return entry.node)
