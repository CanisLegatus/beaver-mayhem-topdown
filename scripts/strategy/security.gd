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
 if s.civic_enabled:return s.civic_law.may_enter(str(t.owner))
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
   r.state="Hostile";r.hostile_until=s.time+90;r.reason="Warning ignored";r.guard=""
   if s.civic_enabled:r.deadline=0.0 # one complaint per observed visit
   else:r.active=false
  if not r.active and r.hostile_until<=s.time and r.suspicion<=0:r.state="Patrol"
  # An unloaded/dead guard relinquishes its lease; the original deadline survives.
  if r.guard!="" and s.time-r.guard_contact>3:r.guard=""
 for id in records:record(id)
func observe(f,id,pos):
 var s=state.get_ref();var zone=s.key(Vector2i(player_position/800))
 if s.territories[zone].owner!=f or allowed(zone):return false
 var r=memory(f)
 r.last_seen=player_position;r.last_contact=s.time
 if s.civic_enabled and not r.active:
  s.record_player_crime(zone,"trespass",true,false,str(f))
  r.active=true;r.state="Notice";r.intrusions+=1
  r.suspicion=minf(100,r.suspicion+20);r.reason="Guard observed unauthorized entry"
 # Dedicated officers will approach on their own; do not also assign a
 # strategic soldier or open the legacy temporary-pass dialogue.
 if s.civic_enabled and s.civic_dispatch_ready:return false
 if r.hostile_until>s.time:return false
 if r.guard!="" and r.guard!=id:return false
 r.guard=id;r.guard_contact=s.time
 if not r.active:
  r.active=true;r.state="Notice";r.intrusions+=1;r.suspicion=minf(100,r.suspicion+20);r.reason="Guard observed unauthorized entry"
 return true
func warned(f):
 var s=state.get_ref();var r=memory(f)
 if s.civic_enabled and s.civic_dispatch_ready:return false
 if not r.active or r.deadline>0:return false
 r.state="EscortOut";r.warned_at=s.time;r.dialogue_at=s.time
 r.deadline=s.time+maxf(8,B.WARNING_TIME-r.suspicion*.12)
 return true
func hostile_player(zone)->bool:
 var s=state.get_ref()
 return zone!="frontier" and s.territories.has(zone) and hostile_faction(s.territories[zone].owner)
func hostile_faction(f)->bool:
 var s=state.get_ref()
 if s.civic_enabled and s.civic_dispatch_ready:return false
 return memory(f).hostile_until>s.time
func assault(zone,pos,attacked_faction=""):
 var s=state.get_ref()
 if zone=="frontier" and attacked_faction not in s.FACTIONS:return
 var f=attacked_faction if attacked_faction in s.FACTIONS else s.territories[zone].owner
 if s.civic_enabled and s.civic_dispatch_ready:return
 legacy_attack_lease(f,pos)

func legacy_attack_lease(f,pos):
 var s=state.get_ref()
 var r=memory(f)
 r.attacks+=1;r.state="Hostile";r.hostile_until=s.time+180;r.suspicion=100.0;r.last_seen=pos;r.last_contact=s.time;r.reason="Player attacked first";r.active=false;r.guard=""
 for id in records:
  if s.territories.get(id,{}).get("owner","")==f:records[id].permit_until=0.0

func clear_enforcement()->void:
 for f in memories:
  var r=memories[f]
  r.active=false;r.attacks=0;r.guard="";r.hostile_until=0.0;r.deadline=0.0;r.search_until=0.0
  r.state="Suspicious" if r.suspicion>0 else "Patrol"
 for zone in records:record(zone)

func negotiate(zone)->bool:
 var s=state.get_ref();var r=memory(s.territories[zone].owner);var local=record(zone);var f=s.territories[zone].owner
 if s.civic_enabled:return false # a paid fine is not a border pass
 if r.attacks>0 and r.hostile_until>s.time:return false
 local.negotiations+=1
 if s.reputation[f]>=0:
  local.permit_until=s.time+60;r.suspicion=maxf(0,r.suspicion-10);r.active=false;r.guard="";r.deadline=0.0;r.state="Suspicious";return true
 return false
