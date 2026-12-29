extends "res://tests/guard_durak_hand_profile_r25.gd"
# Supplemental matrix: real shift controls and actual weather state projections;
# timing is synchronous CPU dispatch, NOT full animation/frame/present time.
const Fixture=preload("res://tests/guard_context_fixture.gd")
const Weather=preload("res://scripts/jobs/guard_weather.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
func pair(label:String,action:Callable,reset:Callable=Callable())->void:
 for i in 2:
  sample(label+(":first" if i==0 else ":repeat"),action)
  await process_frame
  if reset.is_valid():reset.call()
  await process_frame
func _test()->void:
 root.size=Vector2i(640,360)
 var g:=Game.new();root.add_child(g);await process_frame
 await click(g.view.panel.get_node("FrontMenu").actions.Districts)
 await click(g.view.panel.get_node("OpenTestJobs"))
 seed(1367);await click(g.view.panel.get_node("GuardShiftLab"))
 var board=g.view.guard_lab
 var t:Control=board.screen.content
 while t.has_meta("guard_warming"):await process_frame
 if t.weather.plan.kind!="storm":
  var storm:int=1
  while Weather.forecast(storm).kind!="storm":storm+=1
  board.contract.shift.night=Watch.create_shift(0,storm).night
  board.screen.shift();t=board.screen.content
 while t.has_meta("guard_warming"):await process_frame
 stat("storm_entry");if not Fixture.checked_in(t):printerr("FAIL checkin");quit(2);return
 var w=t.weather
 for point in [["dry",0.0],["rain_wet_splash",float(w.plan.start)+24.],["lightning",float(w.plan.strikes[0])+.01],["thunder",float(w.plan.strikes[0])+Weather.THUNDER_TRAVEL+.15]]:
  await pair(point[0],w.observe.bind(point[1]),w.observe.bind(0.))
 for key in ["water","tea","coffee","food","ammo","phone","door","stocks"]:
  await pair("supply_"+key,t.supply.show_mode.bind(key),t.supply.close)
 var props=t.supply.props
 for key in ["feed","refill","phone_answer","phone_hangup"]:
  await pair("prop_animation_"+key,props.animate_action.bind(key),props.animate_action.bind("close"))
 await pair("breaker_0",t.toggle_guard_breaker.bind("breaker_0"))
 var portals=t.cozy.portals
 for key in portals.targets.keys():
  var outside:=Vector3(10,0,10)
  var reset:=func():
   if portals.tweens.has(key) and is_instance_valid(portals.tweens[key]):portals.tweens[key].custom_step(1.)
  await pair("portal_"+str(key),portals.toggle.bind(key,outside),reset)
 await pair("receipt_presentation",t._show_guard_receipt,t.close_guard_overlay)
 stat("post_actions")
 g.queue_free();await process_frame;await process_frame;quit()
