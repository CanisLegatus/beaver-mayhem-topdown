extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
# Drive the released test menu on native, non-mouse-emulated touches.
const Game=preload("res://scripts/game.gd")
const Coffee=preload("res://scripts/jobs/guard_coffee.gd")
var checks:=0
var failures:=0
var capture:=""
var motion:=""
var g:Node
var t:Control

func _initialize()->void:_test.call_deferred()

func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL guard drip coffee: ",msg)

func button(parent:Node,caption:String)->Button:
 if parent==null:return null
 if parent is Button and parent.is_visible_in_tree() and not parent.disabled and parent.text.begins_with(caption):return parent
 for child:Node in parent.get_children():
  var b:=button(child,caption)
  if b:return b
 return null

func tap(b:Button)->void:
 if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:
  check(false,"usable touch control: "+("%s (visible=%s, disabled=%s)"%[b.text,b.is_visible_in_tree(),b.disabled] if b else "null"))
  return
 for pressed:bool in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=b.get_global_rect().get_center();event.pressed=pressed;event.index=4
  root.push_input(event,true);await process_frame
 for _i in 3:await process_frame

func drink()->void:
 check(Context.focus(t,Context.drink_target(t)),"physical cup/kettle context selected")
 await tap(t.head_look.primary)
func choose_drink()->void:
 check(Context.focus(t,Context.drink_target(t)) and t.head_look.secondary.visible,"physical drink context offers choice")
 await tap(t.head_look.secondary)
func step(seconds:float)->void:
 for _i in maxi(1,ceili(seconds/.025)):t._process(seconds/float(maxi(1,ceili(seconds/.025))))

func seek(grade:int)->void:
 var brew:Node3D=t.tea.coffee
 for _i in 70:
  if brew.showing_qte() and Coffee.grade(brew.needle())==grade:return
  step(.02)

func snap(name:String)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(capture.path_join(name+".png"))==OK,"native scene "+name)

func motion_capture()->void:
 var brew:Node3D=t.tea.coffee
 var water_frames:=0
 var drain_frames:=0
 for i in ceili((Coffee.SETUP+Coffee.WET+Coffee.DRAIN)/.04)+2:
  if brew.playable() and Coffee.grade(brew.needle())==2:
   await tap(t.coffee_lock)
  step(.04)
  if brew.showing_qte() and brew.finished_pours==0:
   water_frames+=1
   check(t.tea.coffee.clean.get_surface_count()==1 and t.coffee_bar.visible,"water frame and QTE agree")
  elif brew.phase=="drain" and brew.finished_pours==0:
   drain_frames+=1
   check(t.tea.coffee.clean.get_surface_count()==0 and not t.coffee_bar.visible,"drain frame has no water QTE")
  await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_jpg(motion.path_join("frame%03d.jpg"%i),.94)
 print("Recorded water frames: ",water_frames," at 25 fps; separate drain frames: ",drain_frames)
 check(water_frames>=99 and water_frames<=101,"camera proof records about 100 consecutive water frames (four seconds at 25 FPS)")
 check(drain_frames>=32 and drain_frames<=34,"camera proof records separate 1.3-second drain")

func warm_wait()->void:
 var started:=Time.get_ticks_msec()
 while t.has_meta("guard_warming") and Time.get_ticks_msec()-started<120000:await process_frame
 check(not t.has_meta("guard_warming"),"real shift prewarms")

func heat()->void:
 t.attention.state.stress=0.0
 if not t.power_available:t.set_guard_power_available(true)
 var empty:bool=t.tea.cups_left==0
 await drink()
 if empty:
  step(t.tea.REFILL_TIME+.02)
  await create_timer(.62).timeout
 step(.60)
 check(is_instance_valid(t.tea.kettle_indicator) and t.tea.kettle_indicator.emission_enabled,"fitted switch glows red during heating")
 await snap("00-kettle-heating")
 step(17.6)
 check(t.tea.heat>.9 and not t.tea.heating,"same hot kettle; power loop still works")
 check(not t.tea.kettle_indicator.emission_enabled,"switch does not glow while kettle sits idle")

