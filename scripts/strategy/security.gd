extends RefCounted
const B=preload("res://scripts/strategy/war_balance.gd")
var state
# Province records retain permits and historical evidence. Faction records own enforcement.
var records={}
var memories={}
var player_position=Vector2.ZERO
var dialogue_zone=""
func setup(s):state=weakref(s)
func memory(f):
 if not memories.has(f):memories[f]={"state":"Patrol","suspicion":0.0,"intrusions":0,"attacks":0,"warned_at":-100.0,"deadline":0.0,"hostile_until":0.0,"last_seen":Vector2.ZERO,"last_contact":-100.0,"reason":"","dialogue_at":-100.0,"guard":"","guard_contact":-100.0,"active":false,"search_until":0.0}
 return memories[f]
func record(zone):
 if not records.has(zone):records[zone]={"permit_until":0.0,"payments":0,"negotiations":0}
 var local=records[zone];var s=state.get_ref()
 if not s.territories.has(zone):return local
 var r=memory(s.territories[zone].owner)
 # Keep the public province API compatible with command panels and old saves.
 for key in r:local[key]=r[key]
 return local
func allowed(zone)->bool:
 var s=state.get_ref()
 if not s.territories.has(zone):return true
 var t=s.territories[zone]
 return t.owner in ["beaver","neutral"] or s.access("player",t.owner) or records.get(zone,{}).get("permit_until",0.0)>s.time
func advance(dt):
 var s=state.get_ref();var zone=s.key(Vector2i(player_position/800));var current=s.territories[zone].owner
 for f in memories:
  var r=memories[f]
  var violating=current==f and not allowed(zone)
  if r.active and not violating:
   r.active=false;r.guard="";r.deadline=0.0
   if r.hostile_until<=s.time:r.state="Suspicious"
  if s.time-r.last_contact>45:
   r.suspicion=maxf(0,r.suspicion-dt*.35)
  if r.hostile_until>s.time:r.state="Hostile"
  elif r.state=="Hostile":r.state="Suspicious";r.attacks=0
  if r.active and r.deadline>0 and s.time>=r.deadline and violating:
   r.state="Hostile";r.hostile_until=s.time+90;r.reason="Warning ignored";r.active=false;r.guard=""
  if not r.active and r.hostile_until<=s.time and r.suspicion<=0:r.state="Patrol"
  # An unloaded/dead guard relinquishes its lease; the original deadline survives.
  if r.guard!="" and s.time-r.guard_contact>3:r.guard=""
 for id in records:record(id)
func observe(f,id,pos):
 var s=state.get_ref();var zone=s.key(Vector2i(player_position/800))
 if s.territories[zone].owner!=f or allowed(zone):return false
 var r=memory(f)
 r.last_seen=player_position;r.last_contact=s.time
 if r.hostile_until>s.time:return false
 if r.guard!="" and r.guard!=id:return false
 r.guard=id;r.guard_contact=s.time
 if not r.active:
  r.active=true;r.state="Notice";r.intrusions+=1;r.suspicion=minf(100,r.suspicion+20);r.reason="Guard observed unauthorized entry"
 return true
func warned(f):
 var s=state.get_ref();var r=memory(f)
 if not r.active or r.deadline>0:return false
 r.state="EscortOut";r.warned_at=s.time;r.dialogue_at=s.time
 r.deadline=s.time+maxf(8,B.WARNING_TIME-r.suspicion*.12)
 return true
func hostile_player(zone)->bool:
 var s=state.get_ref()
 return zone!="frontier" and memory(s.territories[zone].owner).hostile_until>s.time
func hostile_faction(f)->bool:
 return memory(f).hostile_until>state.get_ref().time
func assault(zone,pos,attacked_faction=""):
 var s=state.get_ref()
 if zone=="frontier" and attacked_faction not in s.FACTIONS:return
 var f=attacked_faction if attacked_faction in s.FACTIONS else s.territories[zone].owner
 var r=memory(f)
 r.attacks+=1;r.state="Hostile";r.hostile_until=s.time+180;r.suspicion=100.0;r.last_seen=pos;r.last_contact=s.time;r.reason="Player attacked first";r.active=false;r.guard=""
 for id in records:
  if s.territories[id].owner==f:records[id].permit_until=0.0
func negotiate(zone)->bool:
 var s=state.get_ref();var r=memory(s.territories[zone].owner);var local=record(zone);var f=s.territories[zone].owner
 if r.attacks>0 and r.hostile_until>s.time:return false
 local.negotiations+=1
 if s.reputation[f]>=0:
  local.permit_until=s.time+60;r.suspicion=maxf(0,r.suspicion-10);r.active=false;r.guard="";r.deadline=0.0;r.state="Suspicious";return true
 return false
func pay(zone,money)->bool:
 var s=state.get_ref();var r=memory(s.territories[zone].owner);var local=record(zone)
 if money<B.PASS_FEE or (r.attacks>0 and r.hostile_until>s.time):return false
 local.payments+=1;local.permit_until=s.time+B.PASS_DURATION;r.active=false;r.guard="";r.deadline=0.0;r.state="Suspicious";s.factions[s.territories[zone].owner].cash+=B.PASS_FEE
 return true
func may_chase(f,position,operation="")->bool:
 var s=state.get_ref();var zone=s.key(Vector2i(position/800))
 if s.access(f,s.territories[zone].owner):return true
 var o=s.operations.get(operation,{})
 return o.get("status","") in ["Assaulting","Intercepting","Traveling"] and zone==o.target
func migrate():
 var s=state.get_ref()
 for zone in records:
  if not s.territories.has(zone):continue
  var old=records[zone];var r=memory(s.territories[zone].owner)
  r.suspicion=maxf(r.suspicion,old.get("suspicion",0));r.hostile_until=maxf(r.hostile_until,old.get("hostile_until",0));r.attacks=maxi(r.attacks,old.get("attacks",0))
