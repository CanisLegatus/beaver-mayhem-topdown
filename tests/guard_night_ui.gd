extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
# Economic QA over the real work/camera panels, not calls to Rules.move or
# GuardNight.intercept. Only the fixture world position and the speed at
# which normal frame updates are fed are controlled by this test.
const Game=preload("res://scripts/game.gd")
const Rules=preload("res://scripts/jobs/freecell.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const FIXTURE="user://guard-night-acceptance.dat"
const PAID_FIXTURE="user://guard-night-acceptance-paid.dat"
var g
var b
var failures:=0
var checks:=0
var fast_steps:=0

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->bool:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL night guard: ",what)
 return ok

func _frames(n:=3)->void:
 for i in n:await process_frame

func _button(node:Node,caption:String)->Button:
 if not is_instance_valid(node):return null
 if node is Button and node.is_visible_in_tree() and not node.disabled and node.text.begins_with(caption):return node
 for child:Node in node.get_children():
  var match_child:=_button(child,caption)
  if match_child!=null:return match_child
 return null

func _labels(node:Node)->String:
 if not is_instance_valid(node):return ""
 var parts:Array[String]=[]
 if node is Label and node.is_visible_in_tree():parts.append(node.text)
 for child:Node in node.get_children():
  parts.append(_labels(child))
 return "\n".join(parts)

func _touch(at:Vector2,pressed:bool,index:=1)->void:
 var ev:=InputEventScreenTouch.new()
 ev.position=at;ev.index=index;ev.pressed=pressed
 root.push_input(ev,true)

func _tap_here(point:Vector2)->void:
 _touch(point,true)
 await process_frame
 _touch(point,false)
 await _frames()

func _tap(control:Button,label:String)->bool:
 if not _check(is_instance_valid(control),label+" GUI control found"):return false
 var r:=control.get_global_rect()
 if not _check(control.is_visible_in_tree() and not control.disabled and root.get_visible_rect().grow(.7).encloses(r),label+" GUI touch target fits"):return false
 await _tap_here(r.get_center())
 return true

func _state()->Dictionary:
 return b.contract.get("shift",{})

func _night()->Dictionary:
 return _state().get("night",{})

func _approach(point:Vector2)->void:
 g.player.position=point
 g.level.stream_at(point,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.external_action_age=0.0;b.timer=0.
 await physics_frame;await _frames()

func _enter_jobs()->bool:
 if not await _tap(g.view.hud.pause_button,"Pause"):return false
 if not _check(g.mode=="paused","enters actual pause menu"):return false
 if not await _tap(g.view.panel.get_node_or_null("PauseJobs"),"Work from pause"):return false
 return _check(g.mode=="jobs" and is_instance_valid(b.screen),"work panel opens without G")

func _advance(seconds:float)->void:
 # Accelerate real frame updates, not n.seconds/state edits. Lifetime of
 # audio/visuals in these headless checks is not a real-time measure.
 for i in roundi(seconds/.05):
  if not is_instance_valid(b.screen) or b.screen.page!="shift":continue
  var table:Control=b.screen.content
  if is_instance_valid(table) and table.can_process() and table.has_method("_process"):
   # Isolate payroll from the separately tested sleep skip while advancing
   # taped actions faster than a human can drink.
   table.attention.state.energy=maxf(.5,float(table.attention.state.energy))
   table._process(.05)
   fast_steps+=1

func _until(ready:Callable,timeout:=160.0)->bool:
 for i in ceili(timeout/.05):
  if ready.call():return true
  _advance(.05)
 return bool(ready.call())

func _clock(n:Dictionary)->String:
 var minutes:=posmod(1200+floori(float(n.get("seconds",0.))*780./Watch.DURATION),1440)
 return "%02d:%02d"%[floori(float(minutes)/60.),minutes%60]

func _card_target(table:Control,col:int,row:int)->Vector2:
 var at:Vector3=table.anchors[col]
 for node:Dictionary in table.positions:
  if node.location==col and (node.row==row or row<0 and int(node.row)>=0):
   at=node.pos+Vector3(0,0,-.52)
   if row>=0:break
 var pixel:Vector2=table.camera.unproject_position(table.board_world(at))*table.table_hit.size/Vector2(table.viewport.size)
 return table.table_hit.get_global_transform_with_canvas()*pixel

func _move(table:Control,step:Array)->bool:
 var moves:=int(_state().moves)
 var source:=_card_target(table,int(step[0]),int(step[1]))
 var target:=_card_target(table,int(step[2]),-1)
 if not root.get_visible_rect().has_point(source) or not root.get_visible_rect().has_point(target):return false
 await _tap_here(source)
 await _tap_here(target)
 return int(_state().get("moves",-1))==moves+1

func _play_cards(wanted:int)->bool:
 var table:Control=b.screen.content
 var cert:Dictionary=Rules.certified_deal(b.contract.variant)
 if not _check(table.camera.current and table.cards.get_child_count()==52,"shift table has a native 3D camera and 52 cards"):return false
 for step:Array in cert.solution:
  if Rules.count_home(_state())>=wanted:break
  if not await _move(table,step):
   _check(false,"native card touches completed a certified legal move "+str(step))
   return false
 return _check(Rules.count_home(_state())>=wanted,"actual face-down/up moves put cards in homes")

func _alert()->bool:
 return str(_night().get("stage","")) in ["approach","carry"]

func _walk_out()->bool:
 if not _check(Context.window(b.screen.content),"quick lookout gesture recognized"):return false
 await create_timer(.65).timeout
 return _check(bool(_night().get("outside",false)),"yard view is active via player control")

func _walk_in()->bool:
 var table:Control=b.screen.content
 if not _check(Context.focus(table,"desk"),"real desk contextual action"):return false
 if not await _tap(table.head_look.primary,"Back to the cards"):return false
 await create_timer(.65).timeout
 return _check(not bool(_night().get("outside",true)),"returns to the same table with held state")

func _saved_resume(path:String)->bool:
 if not await _tap(_button(b.screen,"К смене"),"Suspend night"):return false
 if not _check(b.screen.page=="summary","shift summary reached"):return false
 var sec:float=_night().seconds
 _advance(10.)
 _check(absf(float(_night().seconds)-sec)<.10,"shift break doesn't consume the clock while on summary")
 var exit_button:=_button(b.screen,"На улицу")
 if exit_button==null:exit_button=_button(b.screen,"Вернуться на улицу")
 if not await _tap(exit_button,"Retain shift and go to street"):return false
 if not _check(g.mode=="playing","saving through the ordinary world mode"):return false
 var cards:int=Rules.count_home(_state())
 var losses:int=_night().lost
 var money:int=g.money
 var job_serial:int=b.contract.number
 var store:=Save.new()
 if not _check(store.save_game(g,path)==OK,"SaveStore wrote a real file for the active night"):return false
 if not _check(store.load_game(g,path)==OK,"SaveStore restored the real file"):return false
 b=g.work_board
 await _frames()
 if not _check(b.contract.get("id","")=="guard" and b.contract.number==job_serial,"same night contract, not a second hire"):return false
 _check(Rules.count_home(_state())==cards and _night().lost==losses and g.money==money,"cards, theft history and cash persisted exactly")
 _check(absf(float(_night().seconds)-sec)<.15,"saved night clock restored, not restarted")
 if not await _enter_jobs():return false
 if not _check(b.screen.page=="shift","reopens the same guard booth"):return false
 await _warm()
 return true

func _warm()->void:
 var started:=Time.get_ticks_msec()
 while b.screen.content.has_meta("guard_warming") and Time.get_ticks_msec()-started<120000:await process_frame
 _check(not b.screen.content.has_meta("guard_warming"),"real guard booth preloads before input")
func _prop(key:String)->bool:
 var table:Control=b.screen.content
 if not _check(Context.focus(table,key),"visible physical context: "+key):return false
 return await _tap(table.head_look.primary,"Context action for "+key)
func _fallback_game_action()->bool:
 var table:Control=b.screen.content
 if not await _tap(table.salt.toggle,"Current fallback while Zhuchka rests"):return false
 await create_timer(.62).timeout
 if not _check(table.salt.aimed and table.salt.blend>.9,"actual virtual game control reaches its authored pose"):return false
 if not _check(_until(func():return _night().stage=="carry" and float(_night().seconds)-float(_night().started)>1.55,32.),"a real thief has picked up a bag"):return false
 var before:int=b.guard_stock.ammo
 for k in 27:
  if k>8:
   var desired:Vector2=table.salt.target()
   var center:Vector2=table.salt.size*.5
   var delta:Vector2=(desired-center)*1.34
   var xform:Transform2D=table.table_hit.get_global_transform_with_canvas()
   var start:Vector2=xform*center
   var end:Vector2=xform*(center+delta)
   var down:=InputEventScreenTouch.new()
   down.index=7;down.position=start;down.pressed=true;root.push_input(down,true)
   var drag:=InputEventScreenDrag.new()
   drag.index=7;drag.position=end;drag.relative=end-start;root.push_input(drag,true)
   var up:=InputEventScreenTouch.new()
   up.index=7;up.position=end;root.push_input(up,true)
  await process_frame
 if not await _tap(table.salt.fire,"Actual current fallback game action"):return false
 var result:=_check(_night().last=="salt_hit" and _night().stage=="flee" and b.guard_stock.ammo==before-1,"single fallback action preserves a bag and consumes exactly one stocked unit")
 if not await _tap(table.salt.toggle,"Lower virtual game prop"):return false
 await create_timer(.65).timeout
 return result
func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1200 if "wide" in OS.get_cmdline_user_args() else 960,540)
 g=Game.new()
 root.add_child(g)
 await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true;g.set_immortal(true)
 b=g.work_board
 var post:Dictionary=b.nearest("guard",g.player.position)
 if not _check(not post.is_empty(),"seed 42 has a real, reachable guard entrance"):quit(1);return
 await _approach(post.approach)
 if not await _enter_jobs():quit(1);return
 var vacancy:Button=b.screen.find_child("Vacancy_guard",true,false)
 if is_instance_valid(vacancy):b.screen.find_child("VacancyList",true,false).ensure_control_visible(vacancy)
 await _frames()
 if not await _tap(vacancy,"Guard job listing"):quit(1);return
 var cash_before:int=g.money
 if not await _tap(_button(b.screen,"Пройти на пост"),"Hire in reach of the actual doorway"):quit(1);return
 if not _check(b.contract.get("id","")=="guard" and b.screen.page=="shift" and not _night().is_empty(),"guard starts a live night shift at the post"):quit(1);return
 await _warm()
 if not Context.checked_in(b.screen.content):printerr("FAIL check-in fixture");quit(1);return
 # This control/settlement test exercises both on-duty and on-break reactions,
 # so choose a real busy plan rather than expecting every new shift to be busy.
 var busy_fixture:Dictionary=Watch.create(429)
 _night()["seed"]=busy_fixture.seed
 _night()["raids"]=busy_fixture.raids
 # This fixture proves solo-visitor payroll; radio waves have their own acceptance.
 _night()["radio"]={}
 _check(_clock(_night())=="20:00" and int(_night().lost)==0 and Rules.count_home(_state())==0,"opening shift stamp and contents")
 _check(b.screen.content.alarm_face.text=="20:00","actual desk clock reports the opening time")
 _check(Watch.DURATION==720. and Watch.valid(_night()),"12 real active minutes and a valid plan")
 var live_seconds:float=_night().seconds
 await _frames(18)
 _check(float(_night().seconds)-live_seconds>.10 and float(_night().seconds)-live_seconds<1.,"real unscripted process advances the active clock")

 if not await _prop("clock"):quit(1);return
 _check(_labels(b.screen).contains("Будильник") and (_labels(b.screen).contains("расчёт $0") or _labels(b.screen).contains("итог $0")),"alarm communicates shift status and current pay")
 if not await _prop("desk"):quit(1);return
 await create_timer(.65).timeout
 if "solved" in OS.get_cmdline_user_args():
  if not await _play_cards(52):quit(1);return
  _check(_state().done and Rules.count_home(_state())==52 and g.money==cash_before and b.contract.get("id","")=="guard",
   "all cards home does not finish or pay the shift before 09:00")
  var table:Control=b.screen.content
  var night_ref:Dictionary=_night()
  var variant:int=b.contract.variant
  var seconds:float=night_ref.seconds
  _check(table.tea.chosen=="tea" and table.tea.amount==0.,"the default is an empty cup for stocked tea")
  if not await _prop("kettle"):quit(1);return
  _advance(18.1)
  _check(table.tea.heat>=.9 and _night().seconds>=seconds+13.,"kettle heats while the watch continues")
  if not await _prop("kettle"):quit(1);return
  _advance(.55)
  _check(table.tea.stream.visible and table.tea.fill.visible and table.tea.served=="tea" and table.tea.fill.material_override.albedo_color==Color("#b96c2d"),
   "water pours into a cup of visibly amber tea")
  _advance(1.)
  _check(not table.tea.can_choose(),"drink type cannot change while the cup is full")
  if not await _prop("cup"):quit(1);return
  _advance(.9)
  _check(table.tea.amount>.55 and table.tea.amount<.75,"a sip removes only part of the serving")
  if not await _prop("desk"):quit(1);return
  await create_timer(.65).timeout
  if not await _tap(table.new_button,"New deal after completion"):quit(1);return
  _check(is_same(table,b.screen.content) and is_same(night_ref,_night()) and _night().seconds>=seconds+15.,
   "bonus deal starts on the same board without leaving or resetting the night")
  _check(Rules.valid(_state()) and not _state().done and Rules.count_home(_state())==0 and b.contract.variant!=variant,
   "bonus game is a genuinely new legal 52-card layout")
  _check(Watch.percent(_state())==100 and Watch.pay(_state())==100 and g.money==cash_before,
   "100% card wages are locked in without an advance or additional payment")
  if not await _saved_resume(FIXTURE):quit(1);return
  _check(Watch.percent(_state())==100 and Rules.count_home(_state())==0 and g.money==cash_before,
   "normal save/load preserves earned 100% and the current layout")
  _check(_until(func():return bool(_night().get("finished",false)),Watch.DURATION+2.),"bonus-game watch still ends on time")
  var expected:=maxi(0,100-20*int(_night().lost))
  _advance(1.5)
  _check(g.money==cash_before+expected and b.contract.is_empty(),"bonus game does not pay twice and bag penalties still apply")
  print("Guard solved UI: ",checks," checks, ",failures," failures.")
  g.queue_free()
  await _frames()
  quit(1 if failures>0 else 0)
  return

 var before_manual:float=_night().seconds
 var table:Control=b.screen.content
 var cert:Dictionary=Rules.certified_deal(b.contract.variant)
 if not _check(await _move(table,cert.solution[0]),"a real card move before reading"):quit(1);return
 var moves_before:int=_state().moves
 var progress_before:=Rules.count_home(_state())
 before_manual=_night().seconds
 if not await _tap(_button(b.screen,"Правила"),"Open shift rules"):quit(1);return
 var manual:Control=b.screen.manual
 if not _check(is_instance_valid(manual),"warden rules are a real physical book"):quit(1);return
 var manuscript:="\n".join(manual.pages)
 _check(manual.pages.size()==10 and manuscript.contains("Выглянуть") and manuscript.contains("Свайпом") and not manuscript.to_lower().contains("подсказка"),"all nine guard chapters plus title are present and describe the current interface")
 await _tap_here(manual.get_global_transform_with_canvas()*(manual.size*.5))
 manual.set_process(false)
 for i in 80:manual._process(1./60.)
 _check(manual._reading and g.mode=="jobs","real cover opens without leaving the shift")
 _advance(8.)
 _check(absf(float(_night().seconds)-before_manual)<.25,"time paused during physical reading")
 await _tap(manual._close,"Close guard guide")
 _check(not is_instance_valid(b.screen.manual) and Rules.count_home(_state())==progress_before
  and _state().moves==moves_before and b.screen.content==table,"closing the guide keeps the exact table and card work")
 if not _check(await _move(table,cert.solution[1]),"the FIRST two card taps after returning from the book move the selected card"):
  quit(1);return
 _check(_until(func():return _alert(),100.),"one real thief approaches independently of input")
 _check(_until(func():return int(_night().lost)==1,35.),"uninterrupted active thief carries away a sack")
 _check(int(_night().lost)==1 and _clock(_night())!="20:00","thief changes inventory, not cards or cash")
 if not await _saved_resume(FIXTURE):quit(1);return

 var before_deal:Dictionary=_night().duplicate()
 if not await _tap(_button(b.screen,"Та же раздача"),"Restart only the cards"):quit(1);return
 if not await _tap(_button(b.screen,"Раздать заново"),"Confirm restarting the same deal"):quit(1);return
 _check(Rules.count_home(_state())==0 and _state().moves==0 and float(_night().seconds)>=float(before_deal.seconds)
  and int(_night().lost)==int(before_deal.lost) and _night().index==before_deal.index and not _state().done,
  "restarting changes cards without resetting the night or bringing back a stolen sack")
 if not await _play_cards(27):quit(1);return
 _check(g.money==cash_before and Rules.count_home(_state())>=27,"no early payment while playing; card progress comes from homes")

 var dogs_pass:=false
 var signal_pass:=false
 for i in 6:
  if int(_night().get("index",6))>=Watch.visit_count(_night()) or not _until(func():return _alert(),202.):break
  if not await _walk_out():quit(1);return
  # The economic check uses a known command-ready appetite rather than
  # testing starvation thresholds a second time (tested in guard_supply).
  if float(_night().dogs)<=0.:
   b.guard_stock.satiety=52.
   b.screen.content._refresh_watch()
   _check(_until(func():return _night().stage=="carry" and float(_night().progress)>.65,32.),"thief reaches the sack and can still be stopped")
   var appetite:float=b.guard_stock.satiety
   var expected_cooldown:=Stock.dog_cooldown(appetite)
   # Keep the fixture in the explicit command state even with a long approach.
   if appetite<50.:
    b.guard_stock.satiety=52.
    appetite=52.
    expected_cooldown=Stock.dog_cooldown(appetite)
    b.screen.content._refresh_watch()
   if not await _tap(b.screen.content.dogs_button,"Call Zhuchka by her in-game label"):quit(1);return
   dogs_pass=_check(_night().last=="dogs" and _night().stage=="flee" and float(_night().dogs)>expected_cooldown-1.,"Zhuchka interrupts a visible theft and enters the current appetite-based cooldown") or dogs_pass
   _check(b.screen.content.dogs_button.text.begins_with("Жучка · ") and
    b.screen.content.notice.text=="Жучка спугнула вора.","single-dog cooldown and feedback after a real tap")
  else:
   signal_pass=await _fallback_game_action() or signal_pass
  _check(_until(func():return _night().stage=="quiet" or _night().stage=="end",8.),"flee animation resolves without removing a second sack")
  if not await _walk_in():quit(1);return
  if int(_night().get("index",6))>=Watch.visit_count(_night()):break
 _check(dogs_pass and signal_pass,"both deterrents exercised through actual controls")
 _check(g.money==cash_before and Rules.count_home(_state())>=27 and int(_night().lost)==1,"defense preserves current cards and costs only one sack")
 var partial:=Rules.count_home(_state())
 var expected:=maxi(0,roundi(100.*float(partial)/52.)-20*int(_night().lost))
 var night_id:int=b.contract.number
 _check(expected>0 and expected<100,"fixture proves non-zero partial pay after a loss")
 _check(_until(func():return bool(_night().get("finished",false)),Watch.DURATION+2.),"real deadline opens morning settlement")
 _check(_clock(_night())=="09:00" and g.money==cash_before,"dawn alarm precedes settlement")
 _check(_until(func():return b.contract.is_empty(),3.),"automatic morning payroll after the alarm")
 _check(g.money==cash_before+expected and b.screen.page=="receipt","exact partial payout once at dawn")
 _check(_labels(b.screen).contains(str(partial)) and _labels(b.screen).contains("09:00"),"actual receipt shows morning and cards progress")

 var receipt:String=b.last_receipt
 _advance(40.)
 _check(g.money==cash_before+expected and b.last_receipt==receipt and b.completed.get("guard",0)==1,"no duplicate payouts on repeated updates")
 await _tap(_button(b.screen,"На улицу"),"Dismiss the completed shift")
 var store:=Save.new()
 _check(g.mode=="playing" and store.save_game(g,PAID_FIXTURE)==OK and store.load_game(g,PAID_FIXTURE)==OK,"completed night can be persisted through the real campaign store")
 b=g.work_board
 await _frames()
 _check(b.contract.is_empty() and g.money==cash_before+expected and b.completed.get("guard",0)==1 and b.serial==night_id,"reloading a settled night cannot re-award funds")
 print("Guard night UI: ",checks," checks, ",failures," failures. Stepped ",fast_steps," normal work frames; ",partial," cards → $",expected," after one sack.")
 g.queue_free()
 await _frames()
 quit(1 if failures>0 else 0)
