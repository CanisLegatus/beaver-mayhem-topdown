extends SceneTree
# Integration-independent regression for cursor order and all live invalidations.
const Runtime=preload("res://scripts/strategy/runtime.gd")
class Data extends RefCounted:
 var people={}
 var zones={}
 func resident_home_buckets()->Dictionary:return zones
func reference(rt)->Array:
 var ids={}
 for zone in rt.state.local_simulation_zones:
  for id in rt.resident_home_buckets.get(zone,[]):ids[id]=true
  for id in rt.resident_guests.get(zone,{}):ids[id]=true
 for id in rt.state.living.displaced:
  if rt.state.local_simulation_zones.has(rt.state.living.displaced[id].destination):ids[id]=true
 return ids.keys()
func _initialize():
 var rt=Runtime.new()
 var data=Data.new()
 for x in 4:
  data.zones[x]=[]
  for n in 600:
   var id="resident-%d-%d"%[x,n];data.zones[x].append(id);data.people[id]={}
 rt.state.local_simulation_zones={0:true,1:true}
 var checked=0;var timing=[[],[]]
 for i in 200:
  if i%20==1:rt.resident_guests={0:{"visitor":true},1:{"resident-0-0":true}}
  if i%20==2:rt.state.living.displaced={"visitor":{"destination":1},"remote":{"destination":3}}
  if i%20==3:rt.state.living.displaced.remote.destination=0
  if i%20==4:rt.state.local_simulation_zones={1:true,0:true}
  if i%20==5:rt.state.local_simulation_zones={0:true,1:true,2:true}
  if i%20==6:rt.state.local_simulation_zones={1:true}
  if i%20==7:rt.resident_guests.clear();rt.state.living.displaced.clear()
  if i%20==8:rt.state.local_simulation_zones={}
  if i%20==9:rt.state.local_simulation_zones={0:true,1:true}
  if i%20==10:data.people=data.people.duplicate();data.zones[1].reverse()
  var got=rt.resident_candidates(data);var expected=reference(rt)
  if got!=expected:printerr("Order/membership mismatch: ",i);quit(1);return
  got.clear()
  if rt.resident_candidates(data)!=expected:printerr("Caller mutated cache");quit(1);return
  checked+=2
  for j in 2:
   var index=(j+i)%2;var start=Time.get_ticks_usec()
   for _k in 5:
    if index==0:reference(rt)
    else:rt.resident_candidates(data)
   timing[index].append((Time.get_ticks_usec()-start)/5.)
 for v in timing:v.sort()
 print("R27CANDIDATES ",checked," order/liveness/ownership checks; repeated query us P50/P95/P99/max baseline=",[timing[0][99],timing[0][189],timing[0][197],timing[0][-1]]," patched=",[timing[1][99],timing[1][189],timing[1][197],timing[1][-1]])
 rt.free();quit()
