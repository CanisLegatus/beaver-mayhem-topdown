extends SceneTree
const Game=preload("res://scripts/game.gd")
var checks:=0
var failures:=0
var g
func check(ok:bool,what:String):
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",what)
func _initialize():run.call_deferred()
func frames():
 await physics_frame;await physics_frame;await process_frame;await process_frame
func tap(b:Button):
 check(b.is_visible_in_tree() and not b.disabled,"tap target visible and enabled: "+b.text)
 var center=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var t:=InputEventScreenTouch.new()
  t.index=7;t.pressed=pressed;t.position=center
  root.push_input(t,true)
  await process_frame
 await frames()
func run():
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true;g.set_immortal(true)
 var s=g.strategy.state
 var h=g.view.hud
 var site:Dictionary
 var car:Dictionary
 for candidate in g.building_portals.by_id.values():
  if candidate.kind!=("civil_admin" if "--admin" in OS.get_cmdline_user_args() else "house"):continue
  site=g.building_portals.resolve(g.level,candidate.id)
  if site.is_empty():continue
  var zone=s.key(Vector2i(site.approach/800))
  var cars=s.fleet.available(zone,"infantry").filter(func(v):return v.has("station") and v.position.distance_to(site.approach)>310 and v.position.distance_to(site.approach)<780)
  if not cars.is_empty() and s.territories[zone].militia.size()>=4:
   car=cars[0];break
 check(not car.is_empty(),"house near a real station")
 if car.is_empty():quit(1);return
 var t=s.territories[car.home]
 s.time=420.0
 g.player.position=site.approach
 g.level.stream_at(g.player.position,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.external_action_age=0.0
 g.strategy.update_transport()
 await frames()
 print("house ",site.id," doorstep ",site.approach," car ",car.position," faction ",t.owner)
 await tap(h.building_button if h.building_button.visible else h.interact)
 check(g.mode=="building","entered residential home")
 if g.mode!="building":quit(1);return
 var room=g.separated
 var id=room.people[0].id
 var cell=room.plan.anchors[room.person_slots[id]]
 var aim=room._centre(cell)
 for direction in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]:
  var point=room._centre(cell+direction)
  if room._clear(point) and g.indoor_encounter._line(room,point,aim):
   room.avatar=point;break
 await frames()
 room._place()
 # The reverse ray is empty: no warrant for a miss into furniture/wall.
 var opposite:Vector2=room.avatar+(room.avatar-aim)
 check(g._try_indoor_shot(room.get_global_transform_with_canvas()*g._indoor_pursuit_view(room)*opposite),"a miss still consumes shared fire cycle")
 while g.player.cooldown>0.:await physics_frame
 check(g.indoor_civilian_alive(id) and s.civic_law.level(t.owner)==0,"miss cannot wound or register an assault")
 var roster=t.militia.map(func(r):return r.id)
 var p:Vector2=room.get_global_transform_with_canvas()*g._indoor_pursuit_view(room)*aim
 check(g.get_viewport_rect().has_point(p),"target is on screen")
 var click:=InputEventMouseButton.new()
 click.pressed=true;click.position=p;click.button_index=MOUSE_BUTTON_LEFT
 root.push_input(click,true)
 click.pressed=false;root.push_input(click,true)
 for _i in range(40):
  if not g.indoor_civilian_alive(id):break
  await physics_frame
 print("aim ",aim," avatar ",room.avatar," input ",p," incident ",s.civic_law.level(t.owner)," ",car.status," ",car.passengers)
 check(not g.indoor_civilian_alive(id) and not room.person_slots.has(id) and s.civic_law.level(t.owner)>0,"one actual lethal hit and law outcome")
 check(g.indoor_encounter.occupants().is_empty(),"no instant spawn")
 print("route points ",car.route.size())
 var warranted:int=s.civic_law.level(t.owner)
 var ids:Array=car.passengers.duplicate()
 check(ids.size()==4 and ids.all(func(i):return i in roster),"dispatch roster")
 if ids.size()!=4:quit(1);return
 var last:Vector2=car.position
 var travelled:=0.0
 for i in 3300:
  await physics_frame
  if i%180==0:print("frame ",i," ",car.status," ",car.position," idx ",car.index," door ",s.response_door)
  travelled+=car.position.distance_to(last);last=car.position
  if ids.all(func(id):
   var actor=g.strategy.soldiers.get(id)
   return is_instance_valid(actor) and g.indoor_encounter._inside.has(actor.get_instance_id())
  ):break
 print("distance ",travelled," car ",car.position," crew ",car.passengers," inside ",g.indoor_encounter.occupants()," pending ",g.doorway_pursuit.pending_count())
 check(travelled>80 and car.passengers.is_empty(),"car arrived and discharged")
 check(g.indoor_pursuers_active(),"officer really entered through doorway")
 check(ids.all(func(id):
  var actor=g.strategy.soldiers.get(id)
  return is_instance_valid(actor) and g.indoor_encounter._inside.has(actor.get_instance_id())
 ),"full four-person response followed from car")
 var first:=false
 for officer in ids:
  var actor=g.strategy.soldiers.get(officer)
  if is_instance_valid(actor):
   print(officer," ",actor.position," → ",site.approach)
   if g.indoor_encounter._inside.has(actor.get_instance_id()) and actor.position.distance_to(site.approach)<=12:first=true
 check(first,"same officer, same outside door")
 check(t.militia.size()==roster.size() and s.civic_law.level(t.owner)==warranted,"no second warrant or duplicate roster")
 g._close_separate()
 check(g.mode=="playing" and g.indoor_entrance.is_empty() and not s.response_door.is_finite(),"indoor response isolated to this address")
 check(ids.all(func(i):return is_instance_valid(g.strategy.soldiers.get(i))),"same officers retained on leaving")
 print("Door call: ",checks," checks, ",failures," failures")
 quit(1 if failures else 0)
