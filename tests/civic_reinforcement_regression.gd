extends SceneTree

const Game=preload("res://scripts/game.gd")
var checks:=0
var failures:=0
var g

func _initialize()->void:
 run.call_deferred()

func check(ok:bool,label:String)->void:
 checks+=1
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1

func finish()->void:
 print("CIVIC REINFORCEMENTS ",checks-failures,"/",checks)
 if is_instance_valid(g):g.queue_free()
 await process_frame
 quit(failures)

func run()->void:
 root.size=Vector2i(640,360)
 g=Game.new();root.add_child(g);await process_frame
 var deadline:=Time.get_ticks_msec()+90000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if g.level==null or g.mode=="loading":
  check(false,"campaign boots");await finish();return
 g.resume();g.sound.muted=true;g.set_immortal(true)
 g.strategy.set_process(false);g.player.set_physics_process(false)
 var rt=g.strategy;var s=rt.state
 check(s.civic_enabled and s.civic_dispatch_ready,"live city has actual civic dispatch")
 print("LAYOUT ",g.level.model.world_pack.layout_id)
 var target:Dictionary={}
 var donor:Dictionary={}
 for t:Dictionary in s.territories.values():
  if t.owner!="spacex" or t.militia.size()!=9:continue
  for neighbor:String in s.neighbors(t.id):
   var n:Dictionary=s.territories[neighbor]
   if n.owner!=t.owner or s.donor_limits(n,t,t.owner,"")==Vector2i.ZERO:continue
   if s.reserve_route(n,t,t.owner,"").size()<2:continue
   target=t;donor=n;break
  if not target.is_empty():break
 if target.is_empty():
  check(false,"SpaceX neighbor with actual viable route");await finish();return
 check(true,"adjacent donor fixture: %s to %s"%[donor.id,target.id])
 var center:Vector2=target.control
 g.player.position=center;g.level.stream_at(center,true)
 s.security.player_position=center
 var originals:Dictionary={}
 for t in s.territories.values():
  for row in t.militia:originals[row.id]=t.id
 var selected:Array=target.militia.slice(0,3)
 for i in selected.size():
  var r:Dictionary=selected[i]
  var a=rt._restore_soldier(r,center+Vector2(45.,i*28.))
  rt.soldier_records[r.id]=r
  a.operation_id="patrol:"+target.id;a.faction="spacex";a.set_meta("policing",true)
  a.set_physics_process(false)
  a.record_attacker("player")
  if i==0:check(not target.get("reserve_alert",false),"an attack without a death doesn't dispatch reserves")
  a.damage(a.hp)
  check(a.dead and not target.militia.has(r) and target.garrison==8-i,"confirmed actor casualty updates exact roster and count")
  check(target.get("defense_losses",0)==i+1 and target.get("reserve_alert",false)==(i==2),"quarter threshold after %d/9 confirmed deaths"%(i+1))
 check(not s.hostile("player","spacex") and s.civic_law.encounter("spacex").kind=="combat","response uses the civic case; global hostility stays disabled")
 if not target.get("reserve_alert",false):
  await finish();return
 s.time=float(target.reserve_retry_at)+.1
 s.advance_defense(.5,true)
 deadline=Time.get_ticks_msec()+18000
 while not s.pending_reserves.is_empty() and Time.get_ticks_msec()<deadline:
  s.pump_reserve_routes(Time.get_ticks_usec()+12000)
  await process_frame
 var convoy:Dictionary={}
 for item in s.operations.values():
  if item.target==target.id and item.get("purpose","")=="reinforce":convoy=item;break
 check(not convoy.is_empty(),"worker search dispatched an actual allied road convoy")
 if convoy.is_empty():await finish();return
 var source:Dictionary=s.territories[convoy.source]
 var ids:Array=convoy.soldiers.map(func(r):return r.id)
 var unit_count:=ids.size()
 print("CONVOY %s -> %s count=%d route_points=%d cars=%d"%[source.id,target.id,unit_count,convoy.route.size(),convoy.vehicle_ids.size()])
 check(unit_count>=4 and convoy.faction==target.owner and not convoy.vehicle_ids.is_empty(),"reinforcement is a finite squad in existing fleet seats")
 check(ids.all(func(id):return originals.get(id,"")==source.id and not source.militia.any(func(r):return r.id==id)),"original stable IDs leave the donor roster exactly once")
 check(source.garrison>=s.reserve_floor(source),"existing donor defense floor stays intact")
 var persisted=s.snapshot(true)
 var persisted_alert:Dictionary=persisted.territories[target.id]
 check(persisted.operations.has(convoy.id) and persisted_alert.get("defense_losses",0)==3 and persisted_alert.get("reserve_alert",false),"fixed-world snapshot persists convoy, confirmed losses and alert")
 for i in range(1600):
  s.time+=.5
  s.fleet.advance(.5)
  if convoy.status=="Completed":break
 var landed:Array=target.militia.filter(func(r):return r.id in ids)
 check(convoy.status=="Completed" and landed.size()==unit_count and convoy.soldiers.is_empty(),"fleet travelled and delivered every original ID once")
 check(landed.size()==unit_count and landed.all(func(r):return r.get("policing",false)),"same-faction arrivals join existing warrant response")
 check(s.validate().is_empty(),"final fleet, rosters and battle-ticket invariants")
 s.time=maxf(s.time,target.attack_last+91.)
 s.advance_defense(.5,true)
 check(not target.has("attack_started") and not target.has("defense_losses"),"quiet district clears the first defense episode after convoy arrival")
 var remembered:=int(target.garrison)
 var next:Dictionary=target.militia.front()
 var next_actor=rt._restore_soldier(next,center)
 rt.soldier_records[next.id]=next
 next_actor.operation_id="patrol:"+target.id;next_actor.faction="spacex"
 next_actor.set_physics_process(false)
 next_actor.record_attacker("player");next_actor.damage(next_actor.hp)
 check(target.get("defense_strength",0)==remembered and target.get("defense_losses",0)==1 and not target.get("reserve_alert",false),"second episode starts from the new strength without reusing old casualties")
 var precinct:Dictionary=s.civic_sites[target.id].police
 var doorway:Vector2=precinct.approach
 g.player.position=doorway;g.level.stream_at(doorway,true)
 var portal:Dictionary=g.building_portals.resolve(g.level,str(precinct.id))
 if not g._enter_resolved_building(portal,true):
  check(false,"real precinct interior mounts");await finish();return
 check(g.mode=="building" and g.uses_indoor_hud(),"real precinct interior mounts")
 doorway=g.indoor_entrance.approach
 s.response_door=doorway
 var limit:=ceili(remembered*.25)
 for i in range(1,limit):
  var shadow:Dictionary=target.militia.front()
  var a=rt._restore_soldier(shadow,Vector2(12.,17.))
  shadow["physical"]=true;shadow["policing"]=true
  rt.soldier_records[shadow.id]=shadow
  a.operation_id="patrol:"+target.id;a.faction="spacex";a.set_meta("policing",true)
  a.set_physics_process(false)
  a.record_attacker("player");a.damage(a.hp)
  print("INDOOR casualty ",i," dead=",a.dead," losses=",target.get("defense_losses",-1)," strength=",target.get("defense_strength",-1)," pending=",s.pending_reserves.size())
 check(target.get("reserve_alert",false) and Vector2(target.attack_position).is_equal_approx(doorway),"room-proxy casualty counts at the actual precinct doorway")
 s.time=float(target.reserve_retry_at)+.1
 g.separated_clock=.5
 g._process(.01)
 check(not s.pending_reserves.is_empty(),"actual indoor update schedules a genuine reserve search")
 deadline=Time.get_ticks_msec()+18000
 while not s.pending_reserves.is_empty() and Time.get_ticks_msec()<deadline:
  g.separated_clock=.5
  await process_frame
 check(s.pending_reserves.is_empty(),"indoor frames harvest the async request without returning to the street")
 var second:Array=s.operations.values().filter(func(o):return o.id!=convoy.id and o.target==target.id and o.get("purpose","")=="reinforce")
 check(not second.is_empty() and second[0].soldiers.all(func(r):return r.id not in ids),"later raid draws a fresh finite reinforcement from an allied roster")
 g._close_separate()
 await finish()
