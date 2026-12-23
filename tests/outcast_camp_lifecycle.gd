extends SceneTree
const Loader=preload("res://scripts/world/experiment_loader.gd")
const State=preload("res://scripts/strategy/world_state.gd")
const O=preload("res://scripts/strategy/outcasts.gd")
var errors:=0
func check(ok:bool,label:String):
 print("CHECK ",ok," ",label)
 if not ok:errors+=1
func _initialize():run.call_deferred()
func run():
 var r=Loader.new().prepare_fixed(true)
 if not r.has("model"):printerr(r);quit(2);return
 var m=r.model;var s=State.new();s.setup(m)
 var border:Dictionary=s.territories.frontier
 var by:Dictionary={}
 for u in border.militia:
  if not by.has(u.camp):by[u.camp]=[]
  by[u.camp].append(u)
 print("NATURAL camps=",border.camps.size()," members=",border.militia.size()," ordinary=",border.militia.filter(func(u):return u.kind!="outcast_leader").size())
 check(not border.camps.is_empty(),"seed60 has camps")
 var cap:=true
 for id in by:
  if by[id].filter(func(u):return u.kind!="outcast_leader").size()>border.camps[id].capacity:cap=false
 check(cap,"seed cap")
 var camp:Dictionary=border.camps.values()[0]
 s.local_simulation_center=camp.position;s.local_simulation_zones={"frontier":true}
 var row:Dictionary=by[camp.id][0];var prev:Vector2=row.position
 for i in 30:
  s.time+=.1;O.advance_patrols(s,.1)
 check(row.position.distance_to(prev)>30,"local sentry physically displaced >30")
 check(O.camp_hostile(s,row,camp.position) and not O.camp_hostile(s,row,camp.position+Vector2(350,0)),"camp-only defense")
 var civilian:Dictionary=row.duplicate();civilian.erase("frontier_pack")
 check(not O.camp_hostile(s,civilian,camp.position),"ordinary civilian not hostile")
 s.local_simulation_center=Vector2.INF;s.local_simulation_zones={}
 var old:Dictionary={}
 for u in border.militia:old[u.id]=true
 s.time=border.next_raid
 O.advance_frontier(s)
 var op:Dictionary={}
 for o in s.operations.values():
  if o.get("camp_phase","")=="assemble":op=o;break
 check(not op.is_empty(),"natural raid created assembly")
 if op.is_empty():quit(1);return
 print("ASSEMBLY ",op.camp_origin," members=",op.soldiers.size()," route=",op.route.size())
 check(op.soldiers.all(func(u):return old.has(u.id) and not border.militia.has(u)),"existing roster moved not spawned")
 check(s.validate().is_empty(),"no duplicates / roster geography at assembly")
 for i in 100:
  s.time+=.1;O.advance_assembly(s,op,.1)
  if op.status=="Traveling":break
 check(op.status=="Traveling" and op.get("camp_phase","")!="assemble","departed after gathering")
 var before:Vector2=op.position
 s.local_simulation_center=Vector2(100000,100000)
 s.advance_army(op,1.0);s.time+=1.0;s.advance_army(op,1.0)
 check(s.operation_position(op).distance_to(before)>20,"actual route travel after assembly")
 # Replenishment cannot count a deployed force as missing.
 s.time=maxf(border.next_raid,border.camps[op.camp_origin].recruit_at+1)
 O.advance_frontier(s)
 var count:int=border.militia.filter(func(u):return u.get("camp","")==op.camp_origin and u.kind!="outcast_leader").size()+op.soldiers.filter(func(u):return u.kind!="outcast_leader").size()
 check(count<=border.camps[op.camp_origin].capacity,"recruit cap includes deployed operation")
 var ids:Array=op.soldiers.map(func(u):return u.id)
 var home:Vector2=border.camps[op.camp_origin].position
 # Controlled forced return to validate lifecycle without claiming natural victory.
 for u in op.soldiers:u.position=op.route[-1]
 O.start_return(s,op,"Defenders held")
 for i in 60000:
  O.advance_return(s,op,.5)
  if op.status!="Traveling":break
 check(op.status=="Failed" and op.soldiers.is_empty(),"return completed")
 check(ids.all(func(id):return border.militia.any(func(u):return u.id==id and u.position.distance_to(home)<101)),"same survivors at origin, no replacement")
 check(s.validate().is_empty(),"no duplicate ids on return")
 var snap:Dictionary=s.snapshot()
 var s2=State.new();s2.setup(m);s2.restore(snap,true)
 check(s2.validate().is_empty(),"snapshot round trip")
 # Controlled victory fixture from an actual second raid. No change to production data.
 s.time=s.territories.frontier.next_raid
 O.advance_frontier(s)
 var victory:Dictionary={}
 for candidate in s.operations.values():
  if candidate.get("camp_phase","")=="assemble":victory=candidate;break
 check(not victory.is_empty(),"second camp raid eligible")
 if not victory.is_empty():
  var t:Dictionary=s.territories[victory.target]
  var before_ids:Array=victory.soldiers.map(func(u):return u.id)
  for u in victory.soldiers:u.position=t.control
  t.militia.clear();t.garrison=0
  victory.status="Assaulting";victory.erase("camp_phase")
  for leader in s.leaders.defending(victory):leader.position+=Vector2(0,2000)
  s.finish(victory)
  check(t.owner=="outcast" and s.has_outcast_occupation(t.id) and s.territories.frontier.owner=="neutral","normal victory territory ownership retained")
  check((t.militia+victory.soldiers).map(func(u):return u.id)==before_ids and victory.get("camp_phase","")=="return","victory splits garrison and survivors without replacing IDs")
  check(s.validate().is_empty(),"victory and return have no duplicate identities")
 var u:Dictionary=s.territories.frontier.militia[0]
 var site:Vector2=s.territories.frontier.camps[u.camp].position
 O.mark_attack(s,u)
 check(O.camp_hostile(s,u,site+Vector2(420,0)) and not O.camp_hostile(s,u,site+Vector2(480,0)),"local 30-second retaliation only")
 s.time+=31
 check(not O.camp_hostile(s,u,site+Vector2(420,0)),"retaliation expires")
 print("RESULT errors=",errors)
 m.investigation.model=null
 quit(int(errors>0))
