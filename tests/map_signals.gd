extends SceneTree
const Signals=preload("res://scripts/strategy/map_signals.gd")
var errors=0
var game
var capture=false
func _initialize():call_deferred("run")
func check(ok,message):
 if ok:print("PASS ",message)
 else:errors+=1;push_error("FAIL "+message)
func map_node(node):
 if node.get_script()==preload("res://scripts/strategy/live_map.gd"):return node
 for child in node.get_children():
  var found=map_node(child)
  if found!=null:return found
 return null
func frames():
 for i in range(4):await process_frame
func select_at(canvas,point:Vector2,touch:bool):
 var pos:Vector2=canvas.get_global_transform_with_canvas()*point
 if touch:
  var event:=InputEventScreenTouch.new()
  event.index=0;event.position=pos;event.pressed=true
  root.push_input(event,true)
  var release:=event.duplicate() as InputEventScreenTouch
  release.pressed=false;root.push_input(release,true)
 else:
  var event:=InputEventMouseButton.new()
  event.button_index=MOUSE_BUTTON_LEFT;event.position=pos;event.pressed=true
  root.push_input(event,true)
  var release:=event.duplicate() as InputEventMouseButton
  release.pressed=false;root.push_input(release,true)
 await frames()
func snap(name):
 if not capture:return
 await frames();await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://docs/evidence/map-signals/"+name+".png")
