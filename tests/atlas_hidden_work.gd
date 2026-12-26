extends SceneTree
# Real Metropolis World Edition, street HUD, two native screen contacts for
# pinch/zoom, live route pin, and resumed native-stick movement.
# Run with: --headless --max-fps 60 --script tests/atlas_hidden_work.gd -- --world-30x-metropolis
const Game=preload("res://scripts/game.gd")
const Car=preload("res://scripts/transit/personal_car.gd")
const AtlasCanvas=preload("res://scripts/strategy/live_map.gd")
const FieldTap=preload("res://tests/field_hud_tap.gd")
const ROAD:=Vector2(103000.,102020.)
const IGNORE_FRAMES:=12
const WALK_FRAMES:=140
var g
var checks:=0
var failures:=0
var regular_back_policy:=true
var m:Control
var walk_origin:=ROAD
var walk_direction:=Vector2.RIGHT

func _initialize()->void:
 run.call_deferred()

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1
 print("PASS " if ok else "FAIL ",label)

func frames(n:int)->void:
 for i in n:await process_frame

func touch(id:int,at:Vector2,pressed:bool)->void:
 var event:=InputEventScreenTouch.new()
 event.index=id;event.position=at;event.pressed=pressed
 root.push_input(event,true)

func drag(id:int,at:Vector2,relative:Vector2)->void:
 var event:=InputEventScreenDrag.new()
 event.index=id;event.position=at;event.relative=relative
 root.push_input(event,true)

func panorama(p:Vector2)->Vector2:
 return m.get_global_transform_with_canvas()*p

func viewport_wait()->bool:
 var deadline:=Time.get_ticks_msec()+12000
 while Time.get_ticks_msec()<deadline:
  if g.level.pending.is_empty():return true
  await process_frame
 return false

