extends "res://tests/jobs_test.gd"
# Run with: --headless --fixed-fps 60 --script tests/jobs_testwalk.gd -- --district-world --seed=42
var steps=0
var stick=Vector2(128,396)

func thumb(kind:String,v=Vector2.ZERO):
 var e
 if kind=="move":
  e=InputEventScreenDrag.new()
  e.position=stick+v*54
 else:
  e=InputEventScreenTouch.new()
  e.position=stick;e.pressed=kind=="down"
 e.index=0
 Input.parse_input_event(e);Input.flush_buffered_events()

func walk(goal,guided:=false):
 var start_at=g.player.position
 var target=goal.approach
 var path=PackedVector2Array()
 var last=start_at
 var length=0.0
 var max_step=0.0
 thumb("down")
 for frame in 1900:
  if g.mode!="playing":break
  var pos=g.player.position
  length+=pos.distance_to(last)
  max_step=maxf(max_step,pos.distance_to(last));last=pos
  if b.at_site(goal) and pos.distance_to(target)<22:break
  if frame%32==0 or path.is_empty():
   if guided:
    var leg:Dictionary=b.courier_route(goal)
    path=leg.get("path",PackedVector2Array())
    if frame%192==0:print("GUIDE ",frame," at ",pos," next ",path[0] if not path.is_empty() else Vector2.INF," size ",path.size())
   else:
    path=g.level.planner.path(g.level,pos,target,true)
  while path.size()>0 and path[0].distance_to(pos)<12:path.remove_at(0)
  var aim=target if path.is_empty() else path[0]
  if g.level.planner.clear_body(g.level,pos,target):aim=target
  thumb("move",(aim-pos).normalized())
  await physics_frame
  steps+=1
 thumb("up")
 for frame in 12:await physics_frame
 var ok=b.at_site(goal)
 print("WALK ",goal.id," start ",start_at," goal ",target," reached ",g.player.position," length ",length," largest_step ",max_step," ok ",ok," mode ",g.mode)
 check(ok and max_step<13.0 and length>45,"walking, no teleport")
 return ok

func _run():
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 g.resume();g.sound.muted=true;g.set_immortal(true)
 b=g.work_board
 await tap(g.view.hud.pause_button.get_global_rect().get_center())
 await press("РАБОТА")
 if find_button(g.view.panel,"Все вакансии"):await press("Все вакансии")
 await press("Курьер")
 await press("Показать")
 var site=b.resolve(b.destination())
 if not await walk(site):quit(1);return
 await tap(b.badge.get_global_rect().get_center())
 await press("Забрать")
 var cash=g.money
 for i in 2:
  var order=b.contract.shift.orders[i]
  await press("Идти к получателю")
  if not await walk(b.resolve(order.site)):quit(1);return
  await tap(b.badge.get_global_rect().get_center())
  await press("Передать: "+C.CARGO[order.cargo])
 check(b.contract.is_empty() and g.money==cash+75,"on time")
 await press("На улицу")
 await tap(g.view.hud.pause_button.get_global_rect().get_center())
 await press("РАБОТА")
 if find_button(g.view.panel,"Все вакансии"):await press("Все вакансии")
 await press("Курьер")
 if find_button(g.view.panel,"Показать"):
  await press("Показать")
  if not await walk(b.resolve(b.destination())):quit(1);return
  await tap(b.badge.get_global_rect().get_center())
 await press("Забрать")
 var shift:Dictionary=b.contract.shift
 check(shift.orders.size()==3 and not shift.intro,"repeat shifts unlock three deliveries")
 var i:int=shift.target
 var order:Dictionary=shift.orders[i]
 var due:float=order.deadline
 var good:Dictionary=shift.duplicate(true);var late:Dictionary=shift.duplicate(true)
 var fee:Dictionary=b.Courier.receive(late,i,due+.25)
 var timely:Dictionary=b.Courier.receive(good,i,due-.25)
 check(not timely.late and fee.late and fee.debit>0 and good.bonus>late.bonus,"urgency changes fee and bonus, not just label")
 var blocked:Dictionary=g.building_portals.at(order.site)
 var region:Dictionary=g.strategy.state.territories[blocked.province]
 var status:String=region.status
 region.status="Contested"
 check(b.courier_address_problem(order.site)=="Бой у адреса","actual contested territory blocks handover")
 region.status=status
 blocked.building.destroyed=true
 b.screen.manifest()
 check(find_button(g.view.panel,"Запросить другой адрес")!=null,"obstruction exposes dispatch alternative")
 var original:String=order.site
 await press("Запросить другой адрес")
 blocked.building.erase("destroyed")
 check(order.site!=original and order.rerouted and order.deadline>=due,"reroute replaces actual recipient with protective time")
 var pay_start:int=g.money
 for delivery in range(3):
  var row:Dictionary=shift.orders[shift.target]
  var point:Dictionary=b.resolve(row.site)
  var leg:Dictionary=b.courier_route(point,true)
  check(not leg.is_empty() and not leg.path.is_empty() and leg.length>=g.player.position.distance_to(point.approach)-5.0,"route follows real geometry, length never below straight line")
  await press("Идти к получателю")
  if not await walk(point,true):quit(1);return
  await tap(b.badge.get_global_rect().get_center())
  await press("Передать: "+C.CARGO[row.cargo])
 check(b.contract.is_empty() and b.completed.get("courier",0)==2 and g.money>pay_start,"advanced three-stop round ends in one settlement")
 print("Courier walk ",checks," checks, ",failures," failures. ",steps," physics frames")
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
