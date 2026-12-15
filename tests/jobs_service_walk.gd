extends "res://tests/jobs_testall.gd"
# Run with: --headless --fixed-fps 60 --script tests/jobs_service_walk.gd -- --district-world --seed=42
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

func walk(goal):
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
 b.hiring=C.LIST.keys() # Internal catalogue fixture, not a launch menu.
 for id in ["farmer","plumber","radio","electrician"]:
  touch=true
  await tap(g.view.hud.pause_button.get_global_rect().get_center())
  await press("РАБОТА")
  if find_button(g.view.panel,"Все вакансии"):await press("Все вакансии")
  await press(C.title(id))
  if find_button(g.view.panel,"Показать"):
   await press("Показать")
   var site=b.resolve(b.destination())
   if not await walk(site):quit(1);return
   await tap(b.badge.get_global_rect().get_center())
  await press("Начать смену")
  check(b.contract.get("id","")==id,"started "+id)
  var cash=g.money
  await solve(id,b.contract.shift)
  check(b.screen.page=="receipt" and b.contract.is_empty(),"finished "+id)
  check(g.money>cash and g.money<=cash+C.wage(id),"pay "+id)
  print("REAL SHIFT ",id," earnings ",g.money-cash)
  await press("На улицу")
  for i in 12:await physics_frame
 print("Service walk ",checks," checks, ",failures," failures. ",steps," physics frames. ",presses," shift touches.")
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