func reset_walk()->void:
 # Same fixture between trials; each measured walk consists only of native
 # input frames. This does not rebuild the UI panel or touch its work counters.
 g.player.position=walk_origin;g.player.velocity=Vector2.ZERO
 g.player.impacts.velocity=Vector2.ZERO
 g.level.stream_at(walk_origin,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 await viewport_wait()
 await frames(15)

func _quantile(values:Array[float],q:float)->float:
 var sorted:=values.duplicate()
 sorted.sort()
 return sorted[clampi(ceili(q*sorted.size())-1,0,sorted.size()-1)]

func walk(label:String)->Dictionary:
 var home:Vector2=g.view.hud.get_global_transform_with_canvas()*g.view.hud.stick_home(false)
 touch(4,home,true);drag(4,home+walk_direction*54.,walk_direction*54.)
 var start:Vector2=g.player.position
 var prior_pos:=start
 var prior_camera:Vector2=g.camera.get_screen_center_position()
 var prior_frame_us:=Time.get_ticks_usec()
 var prior_origin:Vector2=m.atlas.last_origin if is_instance_valid(m) else Vector2.INF
 var prior_age:float=m.animation_time if is_instance_valid(m) else -1.
 var map_refreshes:=0
 var reroutes:=0
 var map_age_steps:=0
 var peak_map_us:=0
 var peak_step:=0.
 var peak_camera_step:=0.
 var max_zoom_change:=0.
 var base_zoom:Vector2=g.camera.zoom
 var frametimes:Array[float]=[]
 var last_refresh_clock:=float(m.refresh_clock) if is_instance_valid(m) else 0.
 for i in WALK_FRAMES:
  await process_frame
  var now:=Time.get_ticks_usec()
  var camera_at:Vector2=g.camera.get_screen_center_position()
  var pos:Vector2=g.player.position
  if i>=IGNORE_FRAMES:
   frametimes.append((now-prior_frame_us)/1000.)
   peak_step=maxf(peak_step,prior_pos.distance_to(pos))
   peak_camera_step=maxf(peak_camera_step,prior_camera.distance_to(camera_at))
   max_zoom_change=maxf(max_zoom_change,base_zoom.distance_to(g.camera.zoom))
  if is_instance_valid(m):
   if not is_equal_approx(m.animation_time,prior_age):map_age_steps+=1
   if m.refresh_clock>last_refresh_clock+.005:
    map_refreshes+=1
    peak_map_us=maxi(peak_map_us,m.refresh_us)
   if m.atlas.last_origin!=prior_origin:reroutes+=1
   prior_age=m.animation_time;prior_origin=m.atlas.last_origin;last_refresh_clock=m.refresh_clock
  prior_pos=pos;prior_camera=camera_at;prior_frame_us=now
 touch(4,home,false)
 var report:={"distance":start.distance_to(g.player.position),"peak_step":peak_step,
  "peak_camera_step":peak_camera_step,"max_zoom_change":max_zoom_change,"p95_ms":_quantile(frametimes,.95),
  "p99_ms":_quantile(frametimes,.99),"max_ms":frametimes.max(),"map_updates":map_refreshes,
  "map_peaks_ms":peak_map_us/1000.,"map_reroutes":reroutes,"map_age_steps":map_age_steps}
 print("WALK ",label," ",report)
 return report

func open_atlas()->bool:
 Input.emulate_mouse_from_touch=true
 await FieldTap.tap(g.view.hud.map_button)
 await frames(3)
 return bind_atlas()

func bind_atlas()->bool:
 var found:Array=g.view.panel.get_children().filter(func(n):return n.get_script()==AtlasCanvas)
 if found.size()!=1 or g.mode!="map":return false
 m=found[0]
 Input.emulate_mouse_from_touch=false
 return true

func pinch()->void:
 var a:=Vector2(180,225);var b:=Vector2(270,225)
 touch(1,panorama(a),true);touch(2,panorama(b),true)
 drag(1,panorama(a-Vector2(64,0)),Vector2(-64,0))
 drag(2,panorama(b+Vector2(64,0)),Vector2(64,0))
 touch(1,panorama(a-Vector2(64,0)),false);touch(2,panorama(b+Vector2(64,0)),false)
 await frames(4)

func close_atlas()->bool:
 var close:Array=g.view.panel.get_children().filter(func(n):return n is Button and n.text=="В ИГРУ")
 if close.size()!=1:return false
 await FieldTap.tap(close[0])
 Input.emulate_mouse_from_touch=true
 await frames(3)
 return g.mode=="playing" and g.controls.left_id==-1 and g.controls.right_id==-1 and (
  not is_instance_valid(m) or (m.fingers.is_empty() and not m.is_visible_in_tree()))

func run()->void:
 root.size=Vector2i(1280,720)
 root.content_scale_size=root.size
 root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 regular_back_policy=quit_on_go_back
 g=Game.new();root.add_child(g)
 var start:=Time.get_ticks_msec()
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()-start<80000:await process_frame
 if g.level==null or g.mode=="loading":quit(2);return
 var metro:bool=g.level.model.generation==12
 check(metro or g.level.model.generation==10,"Real generation-12 Metropolis or generation-10 world")
 # Test the original behavior outside the atlas without asking SceneTree
 # to actually terminate this test app on an Android Back notification.
 g.show_screen("menu");g.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
 check(g.mode=="menu" and quit_on_go_back==regular_back_policy,"main menu keeps its original Android Back policy")
 g.resume();g.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
 check(g.mode=="paused" and g.view._shell_claims_back and not quit_on_go_back,"normal gameplay Back opens pause, which claims Android Back")
 g.resume();await frames(2)
 check(quit_on_go_back==regular_back_policy,"resuming from pause restores the normal system Back policy")
 g.sound.muted=true;g.set_immortal(true)
 if not metro:
  var cell:=Vector2i(g.level.model.spawn/800.)
  var longest:=0.
  for y in range(cell.y-2,cell.y+3):
   for x in range(cell.x-2,cell.x+3):
    for edge in g.level.model.country.cells.get(Vector2i(x,y),[]):
     var first:Vector2=edge.a
     var last:Vector2=edge.b
     if first.distance_to(last)>longest:
      longest=first.distance_to(last)
      walk_origin=first.lerp(last,.20);walk_direction=first.direction_to(last)
  check(longest>450.,"an uninterrupted physical road from the real country graph")
 await reset_walk()
 var settled:Dictionary=await walk("unopened")
 check(settled.distance>80. and settled.max_zoom_change<.0001,"unopened street walk produced motion at fixed camera zoom")

 await reset_walk()
 check(await open_atlas(),"real map HUD touch enters live atlas")
 if not is_instance_valid(m):quit(1);return
 check(not quit_on_go_back,"only the open atlas overrides default Android quit behavior")
 await pinch()
 check(m.zoom>2. and m.atlas.pin.is_empty(),"real two-contact pinch zooms without placing a route pin")
 check(await close_atlas(),"map close consumes its input and returns to street")
 check(not is_instance_valid(m) and g.view.panel.get_child_count()==0 and quit_on_go_back==regular_back_policy,
  "close disposes the map canvas and controls and restores the normal Back policy")
 var pinch_only:Dictionary=await walk("pinch-only")
 check(pinch_only.distance>80. and pinch_only.max_zoom_change<.0001,"resumed touch control and unchanged 2D world zoom")
 check(pinch_only.map_age_steps==0 and pinch_only.map_updates==0,"hidden atlas performs no ticks after pinch-only session")

 await reset_walk()
 check(await open_atlas(),"same real HUD reopens atlas")
 if not is_instance_valid(m):quit(1);return
 await pinch()
 var target:=panorama(Vector2(312,265))
 touch(1,target,true);touch(1,target,false)
 await frames(4)
 check(not m.atlas.pin.is_empty() and m.atlas.last_origin.is_finite(),"zoomed atlas tap creates a live route")
 await capture("atlas-zoomed")
 check(await close_atlas(),"close after pin and pinch through real button")
 var pinned:Dictionary=await walk("pinch+pin")
 check(pinned.distance>80. and pinned.max_zoom_change<.0001,"resumed movement stays responsive at same zoom")
 check(pinned.map_reroutes==0 and pinned.map_age_steps==0 and pinned.map_updates==0,"no hidden atlas redraw, battle refresh or synchronous reroute while walking")
 check(not g.controls.firing() and g.controls.left_id==-1,"motion releases normally; pinch did not leak into weapon stick")
 var saved_pin:Dictionary=g.level.get_meta("atlas_pin",{}).duplicate()
 await capture("street-after-atlas")

 check(await open_atlas(),"map can be reopened after a full resumed walk")
 var same_pin:bool=m.atlas.pin.get("id")==saved_pin.get("id") and m.atlas.pin.get("pos")==saved_pin.get("pos")
 var origin_error:float=m.atlas.last_origin.distance_to(g.player.position)
 var two_physics_steps:float=2.*g.player_walk_speed()/Engine.physics_ticks_per_second
 print("REOPEN saved pin=",saved_pin.get("id")," new pin=",m.atlas.pin.get("id")," origin delta=",origin_error)
 check(same_pin and origin_error<=two_physics_steps and m.is_processing(),
  "same pin survives; visible map routes from current (not old) position")
 var open_atlas_age:float=m.animation_time
 await frames(6)
 check(m.animation_time>open_atlas_age,"visible atlas refresh remains enabled")
 await pinch()
 var esc:=InputEventKey.new()
 esc.keycode=KEY_ESCAPE;esc.physical_keycode=KEY_ESCAPE;esc.pressed=true
 root.push_input(esc,true)
 await frames(2)
 check(g.mode=="playing" and not is_instance_valid(m),"Escape closes and releases the atlas")
 check(await open_atlas(),"atlas opens after Escape")
 touch(1,panorama(Vector2(178,218)),true)
 touch(2,panorama(Vector2(262,218)),true)
 check(m.fingers.size()==2,"Back starts while the map owns both touch contacts")
 var a:=panorama(Vector2(178,218));var b:=panorama(Vector2(262,218))
 root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
 await frames(2)
 check(g.mode=="playing" and not is_instance_valid(m) and g.controls.left_id==-1 and g.controls.right_id==-1
  and quit_on_go_back==regular_back_policy,"Android Back releases the atlas contacts and restores its original policy")
 touch(1,a,false);touch(2,b,false)
 check(g.level.get_meta("atlas_pin",{})==saved_pin,"both back paths preserve the saved navigation target")
 if metro:
  await metro_round_trip()
  await cockpit_round_trip()
 print("ATLAS_HIDDEN_WORK ",checks-failures,"/",checks)
 g.queue_free();await frames(3)
 quit(int(failures>0))


func metro_round_trip()->void:
 var listed:Array=g.transit_network.stops.filter(func(stop:Dictionary)->bool:return stop.mode=="metro")
 var station:Dictionary={}
 for candidate:Dictionary in listed:
  var at:Vector2=candidate.get("street_entrance",candidate.position)
  if station.is_empty() or at.distance_squared_to(walk_origin)<Vector2(station.get("street_entrance",station.position)).distance_squared_to(walk_origin):
   station=candidate
 check(not station.is_empty(),"Metropolis has a physical metro entrance")
 if station.is_empty():return
 g.player.position=station.get("street_entrance",station.position)
 g.player.velocity=Vector2.ZERO;g.level.stream_at(g.player.position,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 await viewport_wait()
 await frames(10)
 Input.emulate_mouse_from_touch=true
 await FieldTap.tap(g.view.hud.transit_button)
 await frames(12)
 check(g.mode=="station" and is_instance_valid(g.separated),"real street transit HUD opens the 3D station")
 if g.mode!="station":return
 check(not is_instance_valid(m),"entering the metro does not revive or retain the closed map")
 var snapshot:Dictionary=g.level.get_meta("atlas_pin",{}).duplicate()
 var back:=InputEventKey.new()
 back.keycode=KEY_ESCAPE;back.physical_keycode=KEY_ESCAPE;back.pressed=true
 root.push_input(back,true)
 await frames(12)
 check(g.mode=="playing" and g.world.visible and g.level.get_meta("atlas_pin",{})==snapshot,
  "back from 3D returns the real street and leaves navigation intact")


func capture(id:String)->void:
 var folder:=OS.get_environment("BM_ATLAS_CAPTURE")
 if folder.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame
 await RenderingServer.frame_post_draw
 var file:=folder.path_join(id+".png")
 check(root.get_texture().get_image().save_png(file)==OK,"native render saved: "+id)

func cockpit_round_trip()->void:
 g.mode="residence";g._confirm_residence("beaver-bank-127");g._close_home()
 await frames(10)
 var c:Car=g.personal_car
 check(is_instance_valid(c),"production residence supplies a personal car")
 if not is_instance_valid(c):return
 c.position=ROAD;c.rotation=0.;g.player.position=ROAD+Vector2(0,-58.)
 g.level.stream_at(g.player.position,true)
 await viewport_wait()
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 await frames(14)
 if not c.can_board():
  check(false,"test road shoulder permits boarding");return
 var board:Vector2=c.hud.get_global_transform_with_canvas()*c.hud.regions["board"].get_center()
 touch(6,board,true);touch(6,board,false)
 await frames(5)
 check(c.driving and c.hud.cockpit,"native cockpit button boards the real car")
 if not c.driving:return
 var gas:Vector2=c.hud.get_global_transform_with_canvas()*c.hud.regions["gas"].get_center()
 touch(6,gas,true)
 await frames(45)
 check(c.speed>40.,"real street engine accelerates through held Gas")
 var button:Vector2=c.hud.get_global_transform_with_canvas()*c.hud.regions["map"].get_center()
 touch(7,button,true);touch(7,button,false)
 await frames(4)
 check(bind_atlas() and c.driving and c.hud.touches.is_empty(),"cockpit touch opens map and clears held gas")
 if not is_instance_valid(m) or g.mode!="map":return
 await pinch()
 var map_zoom:Vector2=g.camera.zoom
 check(await close_atlas(),"close the zoomed cockpit map via the same real control")
 check(not is_instance_valid(m) and c.driving and c.hud.touches.is_empty(),"map releases while car ownership remains")
 var old_road:Vector2=c.position
 gas=c.hud.get_global_transform_with_canvas()*c.hud.regions["gas"].get_center()
 touch(6,gas,true)
 var zoom_step:=0.
 for i in 45:
  await process_frame
  zoom_step=maxf(zoom_step,map_zoom.distance_to(g.camera.zoom))
  map_zoom=g.camera.zoom
 touch(6,gas,false)
 check(c.position.distance_to(old_road)>40. and zoom_step<.05,"car moves again with bounded normal camera zoom increments")
 await capture("cockpit-after-atlas")