func begin_coffee()->void:
 await drink()
 check(t.coffee_view and t.tea.coffee.phase=="setup" and not t.coffee_bar.visible,"paid packet starts zoom and setup, with no premature QTE")
 step(.74)
 check(t.coffee_bar.visible and t.coffee_lock.visible and t.tea.coffee.clean.get_surface_count()==1,"pour window only: water and QTE active together")
 check(t.tea.kettle_indicator.emission_enabled,"active kettle molded rocker glows red during the pour")
 check(t.tea.cup.position.x-.033>t.board_world(t.anchors[7]).x+.5*t.BOARD_SCALE,"the mug foot is physically beside the deal, never on a card")

func lock(grade:int)->void:
 seek(grade)
 check(Coffee.grade(t.tea.coffee.needle())==grade,"wanted physical marker zone reached")
 await tap(t.coffee_lock)

func drain()->void:
 var brew:Node3D=t.tea.coffee
 step(Coffee.WET-brew.elapsed+.05)
 check(brew.phase=="drain" and not t.coffee_bar.visible and brew.clean.get_surface_count()==0 and brew.extract.get_surface_count()==1,"separate drainage continues through bag without QTE or kettle stream")
 check(not t.tea.kettle_indicator.emission_enabled,"lamp and water stream turn off during passive drainage")

