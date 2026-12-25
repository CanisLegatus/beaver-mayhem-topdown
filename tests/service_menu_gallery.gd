extends SceneTree
## Capture actual gameplay modal controls; render only on snapshots.
const Game=preload("res://scripts/game.gd")
const Layout=preload("res://scripts/home/state.gd")
const Access=preload("res://scripts/interiors/house_access.gd")
const Flow=preload("res://scripts/transit/street_traffic.gd")
var capture_dir:=""
var corrected_only:=false
var failures:=0
var checks:=0
var g
func _initialize()->void:_run.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL service gallery: ",msg)
func frames(n:=4)->void:
 for i in n:await process_frame
func snap(name0:String)->void:
 if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
 if corrected_only and name0 not in ["00-residence-picker","05a-metro-ticket","05-metro-scheme","06-metro-directory","06b-bus-trip","08-car-confirm","09-car-cockpit"]:return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(capture_dir.path_join(name0+".png"))==OK,"saved actual "+name0)
 RenderingServer.render_loop_enabled=false
func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.content_scale_size=Vector2i(960,540);root.size=Vector2i(1280,720)
 root.gui_embed_subwindows=true
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture_dir=a.trim_prefix("capture=")
  elif a=="corrected-only":corrected_only=true
 if not capture_dir.is_empty():RenderingServer.render_loop_enabled=false
 g=Game.new();root.add_child(g)
 var end:=Time.get_ticks_msec()+90000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<end:await process_frame
 if g.level==null:quit(1);return
 g._show_residence_picker();await frames();await snap("00-residence-picker")
 g._confirm_residence("beaver-bank-127");await frames()
 if not is_instance_valid(g.home_room):quit(1);return
 g.sound.muted=true;g.money=950
 var house:Control=g.home_room
 house.avatar=house.cell_center(Layout.TERMINAL)+Vector2(0,40);house.interact();await frames()
 var shop=g.home_shop
 check(is_instance_valid(shop),"actual home terminal")
 if is_instance_valid(shop):
  shop.select_product("fridge_cream");await frames();await snap("01-furniture-catalogue")
  shop.show_floors(true);shop.select_product("walnut");await frames();await snap("02-floor-catalogue")
  shop.closed.emit();await frames()
 g._close_home();await frames()
 var b=g.work_board
 b.open();b.screen.list_jobs({});await frames()
 check(g.mode=="jobs","actual vacancies")
 await snap("03-vacancies")
 var offers:Dictionary=b.vacancies()
 b.screen.detail("guard",offers.get("guard",{}));await frames();await snap("04-guard-vacancy")
 b.leave();await frames()
 # Enter stock public metro. The normal mode owns HUD visibility.
 var station_stop:Dictionary={}
 for row:Dictionary in g.transit_network.stops:
  if row.mode=="metro" and str(row.get("faction",""))=="beaver":
   station_stop=row;break
 if not station_stop.is_empty():
  g.player.position=station_stop.get("street_entrance",station_stop.position)
  g.player.force_update_transform();g.level.stream_at(g.player.position,true)
  g.camera.reset_smoothing();g.camera.force_update_scroll()
  g.external_action_age=0.;g._update_external_actions(true);await frames()
  g.open_transit("metro:"+str(station_stop.id));await frames()
  var metro:Control=g.separated
  check(g.mode=="station" and is_instance_valid(metro),"actual public metro opens")
  if g.mode=="station" and is_instance_valid(metro):
   metro.set_process(false)
   # Walk collision-checked corridor to the real ticket booth.
   for target:Vector2 in [Vector2(0.,0.),Vector2(-3.55,-1.23)]:
    for i in 180:
     if metro.pose.distance_to(target)<.09:break
     metro._walk_step(metro.pose.move_toward(target,.095))
   metro._advance(.01);g.view.refresh_values();await frames()
   check(metro._can_buy(),"cashier reachable by stock walk steps")
   await snap("05a-metro-ticket")
   metro.map_button.pressed.emit();g.view.refresh_values();await frames()
   check(metro.metro_map.visible and not g.view.hud.visible,"stock map modal suppresses action HUD")
   await snap("05-metro-scheme")
   metro.metro_map.buttons[3].pressed.emit();await frames()
   check(metro.metro_map.directory.visible and not g.view.hud.visible,"stock directory modal owns screen")
   await snap("06-metro-directory")
   metro.metro_map.dismiss_button.pressed.emit();g.view.refresh_values();await frames()
   check(not metro.metro_map.visible and g.view.hud.visible,"closing modal restores stock interaction")
   g._close_separate();await frames()
 else:check(false,"missing beaver metro station")
 # Real bus service. No legacy destination fake: board a waiting vehicle.
 var service=g.surface_bus
 var bus_line:Dictionary=g.transit_network._line_index.get("bus:П1",{})
 if not bus_line.is_empty() and bus_line.stop_ids.size()>=3:
  var start:Dictionary=g.transit_network.stop(bus_line.stop_ids[1])
  var last:Dictionary=g.transit_network.stop(bus_line.stop_ids[2])
  g.player.position=start.position;g.player.velocity=Vector2.ZERO
  g.level.stream_at(start.position,true);g.camera.reset_smoothing();g.camera.force_update_scroll()
  g.external_action_age=0.;await frames()
  var run:Dictionary={}
  for i in 20000:
   service.step(.12)
   for ready:Dictionary in service.doors:
    if not str(ready.id).begins_with("bus:П1/") or ready.phase.stop.id!=start.id or ready.phase.next.id!=last.id:continue
    run=ready;break
   if not run.is_empty():break
  check(not run.is_empty(),"real bus stopped for boarding")
  if not run.is_empty():
   g.player.position=Vector2(run.door).move_toward(start.position,39.)
   g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
   g._update_external_actions(true);await frames()
   g.open_transit(service.visit(run));await frames()
   check(g.mode=="transit" and not g.view.hud.visible,"stock bus travel hides on-foot HUD")
   if g.mode=="transit":
    await snap("06b-bus-trip")
    if is_instance_valid(g.separated) and run.open:g.separated.leave();await frames()
    elif g.mode=="transit":g._close_separate();await frames()
 else:check(false,"bus frontier route unavailable")
 # Real QTE controller at an actual locked site, not a static concept.
 var found:Dictionary={}
 for row:Dictionary in g.building_portals.query(Access.HOMES).slice(0,160):
  if not g.house_access.locked(g,row):continue
  g.level.stream_at(row.approach,true)
  var full:Dictionary=g.building_portals.resolve(g.level,row.id)
  if full.is_empty() or g.building_portals.nearby(g.level,full.approach).get("id","")!=full.id:continue
  found=full;break
 if not found.is_empty():
  g.player.position=found.approach;g.player.force_update_transform();g.camera.reset_smoothing();g.camera.force_update_scroll();await frames()
  g.house_access.start(g,found);await frames()
  check(is_instance_valid(g.house_access.panel),"physical locked door QTE")
  if is_instance_valid(g.house_access.panel):await snap("07-lockpicking");g.house_access.cancel(g)
 # Actual car theft confirmation from existing ambient traffic actor.
 var c=g.personal_car;var traffic=g.street_traffic
 if is_instance_valid(c):
  traffic.set_process(false);g.strategy.state.civic_law.on_death()
  var pos:Vector2=g.level.home_site.path
  g.level.stream_at(pos,true);g.player.position=pos+Vector2(4,0)
  g.player.force_update_transform();g.camera.reset_smoothing();g.camera.force_update_scroll()
  var a=Flow.Car.new();a.token=traffic.next_token;traffic.next_token+=1;a.pos=pos;a.skin=1;a.speed=0.;a.parked=true;traffic.cars.append(a)
  c.toggle();await frames()
  check(is_instance_valid(c.pending_dialog),"actual car theft confirmation")
  if is_instance_valid(c.pending_dialog):
   await snap("08-car-confirm")
   c.pending_dialog.get_ok_button().pressed.emit();await frames()
   c.hud._process(.2);await snap("09-car-cockpit")
 print("SERVICE GALLERY ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
