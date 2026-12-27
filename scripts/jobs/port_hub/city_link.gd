extends RefCounted
## Explicit campaign binding only. The standalone preview uses its isolated
## city-stock simulation. No automatic changes to a random faction or zone.
var state
var destination:=""
func bind(world_state, zone:String)->bool:
 if not is_instance_valid(world_state) or zone=="frontier" or not world_state.territories.has(zone):return false
 state=world_state;destination=zone;return true
func stock()->float:
 if not is_instance_valid(state) or not state.territories.has(destination):return 100.
 return float(state.territories[destination].stock)
func settle(route:String, amount:float)->bool:
 if route!=destination or not is_instance_valid(state) or not state.territories.has(destination):return false
 var t:Dictionary=state.territories[destination]
 if not t.get("supplied",false) or not is_finite(amount) or amount<=0.:return false
 t.stock=clampf(float(t.stock)+amount,0.,100.)
 return true
