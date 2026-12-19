extends RefCounted
const Data=preload("res://scripts/world/world_data.gd")
# Task owns every generated object until the completed result is taken.
# The cancellation lock is the only mutable object shared across threads.
var _mutex:=Mutex.new()
var _cancelled:=false
func cancel()->void:
 _mutex.lock()
 _cancelled=true
 _mutex.unlock()
func cancelled()->bool:
 _mutex.lock()
 var value:=_cancelled
 _mutex.unlock()
 return value
func prepare(seed_value:int)->Dictionary:
 if cancelled():return {}
 var started:=Time.get_ticks_msec()
 var candidate=Data.new()
 candidate.generate(seed_value,11,false,cancelled)
 if cancelled():
  candidate.investigation.model=null
  candidate.generation_cancel=Callable()
  return {}
 return {"model":candidate,"generation_ms":Time.get_ticks_msec()-started}


# Index reconstruction, decompression, and I/O happen outside the scene thread.
func prepare_fixed()->Dictionary:
 if cancelled():return {}
 var started:=Time.get_ticks_msec()
 var candidate=Data.new()
 var pack=preload("res://scripts/world/fixed_world_pack.gd").new()
 if not pack.open_into(candidate):return {"error":pack.failed}
 var start:=Vector2i(candidate.spawn/800.)
 for y in range(start.y-1,start.y+2):
  for x in range(start.x-1,start.x+2):
   var cell:=Vector2i(x,y)
   if cancelled():return {}
   if candidate.topology.world.has_point(cell) and candidate.chunk_at(cell).is_empty():return {"error":pack.failed}
 return {"model":candidate,"generation_ms":Time.get_ticks_msec()-started}
