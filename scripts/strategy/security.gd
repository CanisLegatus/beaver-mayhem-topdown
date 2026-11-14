extends RefCounted
const B=preload("res://scripts/strategy/war_balance.gd")
var state
var records={}
var player_position=Vector2.ZERO
var dialogue_zone=""
func setup(s):state=weakref(s)
func record(zone):
 if not records.has(zone):records[zone]={"state":"Patrol","suspicion":0.0,"intrusions":0,"attacks":0,"payments":0,"negotiations":0,"permit_until":0.0,"warned_at":-100.0,"hostile_until":0.0,"last_seen":Vector2.ZERO,"last_contact":0.0,"reason":"","dialogue_at":-100.0}
 return records[zone]
func allowed(zone)->bool:
 var s=state.get_ref();var t=s.territories[zone]
 return t.owner in ["beaver","neutral"] or s.access("player",t.owner) or record(zone).permit_until>s.time
func advance(dt):
 var s=state.get_ref();var zone=s.key(Vector2i(player_position/800))
 for id in records:
  var r=records[id]
  if id!=zone:
   r.suspicion=maxf(0,r.suspicion-dt*2)
   if r.hostile_until<=s.time:r.state="ReturnToPost" if r.suspicion>0 else "Patrol"
 if zone=="frontier":return
 var r=record(zone)
 if allowed(zone) and r.hostile_until<=s.time:r.state="Patrol";return
 if r.hostile_until>s.time:r.state="Hostile";return
 if r.state in ["Patrol","ReturnToPost"]:
  r.state="Notice";r.intrusions+=1;r.warned_at=s.time;r.reason="Unauthorized entry"
 # A guard starts the warning timer only after actual local contact.
 if r.state in ["Warn","Negotiate","EscortOut","Suspicious"]:
  r.suspicion=minf(100,r.suspicion+dt*3)
  if s.time-r.warned_at>B.WARNING_TIME:r.state="Hostile";r.hostile_until=s.time+90;r.reason="Warning ignored"
func hostile_player(zone)->bool:
 return zone!="frontier" and record(zone).state=="Hostile"
func assault(zone,pos):
 if zone=="frontier":return
 var s=state.get_ref();var r=record(zone)
 r.attacks+=1;r.state="Hostile";r.hostile_until=s.time+180;r.permit_until=0.0;r.last_seen=pos;r.last_contact=s.time;r.reason="Player attacked first"
func negotiate(zone)->bool:
 var s=state.get_ref();var r=record(zone);var f=s.territories[zone].owner
 if r.attacks>0 and r.hostile_until>s.time:return false
 r.negotiations+=1;r.state="Negotiate";r.warned_at=s.time
 if s.reputation[f]>=0:r.permit_until=s.time+60;r.suspicion=maxf(0,r.suspicion-20);return true
 return false
func pay(zone,money)->bool:
 var s=state.get_ref();var r=record(zone)
 if money<B.PASS_FEE or (r.attacks>0 and r.hostile_until>s.time):return false
 r.payments+=1;r.permit_until=s.time+B.PASS_DURATION;r.suspicion=0;r.state="Patrol";s.factions[s.territories[zone].owner].cash+=B.PASS_FEE
 return true
func may_chase(f,position,operation="")->bool:
 var s=state.get_ref();var zone=s.key(Vector2i(position/800))
 if s.access(f,s.territories[zone].owner):return true
 var o=s.operations.get(operation,{})
 return o.get("status","") in ["Assaulting","Intercepting","Traveling"] and zone==o.target
