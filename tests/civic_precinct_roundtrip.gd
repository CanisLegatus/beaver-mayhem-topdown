extends SceneTree
const Game=preload("res://scripts/game.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String):
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",what)
func _initialize():run.call_deferred()
func run():
 root.size=Vector2i(960,540)
 var g=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true
 var rt=g.strategy
 var s=rt.state
 var car:Dictionary
 var target:Dictionary
 for v in s.fleet.vehicles.values():
  if not v.has("station"):continue
  var list=s.fleet.available(v.home,"supply")
  if list.is_empty():continue
  var distance=v.position.distance_to(list[0].position)
  if distance>430 and distance<850 and s.territories[v.home].militia.size()>=4:
   car=v;target=list[0];break
 check(not car.is_empty(),"station has a staged fleet vehicle")
 if car.is_empty():quit(1);return
 var t=s.territories[car.home]
 var site=s.civic_sites[car.home].police
 var origin:Vector2=car.position
 check(origin.is_equal_approx(site.vehicle_access[0]),"starts at station bay")
 g.player.position=target.position+Vector2(0,122)
 g.level.stream_at(g.player.position,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 rt.update_transport()
 await physics_frame;await physics_frame
 check(rt.vehicle_nodes.has(target.id) and rt.vehicle_nodes.has(car.id),"both real vehicle bodies loaded")
 var roster=t.militia.map(func(r):return r.id)
 var p:Vector2=g.player.position
 var shot=g.launch(p+Vector2.UP*29,Vector2.UP,"log",true,"player",g.player)
 if shot:shot.damage_override=1000
 for i in 30:
  await physics_frame
  if target.status=="Destroyed":break
 print("target ",target.status," at ",target.position," player ",p," car ",origin," ",car.home)
 check(target.status=="Destroyed","player projectile destroys parked fleet vehicle")
 check(s.civic_law.level(t.owner)==1 and s.reputation[t.owner]==-10,"exactly one warrant and one reputation debit")
 if target.status!="Destroyed":quit(1);return
 for i in 90:
  await physics_frame
  if car.has("officers"):break
 var ids:Array=car.passengers.duplicate()
 print("car ",car.status," ",car.route," crew ",ids)
 check(ids.size()==3 and ids.all(func(id):return id in roster),"three real original officers")
 check(t.militia.size()==roster.size()-3,"three debited from reserve")
 if ids.size()!=3:quit(1);return
 var travelled:=0.0
 var before:Vector2=car.position
 var max_step:=0.0
 var seen:=false
 for i in 1600:
  await physics_frame
  var d:float=before.distance_to(car.position)
  max_step=maxf(max_step,d);travelled+=d;before=car.position
  if car.status=="Traveling" and car.physical and d>.1:seen=true
  if not car.has("officers") and ids.all(func(id):return is_instance_valid(rt.soldiers.get(id))):break
 print("distance ",travelled," max step ",max_step," to player ",car.position.distance_to(p)," ",car.status)
 check(seen and travelled>180.0 and max_step<15.0,"continuous physical trip")
 check(ids.all(func(id):return is_instance_valid(rt.soldiers.get(id)) and rt.soldiers[id].get_meta("policing",false)),"same crew physically disembarks")
 check(car.passengers.is_empty() and car.position.distance_to(p)<380,"arrived in player vicinity")
 check(ids.all(func(id):return t.militia.filter(func(r):return r.id==id).size()==1),"no copies after disembark")
 s.clear_player_warrants()
 check(s.civic_law.level(t.owner)==0 and s.reputation[t.owner]==-10,"warrant clear preserves standing")
 var returned:=0.
 var back:Vector2=car.position
 for i in 1800:
  await physics_frame
  returned+=back.distance_to(car.position);back=car.position
  if car.status=="Parked":break
 for frame in 3:await physics_frame
 var street_car:Node2D=rt.vehicle_nodes.get(car.id)
 print("Return route ",returned," final ",car.status," ",car.position," bay ",site.vehicle_access[0])
 check(car.status=="Parked" and car.position.distance_to(site.vehicle_access[0])<.2,"actual vehicle completes return to its original bay")
 check(absf(absf(Vector2.from_angle(car.heading).dot(Vector2(site.normal).orthogonal()))-1.)<.012,"re-parked parallel to original station")
 print("Parked live body: ",street_car.position if is_instance_valid(street_car) else Vector2.INF)
 check(is_instance_valid(street_car) and street_car.position.distance_to(car.position)<.2,"vehicle record and actual parked body agree")
 print("Dispatch roundtrip: ",checks," checks, ",failures," failures")
 g.queue_free();await process_frame;await process_frame
 quit(1 if failures>0 else 0)