func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture=a.trim_prefix("capture=")
  if a.begins_with("motion="):motion=a.trim_prefix("motion=")
 var missed:=Coffee.new()
 missed.begin();missed.advance(Coffee.SETUP+.01);missed.advance(Coffee.WET+.01)
 check(missed.spoiled() and missed.finished_pours==0,"not touching the bar before deadline spoils immediately")
 missed.free()
 var timed:=Coffee.new()
 timed.begin();timed.advance(Coffee.SETUP+.25)
 check(is_equal_approx(timed.elapsed,.25) and timed.phase=="pour","timed water and QTE begin after the exact setup boundary")
 check(timed.latch() and timed.locked==2,"exact first hit with unchanged marker speed and grade")
 timed.advance(3.749)
 check(timed.showing_qte() and is_equal_approx(timed.elapsed,3.999),"water and QTE remain together immediately before the full four seconds")
 timed.advance(.012)
 check(timed.phase=="drain" and not timed.showing_qte() and is_equal_approx(timed.elapsed,.011),"four-second pass ends exactly; residual frame time enters drainage")
 check(Coffee.orbit_offset(0.0).is_equal_approx(Coffee.orbit_offset(4.0)) and is_equal_approx(Coffee.orbit_angle(2.0),PI),"a single complete orbit occupies exactly four seconds")
 check(Coffee.orbit_offset(.01).distance_to(Coffee.orbit_offset(0.0))<.00002 and Coffee.orbit_offset(3.99).distance_to(Coffee.orbit_offset(4.0))<.00002,"orbit eases smoothly to and from rest")
 timed.free()
 root.size=Vector2i(1280,575) if not motion.is_empty() else Vector2i(2048,921) if not capture.is_empty() else Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g);await process_frame
 g.money=173
 await tap(g.view.panel.get_node("FrontMenu").actions.Districts)
 await tap(g.view.panel.get_node("OpenTestJobs"))
 await tap(g.view.panel.get_node("GuardShiftLab"))
 var lab:Node=g.view.guard_lab
 t=lab.screen.content
 await warm_wait()
 if not preload("res://tests/guard_context_fixture.gd").checked_in(t):printerr("FAIL check-in fixture");quit(1);return
 t.set_process(false)
 t.night.seconds=213.0
 t._process(.01)
 var brewed:Node3D=t.tea.coffee
 var old_world:World3D=t.viewport.world_3d
 var old_deal:Dictionary=t.state
 var old_time:float=t.night.seconds
 check(lab.screen.test_guard_wallet==50,"test uses isolated fictional wallet")
 await choose_drink()
 check(t.tea.chosen=="coffee","switch to coffee with empty cup")
 await heat()
 check(t.tea_button.text=="Дрип-кофе","prepared coffee consumes stored supplies, never charges twice")
 t.supply_stock.coffee=0
 await drink()
 check(brewed.phase=="idle" and lab.screen.test_guard_wallet==50 and t.tea.cups_left==3,"empty cabinet does not consume money, water or open brew")
 t.supply_stock.coffee=3
 if not motion.is_empty() and DisplayServer.get_name()!="headless":
  await drink()
  check(t.coffee_view and brewed.phase=="setup" and not t.coffee_bar.visible,"clip begins with physical filter placement before water flows")
  await create_timer(.61).timeout
  await motion_capture()
  print("Guard drip movement capture: ",checks-failures,"/",checks)
  g.queue_free();await process_frame
  quit(1 if failures>0 else 0);return
 await begin_coffee()
 await create_timer(.61).timeout
 check(t.viewport.world_3d==old_world and is_same(t.state,old_deal) and t.camera.fov<43. and not t.view_in_motion,"native camera leans onto the actual existing cup in same 3D world")
 step(.37)
 await snap("01-drip-pour")
 await lock(2)
 check(brewed.accurate==1 and brewed.locked==2,"centre hit counts exactly once")
 check(not brewed.latch(),"additional taps cannot duplicate a hit")
 await drain()
 await snap("02-drip-drain")
 step(Coffee.DRAIN-brewed.elapsed+.025)
 await lock(1)
 await drain()
 step(Coffee.DRAIN-brewed.elapsed+.025)
 await lock(1)
 await drain()
 # Power can fail during the passive drain. The already heated water needs no current.
 t.set_guard_power_available(false)
 check(not t.tea.heating and not t.yard.power_available and t.tea.coffee.task_light.light_energy==0.,"blackout darkens actual yard, booth and brew light")
 check(not t.tea.kettle_indicator.emission_enabled,"power loss never leaves a lighted rocker")
 step(0.01)
 step(Coffee.DRAIN-brewed.elapsed+.025)
 check(brewed.phase=="ready" and brewed.finished_pours==3 and brewed.accurate==1 and is_equal_approx(t.tea.amount,1.0),"one exact plus two grey hits brews a full coffee")
 t.set_guard_power_available(true)
 step(.72)
 await snap("03-drip-ready")
 check(lab.screen.test_guard_wallet==50 and g.money==173 and t.supply_stock.coffee==2 and t.tea.cups_left==2 and t.night.seconds>old_time+20.,"one stored packet and one serving; watch kept running")
 await tap(t.coffee_exit)
 check(t.head_look.looking and Context.focus(t,"cup") and t.head_look.primary.text=="Пить кофе","ready cup returns to free look with ordinary cup context")
 t.attention.state.energy=.025
 for i in 3:
  await drink()
  step(3.70)
  if i==0:check(t.attention.state.energy>.34 and t.attention.state.energy<.38,"first coffee sip is already stronger than tea")
 check(t.attention.state.energy>=.999 and t.tea.amount<.05 and brewed.phase=="idle","last sip reaches 100%, then the running clock resumes depletion")
 await begin_coffee()
 await create_timer(.61).timeout
 for _i in 3:
  await lock(1)
  await drain()
  step(Coffee.DRAIN-brewed.elapsed+.025)
 check(brewed.spoiled() and not t.coffee_lock.visible and t.coffee_exit.text=="Вылить в окно","three grey hits spoil: no free coffee and no sip")
 await snap("04-drip-spoiled")
 await tap(t.coffee_exit)
 step(.92)
 await create_timer(.61).timeout
 check(brewed.disposing() and brewed.extract.get_surface_count()==1 and t.tea.cup.position.y>1.3 and t.night.outside,"deliberate disposal lifts cup to real window and pours")
 await snap("05-drip-discard")
 step(1.0)
 check(brewed.phase=="idle" and t.tea.amount==0.0 and t.night.outside and not t.coffee_discard_view,"cup empties and player can look back to desk")
 await create_timer(.62).timeout
 await begin_coffee()
 await lock(-1)
 check(brewed.spoiled() and brewed.finished_pours==0 and t.tea.amount==0.0 and not t.coffee_bar.visible,"full miss spoils immediately; no remaining pours and no drink")
 await tap(t.coffee_exit)
 step(2.)
 await create_timer(.62).timeout
 check(t.tea.cups_left==0 and t.tea.heat==0. and lab.screen.test_guard_wallet==50 and t.supply_stock.coffee==0,"both rejected drinks still consume the stocked packets and complete three-cup kettle")
 await choose_drink()
 await heat()
 await drink()
 step(1.45)
 check(t.tea.served=="tea" and is_equal_approx(t.tea.amount,1.) and lab.screen.test_guard_wallet==50 and t.supply_stock.tea==3,"tea spends one existing packet without any coffee game")
 t.attention.state.energy=.30
 await drink()
 step(3.70)
 check(t.attention.state.energy>.405 and t.attention.state.energy<.435,"tea still gives about 13 percentage points per sip")
 g.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
 await process_frame
 if not capture.is_empty():
  print("Guard drip coffee native: ",checks-failures,"/",checks)
  g.queue_free();await process_frame;await process_frame
  quit(1 if failures>0 else 0);return
 Input.emulate_mouse_from_touch=true
 g.start_level(42,8);g.resume();g.sound.muted=true;g.set_immortal(true)
 g.money=112
 var board:Node=g.work_board
 var post:Dictionary=board.nearest("guard",g.player.position)
 check(not post.is_empty(),"campaign has actual guard workplace")
 if post.is_empty():quit(1);return
 g.player.position=post.approach
 g.level.stream_at(post.approach,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.external_action_age=0.;board.timer=0.
 await physics_frame;await process_frame;await process_frame
 await tap(g.view.hud.pause_button)
 check(g.mode=="paused","campaign HUD pause enters pause: "+g.mode)
 await tap(g.view.panel.get_node_or_null("PauseJobs"))
 check(g.mode=="jobs","pause work link enters jobs: "+g.mode)
 await tap(board.screen.find_child("Vacancy_guard",true,false))
 await tap(button(board.screen,"Пройти на пост"))
 check(board.contract.get("id","")=="guard" and is_instance_valid(board.screen) and board.screen.page=="shift","genuine campaign entrance opens guard shift")
 if not is_instance_valid(board.screen) or board.screen.page!="shift":quit(1);return
 Input.emulate_mouse_from_touch=false
 t=board.screen.content
 await warm_wait()
 if not preload("res://tests/guard_context_fixture.gd").checked_in(t):printerr("FAIL check-in fixture");quit(1);return
 t.set_process(false)
 await choose_drink()
 await heat()
 await begin_coffee()
 check(g.money==112 and board.guard_stock.coffee==0,"campaign brew uses actual stock without charging twice")
 await create_timer(.62).timeout
 await tap(t.coffee_exit)
 check(t.head_look.looking and t.tea.coffee.spoiled() and g.money==112 and board.guard_stock.coffee==0,"leaving for a watch spoils, charges no second time and never pauses view change")
 # Confirm the campaign's paid order and depleted coffee through actual disk save/reload.
 await create_timer(.62).timeout
 var flow=t.supply
 check(Context.focus(t,"phone"),"physical phone context selected")
 await tap(t.head_look.primary)
 await tap(flow.plus.tea)
 await tap(flow.speed)
 await tap(flow.confirm)
 check(g.money==99 and t.night.delivery.phase=="transit","campaign order debits actual wallet")
 var paid:Dictionary=t.night.delivery.duplicate(true)
 board.leave();await process_frame
 var disk:=preload("res://scripts/investigation/save_store.gd").new()
 var slot:="user://guard_supply_persistence_proof.dat"
 check(disk.save_game(g,slot)==OK,"campaign save writes pending order")
 board.guard_stock.coffee=5;g.money=1
 check(disk.load_game(g,slot)==OK,"campaign load from ordinary save store")
 board=g.work_board
 check(g.money==99 and board.guard_stock.coffee==0 and board.contract.get("shift",{}).get("night",{}).get("delivery",{})==paid,"load restores ledger, charge, and exact in-flight goods, never rerolls")
 board.open();await process_frame
 if board.contract.get("id","")=="guard" and is_instance_valid(board.screen) and board.screen.page=="shift":
  check(board.screen.content.tea.coffee.spoiled(),"unfinished serving stays spoiled across disk and table rebuild")
  board.interrupt_shift("Проверка следующей смены")
  board.open();await process_frame
  await tap(board.screen.find_child("Vacancy_guard",true,false))
  await tap(button(board.screen,"Пройти на пост"))
  check(board.contract.get("id","")=="guard" and board.guard_stock.coffee==0 and g.money==99 and board.contract.shift.night.get("delivery",{}).is_empty(),"next real shift keeps remaining stores but expired old delivery cannot duplicate")
 else:check(false,"load reopens active guard shift at its physical site")
 print("Guard drip coffee: ",checks-failures,"/",checks)
 g.queue_free();await process_frame;await process_frame
 quit(1 if failures>0 else 0)
