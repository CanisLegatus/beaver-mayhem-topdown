extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
const Game=preload("res://scripts/game.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Weather=preload("res://scripts/jobs/guard_weather.gd")
var checks:=0
var failures:=0
var capture_dir:=""
var frame_capture:=false
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",msg)
func wait_draw(n:=1)->void:
 for i in n:
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func still(name:String)->void:
 if capture_dir=="" or DisplayServer.get_name()=="headless":return
 await wait_draw()
 check(root.get_texture().get_image().save_png(capture_dir.path_join(name+".png"))==OK,"frame "+name)
func click(b:Button)->void:
 if not is_instance_valid(b):check(false,"missing button");return
 for press in [true,false]:
  var e:=InputEventMouseButton.new()
  e.button_index=MOUSE_BUTTON_LEFT;e.position=b.get_global_rect().get_center();e.pressed=press
  root.push_input(e,true);await process_frame
 await process_frame
func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture_dir=a.trim_prefix("capture=")
  if a=="frames":frame_capture=true
 root.size=Vector2i(960,540)
 var counts:Dictionary={};var styles:Dictionary={};var weather:Dictionary={}
 var compressed:=0
 for seed_value in range(1,501):
  var n:=Watch.create(seed_value);counts[Watch.visit_count(n)]=true
  if n.raids.size()>=4 and int(n.raids[-1][0])-int(n.raids[0][0])<245:compressed+=1
  var plan:=Weather.forecast(seed_value);weather[plan.kind]=true
  check(plan==Weather.forecast(seed_value),"reproducible weather "+str(seed_value))
  for i in Watch.visit_count(n):
   n.index=i;styles[Watch.visitor_style(n)]=true
 check(counts.size()==5 and counts.has(2) and counts.has(6) and compressed>0,"two to six visitors, including dense runs of four or more")
 check(styles.size()==3 and weather.size()==3,"all three manners and three weather outcomes")
 var g:=Game.new();root.add_child(g);await process_frame
 g.sound.muted=false
 if g.mode!="menu":check(false,"start from dedicated test lobby");quit(1);return
 var front=g.view.panel.get_node("FrontMenu")
 await click(front.actions.Districts)
 check(g.mode=="test_options","actual front button opens test menu")
 await click(g.view.panel.get_node_or_null("OpenTestJobs"))
 check(g.mode=="job_test_options","actual public job test menu opens")
 await still("00-technical-shifts")
 for job in ["loader","clerk","baker"]:
  await click(g.view.panel.get_node_or_null("JobTest_"+job))
  check(g.mode=="jobs" and is_instance_valid(g.view.guard_lab) and g.view.guard_lab.contract.id==job and g.view.guard_lab.screen.page=="shift","actual direct start "+job)
  await still("01-work-"+job)
  g.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
  await wait_draw(4)
  check(g.mode=="job_test_options" and not is_instance_valid(g.view.guard_lab),"native back closes "+job)
 await click(g.view.panel.get_node_or_null("GuardShiftLab"))
 if not is_instance_valid(g.view.guard_lab):check(false,"guard entry");quit(1);return
 var t:Control=g.view.guard_lab.screen.content
 var seed_storm:=1
 var raid_at:=0.
 while raid_at==0.:
  var f:=Weather.forecast(seed_storm)
  if f.kind=="storm":
   for row in Watch.build_plan(seed_storm):
    if row[0]>maxf(170.,float(f.strikes[0])+4.) and float(row[0])+float(row[1])+1.<f.end-18.:
     raid_at=float(row[0])+float(row[1])+.18
     break
  if raid_at==0.:seed_storm+=1
 # Use a real rolled watch chosen for a repeatable storm screenshot. No
 # scripted schedule mutation; restore through the actual table constructor.
 var board:Node=g.view.guard_lab
 board.contract.shift.night=Watch.create(seed_storm)
 board.contract.shift.night.radio={} # This is the single raid visibility case, not a radio-wave loss test.
 board.screen.shift();t=board.screen.content
 # This fixture measures visibility of a thief during real rain; do not
 # let a well-fed dog autonomously intercept the visitor before sampling.
 t.supply_stock.satiety=55.
 await wait_draw(2)
 check(t.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"desk uses the same perspective camera")
 check(t.alarm_face.text==Watch.clock(t.night),"readable fallback clock prints the real time")
 var max_person:=0.
 for pos in t.positions:
  var center:Vector3=t.board_world(pos.pos)
  var screen_pos:Vector2=t.camera.unproject_position(center)*t.table_hit.size/Vector2(t.viewport.size)
  check(Rect2(Vector2.ZERO,t.table_hit.size).has_point(screen_pos),"every card center in frame")
  max_person=maxf(max_person,screen_pos.y)
 print("CARD_BOTTOM=",max_person)
 await still("02-seated-clock")
 var hand:Array=t.state.cols.duplicate(true)
 var prev:Vector3=t.camera.position
 var step:=0.
 var elapsed:=0.
 var frame_idx:=0
 check(Context.window(t),"lookout fixture")
 while t.view_in_motion and elapsed<2.1:
  await wait_draw()
  step=maxf(step,prev.distance_to(t.camera.position));prev=t.camera.position
  elapsed+=t.get_process_delta_time();frame_idx+=1
  if frame_capture and capture_dir!="" and DisplayServer.get_name()!="headless":root.get_texture().get_image().save_png(capture_dir.path_join("look-%03d.png"%frame_idx))
 check(t.night.outside and t.camera.position.distance_to(t.window_transform.origin)<.005,"look ends at real same-window eye")
 check(step<.115 and absf(t.window_transform.origin.y-t.table_transform.origin.y)<.13 and t.window_transform.origin.distance_to(t.table_transform.origin)<.31,"no plunge or camera teleport")
 check(t.camera.fov==56. and t.booth_roof.visible and t.table_hit.modulate.a==1. and t.state.cols==hand,"same lens, cards, roof and opacity")
 await still("03-clear-yard")
 var storm_start:float=t.weather.plan.strikes[0]
 var storm_time:=storm_start+.95
 while t.night.seconds<storm_time and not t.night.finished:
  t.attention.state.energy=1.0 # this fixture accelerates weather, not fatigue
  t._process(minf(.5,storm_time-float(t.night.seconds)))
 await wait_draw(8)
 check(t.weather.rain>.6 and t.weather.drops.visible and t.weather.wet.visible,"visible rain and damp yard")
 check(t.sound.rain_voice.playing and t.sound.rain_voice.stream.get_length()>5.,"recorded rain plays through real game mixer")
 check(t.sound.thunder_voice.playing,"recorded thunder follows the visual strike")
 await still("04-rain-yard")
 if raid_at>t.night.seconds:
  while t.night.seconds<raid_at:
   t.attention.state.energy=1.0
   t._process(minf(.5,raid_at-float(t.night.seconds)))
  print("STORM VISITOR fixture seconds=",t.night.seconds," expected=",raid_at," stage=",t.night.stage," index=",t.night.index," front=",t.night.get("front_guard",false)," lost=",t.night.lost," last=",t.night.last," raids=",t.night.raids)
  check(t.yard.thief.visible,"real thief approaches in the storm")
  await still("06-storm-visitor")
 check(Weather.step_mask_db(1.,.9)>28.,"thunder plus rain mask footsteps more than rain alone")
 var s:Dictionary=Watch.create(seed_storm)
 if not s.raids.is_empty():
  for i in s.raids.size():
   s.index=i
   if Watch.visitor_style(s)=="stealth":check(not Weather.step_heard(s,0.,0.,true),"silent profile has no audible warning")
 check(Context.focus(t,"desk"),"actual desk context")
 await click(t.head_look.primary)
 await create_timer(.7).timeout
 check(t.is_at_table() and t.state.cols==hand,"looking out retained the actual deal")
 g.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
 await wait_draw(5)
 check(g.mode=="job_test_options" and g.work_board.contract.is_empty(),"no persistent contract")
 await click(g.view.panel.get_node_or_null("JobTest_courier"))
 var guest:Node=g.view.courier_guest
 check(is_instance_valid(guest) and guest.disposable_job_world and guest!=g,"courier begins in independent test game")
 if is_instance_valid(guest):
  check(guest.mode=="jobs" and guest.work_board.contract.get("id","")=="courier" and guest.work_board.screen.page=="manifest","courier begins canonical route without a walk-to-work")
  check(guest.work_board.contract.shift.orders.size()==2,"real addressed parcels")
  await still("05-courier-shift")
  await click(g.view.courier_exit)
  await wait_draw(4)
  check(not is_instance_valid(guest) and g.mode=="job_test_options" and g.work_board.contract.is_empty(),"courier test discards the temporary contract")
 print("Guard weather revision: ",checks-failures,"/",checks)
 g.queue_free();await wait_draw(5);quit(1 if failures>0 else 0)
