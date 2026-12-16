extends "res://tests/jobs_test.gd"
## --headless --fixed-fps 60 --script tests/jobs_city_boundary.gd -- --legacy-world
## Also run with "wide" (1200x540). Movement comes from viewport events;
## a seeded fixture only places the player near the sites on the large map.
var h
var largest:=0.
var dimensions:={}
var hold:=Vector2.ZERO

func frames(n:=4)->void:
 for i in n:await physics_frame

func pointer(at:Vector2,down:bool,index:=7)->void:
 var t:=InputEventScreenTouch.new()
 t.position=at;t.pressed=down;t.index=index
 root.push_input(t,true)

func key(code:Key)->void:
 for down in [true,false]:
  var t:=InputEventKey.new()
  t.keycode=code;t.physical_keycode=code;t.pressed=down
  root.push_input(t,true)

func touch_control(x:Button,label:String)->void:
 if not is_instance_valid(x):
  check(false,"missing "+label);return
 var r:=x.get_global_rect()
 check(x.is_visible_in_tree() and not x.disabled and root.get_visible_rect().grow(.02).encloses(r),"reachable "+label)
 dimensions[label]=r.size
 var p:=r.get_center()
 if g.mode=="jobs" or g.mode=="paused":
  await tap(p)
 else:
  pointer(p,true);await process_frame
  pointer(p,false);await process_frame
 await frames()

func label(name:String)->void:
 await touch_control(find_button(g.view.panel,name),name)

func move_stick(dir:Vector2)->void:
 var event:=InputEventScreenDrag.new()
 event.index=3;event.position=hold+dir*54.
 root.push_input(event,true)

func walk_outside(point:Vector2,threshold:=15.)->void:
 hold=h.get_global_transform()*(h.stick_home(false))
 var start:Vector2=g.player.position
 var prior:=start
 var length:=0.
 var path:=PackedVector2Array()
 largest=0.
 pointer(hold,true,3)
 for i in 1450:
  var now:Vector2=g.player.position
  largest=maxf(largest,prior.distance_to(now));length+=prior.distance_to(now);prior=now
  if now.distance_to(point)<threshold or g.mode!="playing":break
  if i%48==0 or path.is_empty():path=g.level.planner.path(g.level,now,point,true)
  while path.size()>0 and path[0].distance_to(now)<12:path.remove_at(0)
  var aim:=point if path.is_empty() or g.level.planner.clear_body(g.level,now,point) else path[0]
  move_stick(now.direction_to(aim))
  await frames(1)
 pointer(hold,false,3)
 await frames(10)
 print("Walk ",start," → ",g.player.position,", len ",length,", max step ",largest)
 check(g.player.position.distance_to(point)<threshold+7. and largest<12. and length>33.,"physical approach outside")

func nearby_clear(p:Dictionary)->Vector2:
 for offset in [p.normal,p.normal.orthogonal(),-p.normal.orthogonal()]:
  for d in [155.,121.,88.,68.]:
   var start:Vector2=p.approach+offset*d
   if g.level.blocked(start,21.) or not g.level.planner.clear_body(g.level,start,p.approach):continue
   return start
 return Vector2.INF

