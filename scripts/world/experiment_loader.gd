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
