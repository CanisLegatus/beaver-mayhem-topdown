extends "res://tests/jobs_testwalk.gd"
const Courier=preload("res://scripts/jobs/courier.gd")
const Guide=preload("res://scripts/jobs/courier_guidance.gd")
func words(node:Node)->Array[String]:
 var labels:Array[String]=[]
 if node is Label and node.is_visible_in_tree():labels.append(node.text)
 for child in node.get_children():labels.append_array(words(child))
 return labels
func _run():
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1200 if "wide" in OS.get_cmdline_user_args() else 960,540)
 g=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true;g.set_immortal(true);b=g.work_board
 stick=g.controls.left_origin
 await start("courier")
 if b.contract.is_empty():quit(1);return
 var cash:int=g.money
 for _i in 2:
  var order:Dictionary=b.contract.shift.orders[b.contract.shift.target]
  await press("Идти к получателю")
  if not await walk(b.resolve(order.site),true):quit(1);return
  await tap(b.badge.get_global_rect().get_center())
  await press("Передать")
 check(b.contract.is_empty() and g.money==cash+75 and b.completed.get("courier",0)==1,"full onboarding cycle unchanged")
 if not b.contract.is_empty():quit(1);return
 await press("На улицу")
 await start("courier")
 if b.contract.is_empty():quit(1);return
 var state:Dictionary=b.contract.shift
 var selected:Dictionary=state.orders[state.target]
 var goal:Dictionary=b.resolve(selected.site)
 var before:Dictionary=b.courier_route(goal)
 var rows:=words(b.screen.content)
 check(rows.any(func(line):return line.contains("СРОЧНО") and line.contains(C.NAMES[selected.person])),"real repeat shift shows distinct urgency")
 check(rows.any(func(line):return line.contains("путь") and line.contains("запас") and line.contains("+$10")),"urgent card shows ETA, slack and actual bonus")
 var before_length:=float(before.length)
 var l_shape:Dictionary={"path":PackedVector2Array([Vector2(90,0),Vector2(180,0),Vector2(180,90)])}
 var right:=Guide.next(Vector2.ZERO,l_shape)
 check(right.arrow=="→" and right.kind=="поворот направо" and right.metres==10,"nearest actual right turn measures path to corner, not 15 m to door")
 l_shape.path=PackedVector2Array([Vector2(90,0),Vector2(180,0),Vector2(180,-90)])
 var left:=Guide.next(Vector2.ZERO,l_shape)
 check(left.kind=="поворот налево" and left.metres==10,"signed turn direction respects the top-down street axes")
 var zigzag:Dictionary={"path":PackedVector2Array([Vector2(20,0),Vector2(40,20),Vector2(60,20),Vector2(80,40),Vector2(100,40),Vector2(120,60)]),"partial":true,"target":Vector2(280,120)}
 var waypoint:=Guide.next(Vector2.ZERO,zigzag)
 check(waypoint.kind=="ориентир" and Guide.distance_left(Vector2.ZERO,zigzag)>float(waypoint.metres)*18.,"planner staircase is not a real turn; partial endpoint isn't the door")
 await press("Идти к получателю")
 var from:Vector2=g.player.position
 thumb("down")
 for i in 75:
  var sub:Dictionary=b.courier_route(goal)
  if sub.is_empty() or b.at_site(goal):break
  var way:Vector2=Vector2(sub.path[0])-Vector2(g.player.position)
  thumb("move",way.normalized())
  await physics_frame
 thumb("up")
 for _i in 8:await physics_frame
 var after:Dictionary=b.courier_route(goal)
 if after.is_empty():check(false,"route after forward steps");quit(1);return
 var actual:=Courier.path_length(g.player.position,after.path)
 if after.get("partial",false):actual+=after.path[-1].distance_to(after.target)
 var hud:String=b.badge.text
 var step:=Guide.next(g.player.position,after)
 check(from.distance_to(g.player.position)>120.,"actual stick walking changed position by a meaningful amount")
 check(absf(float(after.length)-actual)<1.,"cached distance now equals remaining real polyline")
 check(before_length-float(after.length)>80.,"active estimate decreases with the walk")
 check(hud.contains(step.kind) and hud.contains("%d м"%step.metres),"HUD explicitly shows current maneuver type and distance, not just distant recipient")
 var font:Font=b.badge.get_theme_font("font")
 var font_size:int=b.badge.get_theme_font_size("font_size")
 var fits:=true
 for line:String in hud.split("\n"):
  fits=fits and font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x<b.badge.size.x-12.
 check(fits and b.badge.size.y>=49.,"both visible HUD lines fit the original 300 × 49 tap target")
 await tap(b.badge.get_global_rect().get_center())
 var result:=words(b.screen.content)
 var distance_text:="%d м"%ceili(actual/18.)
 var eta:=Guide.estimate(g.player.position,after,selected.deadline,g.elapsed)
 check(result.any(func(line):return line.contains(distance_text) and line.contains(str(goal.label))),"manifest mirrors remaining distance after opening during the walk")
 check(result.any(func(line):return line.begins_with(Guide.card_clock(eta)) and line.contains("+$10")),"manifest reflects shorter active ETA, deadline margin and existing premium")
 check(int(eta.eta)==ceili(actual/Courier.PACE),"ETA is based on remaining route, not on travelled distance")
 var blocked:Dictionary=g.building_portals.at(selected.site)
 var saved:bool=blocked.building.get("destroyed",false)
 blocked.building.destroyed=true
 await press("К смене")
 if find_button(g.view.panel,"Накладная")==null:check(false,"native overview exposes manifest");quit(1);return
 await press("Накладная")
 check(find_button(g.view.panel,"Запросить другой адрес")!=null,"existing safe alternative remains when an address is blocked")
 var previous:String=selected.site
 await press("Запросить другой адрес")
 blocked.building.destroyed=saved
 check(selected.site!=previous and selected.rerouted,"working dispatcher replacement, unchanged policy")
 print("Courier navigation: ",checks," checks, ",failures," failures. Active path ",roundi(before_length/18.)," → ",ceili(actual/18.)," m. HUD: ",hud.replace("\n"," / "))
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