func pay(zone,money)->bool:
 var s=state.get_ref();var r=memory(s.territories[zone].owner);var local=record(zone)
 if s.civic_enabled:return false
 if money<B.PASS_FEE or (r.attacks>0 and r.hostile_until>s.time):return false
 local.payments+=1;local.permit_until=s.time+B.PASS_DURATION;r.active=false;r.guard="";r.deadline=0.0;r.state="Suspicious";s.factions[s.territories[zone].owner].cash+=B.PASS_FEE
 return true
func may_chase(f,position,operation="")->bool:
 var s=state.get_ref();var zone=s.key(Vector2i(position/800))
 if s.access(f,s.territories[zone].owner):return true
 if operation.begins_with("retreat:") and zone==operation.trim_prefix("retreat:"):return true
 var o=s.operations.get(operation.trim_prefix("march:"),{})
 return o.get("status","") in ["Assaulting","Intercepting","Traveling"] and zone==o.target
func zone_at(pos:Vector2)->String:
 return state.get_ref().key(Vector2i(pos/800))

func border_contact(player_pos:Vector2,guard_pos:Vector2,home="")->bool:
 var s=state.get_ref()
 if player_pos.distance_to(guard_pos)>B.BORDER_RESPONSE_RANGE:return false
 var zone=home if home!="" else zone_at(guard_pos)
 if zone=="frontier":return false
 var bounds=s.territories[zone].bounds
 var nearest=player_pos.clamp(bounds.position,bounds.end)
 return player_pos.distance_to(nearest)<=B.BORDER_RESPONSE_DEPTH

func operation_contact(id,zone_a,zone_b,f,opponent)->bool:
 var s=state.get_ref();var op=s.operations.get(id,{})
 if op.get("status","") not in ["Assaulting","Intercepting"]:return false
 if op.status=="Intercepting":return f==op.faction or opponent==op.faction
 if op.target not in [zone_a,zone_b]:return false
 var defender=s.territories[op.target].owner
 return (f==op.faction and s.allied(opponent,defender)) or (opponent==op.faction and s.allied(f,defender))

func permits_combat(f,origin:Vector2,operation,opponent,target:Vector2,target_operation="",guard_home="")->bool:
 if f=="bandits" or opponent=="bandits":return "player" in [f,opponent]
 var from=zone_at(origin);var to=zone_at(target)
 if f==opponent:return from==to
 if f=="player" or opponent=="player":
  var player_zone=from if f=="player" else to
  if from==to and (guard_home=="" or guard_home==player_zone):return true
  return border_contact(origin,target,guard_home) if f=="player" else border_contact(target,origin,guard_home)
 if from==to:return true
 return operation_contact(operation,from,to,f,opponent) or operation_contact(target_operation,from,to,f,opponent)

func target_faction(target)->String:
 var s=state.get_ref()
 var faction=target.get("faction")
 if faction!=null:return faction
 var fort=target.get("fort")
 if is_instance_valid(fort):target=fort
 var zone=target.get("territory_id")
 if zone!=null:return s.territories[zone].owner
 var owner=target.get("owner_actor")
 return owner.faction if is_instance_valid(owner) else ""

func permits_hit(f,origin:Vector2,operation,target,source_home="")->bool:
 var opponent=target_faction(target)
 if opponent=="":return true
 var target_op=str(target.get("operation_id")) if target.get("operation_id")!=null else ""
 var home=source_home
 if f=="player" and target_op.begins_with("patrol:"):home=target_op.trim_prefix("patrol:")
 return permits_combat(f,origin,operation,opponent,target.position,target_op,home)

func may_move_actor(a,next:Vector2)->bool:
 if may_chase(a.faction,next,a.operation_id):return true
 if not a.operation_id.begins_with("patrol:"):return false
 var s=state.get_ref();var zone=a.operation_id.trim_prefix("patrol:")
 var bounds=s.territories[zone].bounds
 var depth=next.distance_to(next.clamp(bounds.position,bounds.end))
 var previous=a.position.distance_to(a.position.clamp(bounds.position,bounds.end))
 if depth<previous:return true
 return depth<=B.BORDER_RESPONSE_DEPTH and hostile_faction(a.faction) and border_contact(player_position,a.position,zone)

func migrate():
 var s=state.get_ref()
 for zone in records:
  if not s.territories.has(zone):continue
  var old=records[zone];var r=memory(s.territories[zone].owner)
  r.suspicion=maxf(r.suspicion,old.get("suspicion",0));r.hostile_until=maxf(r.hostile_until,old.get("hostile_until",0));r.attacks=maxi(r.attacks,old.get("attacks",0))