func locate(at:Vector2)->void:
 g.player.position=at
 g.level.stream_at(at,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.external_action_age=0.
 await frames(10)

func walk_room(room,goal:Vector2)->bool:
 hold=h.get_global_transform()*h.stick_home(false)
 var path:PackedVector2Array=room._route(room._cell(room.avatar),room._cell(goal))
 path.append(goal)
 pointer(hold,true,3)
 for wp in path:
  for i in 168:
   var delta:Vector2=wp-room.avatar
   if delta.length()<6.7:break
   move_stick(delta.normalized())
   if i in [35,85]:key(KEY_E)
   await frames(1)
   if g.mode!="building":
    pointer(hold,false,3)
    return false
 pointer(hold,false,3)
 await frames()
 return room.avatar.distance_to(goal)<11.2

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1200 if "wide" in OS.get_cmdline_user_args() else 960,540)
 g=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true;g.set_immortal(true)
 b=g.work_board;h=g.view.hud
 var city=g.strategy.state
 var courier:Dictionary=b.nearest("courier",g.player.position)
 check(not courier.is_empty(),"seed has a courier employer")
 if courier.is_empty():quit(1);return
 var spawn:=nearby_clear(courier)
 if not spawn.is_finite():printerr("blocked fixture ",courier);quit(1);return
 await locate(spawn)
 await touch_control(h.pause_button,"pause")
 await label("РАБОТА")
 check(g.mode=="jobs" and b.screen.page=="list","open real job board")
 if find_button(g.view.panel,"Все вакансии"):await label("Все вакансии")
 await label(C.title("courier"))
 await label("Показать")
 check(g.mode=="playing" and b.route==courier.id and b.contract.is_empty(),"first shift routed, not remotely active")
 await walk_outside(courier.approach)
 await frames(15)
 var hud_rect=b.badge.get_global_rect()
 check(b.badge.visible and hud_rect.size.x>=290 and hud_rect.size.y>=48.,"street prompt touch target")
 for sibling:Control in h.buttons:
  if sibling==b.badge or not sibling.is_visible_in_tree():continue
  check(not hud_rect.intersects(sibling.get_global_rect()),"work doesn't overlap "+str(sibling.text))
 await touch_control(b.badge,"street Work")
 await label("Забрать")
 check(b.contract.get("id","")=="courier" and b.screen.page=="manifest","first shift launched by native touch")
 if b.contract.is_empty():quit(1);return
 var state:Dictionary=b.contract.shift
 var deadline:float=state.orders[state.target].deadline
 var jobs_time:float=g.elapsed
 await frames(45)
 check(absf(g.elapsed-jobs_time)<.001 and state.orders[state.target].deadline==deadline,"modal menu freezes clock, preserving absolute deadline")
 await label("К смене")
 await label("На улицу")
 check(g.mode=="playing" and b.contract.shift==state,"leaving menu retains same shift")
 city.time=419.
 var site:Dictionary={}
 for candidate in g.building_portals.by_id.values():
  if candidate.kind!="house" or candidate.building.get("destroyed",false):continue
  var x:Dictionary=g.building_portals.resolve(g.level,candidate.id)
  if x.is_empty():continue
  var pos:Vector2=x.approach
  var area=city.territories[city.key(Vector2i(pos/800))]
  if city.fleet.available(city.key(Vector2i(pos/800)),"infantry").filter(func(v):return v.has("station") and v.position.distance_to(pos)>310 and v.position.distance_to(pos)<780).is_empty():continue
  if area.militia.size()<4:continue
  if not nearby_clear(x).is_finite():continue
  site=x;break
 check(not site.is_empty(),"evening house close to its actual station")
 if site.is_empty():quit(1);return
 await locate(nearby_clear(site))
 await walk_outside(site.approach)
 print("Door ",site.id," prompt ",g.nearby_building().get("id",""))
 check(g.nearby_building().get("id")==site.id and b.badge.visible,"simultaneous door and work context")
 var started:float=g.elapsed
 var pressed_at:Vector2=b.badge.get_global_rect().get_center()
 pointer(pressed_at,true,8)
 key(KEY_G)
 await frames(12)
 pointer(pressed_at,false,8)
 await frames()
 check(g.mode=="building" and g.active_portal.id==site.id and not b.badge.visible,"G wins with a Work finger held, stale release is ignored")
 if g.mode!="building":quit(1);return
 var room=g.separated
 if room.people.is_empty():printerr("no residents");quit(1);return
 var target:String=room.people[0].id
 var cell:Vector2i=room.plan.anchors[room.person_slots[target]]
 var aim:Vector2=room._centre(cell)
 var neighbor:=Vector2.INF
 for move in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
  var p:Vector2=room._centre(cell+move)
  if room._clear(p) and not room._route(room._cell(room.avatar),room._cell(p)).is_empty() and g.indoor_encounter._line(room,p,aim):
   neighbor=p;break
 check(neighbor.is_finite(),"resident contact point")
 if not neighbor.is_finite():quit(1);return
 var near_ok:=await walk_room(room,neighbor)
 if not near_ok:
  check(false,"interior route stalls at "+str(room.avatar)+" going to "+str(neighbor));quit(1);return
 print("Citizen ",target,", reached ",room.avatar,", context ",room.person_nearby())
 var talk:Button=h.building_button if h.building_button.visible else h.interact
 check(talk.text.contains("Говорить"),"real register at person, not job")
 await touch_control(talk,"talk to resident")
 if g.mode=="dialogue":
  check(g.merchant.case_id==target,"right witness")
  key(KEY_ESCAPE);await frames()
 else:check(room.speaking_to==target and room.speech.is_visible_in_tree(),"correct resident responds")
 check(g.mode=="building" and room==g.separated,"conversation retains room")
 check(await walk_room(room,room._centre(room.plan.entry)),"regular route back to entry")
 await touch_control(h.interact,"exit")
 check(g.mode=="playing" and g.player.position.distance_to(site.approach)<20.,"physical exit to same door after conversation")
 check(g.elapsed>started+.4,"courier clock keeps running outside work")
 key(KEY_G);await frames(12)
 check(g.mode=="building" and g.active_portal.id==site.id and not b.badge.visible,"G enters same house again")
 if g.mode!="building":quit(1);return
 room=g.separated
 check(room.person_slots.has(target),"same occupant after reentry")
 check(await walk_room(room,neighbor),"same walkable path after returning")
 var screen:Vector2=room.get_global_transform_with_canvas()*g._indoor_pursuit_view(room)*aim
 check(root.get_visible_rect().has_point(screen) and not g.view.blocks_gameplay(screen),"no work/control targeted over shot")
 var region=city.territories[city.key(Vector2i(Vector2(site.approach)/800))]
 var click:=InputEventMouseButton.new()
 click.position=screen;click.button_index=MOUSE_BUTTON_LEFT
 for down in [true,false]:
  click.pressed=down;root.push_input(click,true)
 await frames(12)
 check(not g.indoor_civilian_alive(target) and city.civic_law.level(region.owner)>0,"lethal projectile and intact warrant with active job")
 check(not b.badge.visible and b.contract.shift==state,"indoor alarm did not leak Work or end the shift")
 check(state.orders[state.target].deadline==deadline and g.elapsed>jobs_time,"deadline remains absolute")
 check(await walk_room(room,room._centre(room.plan.entry)),"can return to door after indoor incident")
 await touch_control(h.interact,"exit after alarm")
 await frames(12)
 check(g.mode=="playing" and b.badge.visible,"return to work affordance")
 if g.mode=="playing" and b.badge.visible:
  await touch_control(b.badge,"resume work")
  check(g.mode=="jobs" and b.screen.page=="manifest" and b.contract.shift==state,"resumes actual same shift at same deadline")
 print("Boundary ",root.size," ",checks," checks, ",failures," failures. Targets ",dimensions)
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