func run():
 capture="--capture" in OS.get_cmdline_user_args()
 root.size=Vector2i(960,540);root.content_scale_size=root.size;root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 game=preload("res://scripts/game.gd").new();root.add_child(game);game.start_level(42,6);game.resume();game.sound.muted=true
 game.set_process(false);game.world.process_mode=Node.PROCESS_MODE_DISABLED;game.view.set_process(false)
 var s=game.strategy.state;var territory=s.territories["zone-1-2"]
 check(Signals.battle_info(s,territory,game.player.position).is_empty(),"quiet province has no battle markers")
 check(Signals.reinforcement_routes(s).is_empty(),"no green roads without actual dispatched support")
 game.view.toggle_map();var time_before=s.time;game.strategy._process(.5)
 check(game.mode=="map" and s.time>time_before,"actual strategic update advances world time while the map is open")
 game.resume()
 # Record the generated defender before any assault state changes.
 var defender:String=territory.owner
 var assault=s.order("beaver",territory.id,4)
 check(assault!="","real assault order available across the faction border")
 if assault=="":game.queue_free();await frames();quit(1);return
 var o=s.operations[assault];o.status="Assaulting";o.remaining=62;territory.status="Contested";s.battles.begin(o)
 var info=Signals.battle_info(s,territory,game.player.position)
 check(not info.is_empty() and not info.attackers.is_empty() and info.defender==defender and info.attackers[0].faction=="beaver",
  "sword reads assault faction; shield reads defending owner")
 # Use the real incoming road crossing, not a hard-coded compass direction.
 var bearing:=Vector2.ZERO
 for i in range(1,o.route.size()):
  if territory.bounds.has_point(o.route[i]) and not territory.bounds.has_point(o.route[i-1]):
   bearing=territory.bounds.get_center().direction_to(o.route[i-1]);break
 check(not bearing.is_zero_approx() and info.attackers[0].side.dot(bearing)>.99 and info.deadline==62,
  "approach side and deadline come from the live assault")
 var original_route=o.route.duplicate()
 for direction in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
  o.route=[territory.bounds.get_center()+direction*3000,territory.bounds.get_center()]
  info=Signals.battle_info(s,territory,game.player.position)
  check(info.attackers[0].side.dot(direction)>.99,"battle bearing follows external road approach "+str(direction))
 o.route=original_route
 var support=""
 for donor in s.territories.values():
  if donor.owner==territory.owner and donor.id!=territory.id:
   support=s.reinforce(donor.id,territory.id,territory.owner,4)
   if support!="":break
 check(support!="","real road-connected donor dispatch available")
 if support=="":game.queue_free();await frames();quit(1);return
 var operation=s.operations[support];var vehicle=s.fleet.vehicles[operation.vehicle_ids[0]]
 check(Signals.reinforcement_routes(s).is_empty(),"loading transport does not claim to be driving")
 vehicle.status="Traveling"
 var routes=Signals.reinforcement_routes(s)
 check(routes.size()==1 and routes[0].source==operation.source and routes[0].target==territory.id,"green road identifies the actual donor and destination")
 check(routes[0].points[0]==Vector2(vehicle.route[0]) and routes[0].remaining[0]==Vector2(vehicle.position),"road follows persistent fleet route and current vehicle position")
 var before=JSON.stringify(s.snapshot());Signals.reinforcement_routes(s);Signals.battle_info(s,territory,game.player.position)
 check(before==JSON.stringify(s.snapshot()),"map projection never mutates fleet, soldiers or simulation")
 vehicle.status="Unloading";check(Signals.reinforcement_routes(s).is_empty(),"green road clears at actual edge arrival/unloading")
 vehicle.status="Destroyed";check(Signals.reinforcement_routes(s).is_empty(),"destroyed convoy never highlights a route")
 vehicle.status="Returning";check(Signals.reinforcement_routes(s).is_empty(),"return journey does not masquerade as incoming support")
 vehicle.status="Traveling";operation.status="Completed";check(Signals.reinforcement_routes(s).is_empty(),"completed support removes its map route")
 operation.status="Traveling"
 var passengers=vehicle.passengers.duplicate();vehicle.passengers=[]
 check(Signals.reinforcement_routes(s).is_empty(),"empty vehicle does not advertise troop reinforcement")
 vehicle.passengers=passengers
 game.view.toggle_map();await frames()
 var canvas=map_node(game.view.panel)
 check(canvas!=null and game.mode=="map","existing live map still opens normally")
 canvas.set_process(false);canvas.animation_time=.12;canvas.refresh_signals();canvas.queue_redraw();await frames()
 check(canvas.battle_signals.has(territory.id) and canvas.support_routes.size()==1,"rendered map contains both sword/shield and incoming green roads")
 await snap("windup")
 canvas.animation_time=.42;canvas.queue_redraw();await snap("strike")
 if capture:
  DirAccess.make_dir_recursive_absolute("res://docs/evidence/map-signals/frames")
  for i in range(16):
   canvas.animation_time=float(i)/10;canvas.queue_redraw();await snap("frames/%02d"%i)
 # Project the *active* battle icon through the displayed map transform;
 # a hard-coded screen point may belong to a different province in this world.
 var center:Vector2=territory.bounds.get_center()*canvas.MAP_SCALE*canvas.zoom+canvas.offset
 var other:Vector2=s.territories["zone-1-3"].bounds.get_center()*canvas.MAP_SCALE*canvas.zoom+canvas.offset
 var details=game.view.strategy_view
 await select_at(canvas,other,false)
 check(details.selected=="zone-1-3","neighbor's displayed province responds")
 await select_at(canvas,center,false)
 check(details.current_tab=="territory" and details.selected==territory.id and canvas.battle_signals.has(territory.id),
  "active battle icon still selects the province inline with a mouse")
 await select_at(canvas,other,false)
 check(details.selected=="zone-1-3","mouse moved selection away before touch check")
 await select_at(canvas,center,true)
 check(details.current_tab=="territory" and details.selected==territory.id and canvas.battle_signals.has(territory.id),
  "active battle icon still selects the province inline with a touch")
 # Capture hold alone must also show attack/defense roles and its deadline.
 var capture_t=s.territories["zone-4-4"];capture_t.capture=15;capture_t.claimant="spacex"
 info=Signals.battle_info(s,capture_t,capture_t.control)
 check(info.attackers[0].faction=="spacex" and info.deadline==60,"capture-only attack shows claimant and remaining hold time")
 o.status="Completed";s.battles.battles[assault].status="Ended";territory.status="Secure"
 check(Signals.battle_info(s,territory,game.player.position).is_empty(),"sword and shield clear when the fight ends")
 vehicle.status="Unloading";canvas.refresh_signals();canvas.queue_redraw();await snap("arrived")
 check(canvas.support_routes.is_empty(),"rendered green paths disappear after unload begins")
 var began=Time.get_ticks_usec()
 for i in range(120):canvas.refresh_signals()
 print("MAP SIGNAL PROFILE mean ",snappedf(float(Time.get_ticks_usec()-began)/120/1000,.001)," ms for 25 provinces; excludes drawing")
 game.queue_free();await frames();print("MAP SIGNAL errors=",errors);quit(0 if errors==0 else 1)
