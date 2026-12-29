extends RefCounted
## The old native worker is optional. Only public two-seat throw-in Durak
## observation is translated. Every response is remapped against legal actions.
const Adapter=preload("res://scripts/cards/poker_durak/foolfish_observer.gd")
var bridge:Object
var observation:Dictionary={}
var elapsed:=0.
func begin(value:Dictionary)->bool:
 var position:=Adapter.position(value)
 if position.is_empty():return false
 if not is_instance_valid(bridge):
  if OS.has_feature("android") and ResourceLoader.exists("res://scripts/minigames/guard_foolfish_process.gd"):
   bridge=load("res://scripts/minigames/guard_foolfish_process.gd").new()
  elif ClassDB.class_exists(&"BeaverFoolfish") and ClassDB.can_instantiate(&"BeaverFoolfish"):
   bridge=ClassDB.instantiate(&"BeaverFoolfish")
 if not is_instance_valid(bridge) or not bool(bridge.call(&"begin",position,30)):return false
 observation=value.duplicate(true);elapsed=0.;return true
func busy()->bool:return not observation.is_empty()
func poll(dt:float)->Dictionary:
 if not busy():return {"ready":true,"action":{}}
 elapsed+=dt
 var reply:=String(bridge.call(&"poll_move"))
 if reply.is_empty() and elapsed<.24:return {"ready":false}
 var action:=Adapter.match_legal(observation,reply)
 cancel()
 return {"ready":true,"action":action}
func cancel()->void:
 if is_instance_valid(bridge):bridge.call(&"cancel")
 observation={}
