extends SceneTree
const Game=preload("res://scripts/game.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Yard=preload("res://scripts/jobs/guard_yard.gd")
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
const Cast=preload("res://scripts/jobs/guard_radio_actors.gd")
var checks:=0
var bad:=0
var capture:=""
var audio_capture:=false

func _initialize()->void:_test.call_deferred()

func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL radio: ",what)

func clock_to(n:Dictionary,at:float)->Array[String]:
 Watch.tick(n,at-n.seconds)
 return Radio.step(n)

func setup_wave(wanted:int)->Dictionary:
 var n:=Watch.create(58)
 n.raids=[[32,12,10,0,1,-60,30],[189,13,9,1,1,20,-40],[290,8,7,2,3,100,60],[380,10,8,3,2,-100,-80],[490,12,13,4,0,80,40],[610,16,7,5,4,-40,30]]
 n.radio=Radio.plan(n.seed,n.raids,true)
 n.radio.begin=100.;n.radio.warn_at=80.;n.radio.wanted=wanted
 return n

func _tap(button:Button)->void:
 if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
  check(false,"usable real button "+(String(button.name) if is_instance_valid(button) else "?"));return
 for press:bool in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=button.get_global_rect().get_center();event.pressed=press;event.index=4
  root.push_input(event,true);await process_frame
 await process_frame

func _at(t,at:float)->void:
 while t.night.seconds<at:
  t.attention.state.energy=1.
  t._process(minf(.1,at-float(t.night.seconds)))

func _pic(name:String)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(capture.path_join(name+".png"))==OK,"actual native "+name)

func _public_shift()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1280,575)
 var g:=Game.new();root.add_child(g);await process_frame
 await _tap(g.view.panel.get_node("FrontMenu").actions.Districts)
 await _tap(g.view.panel.get_node("OpenTestJobs"))
 await _tap(g.view.panel.get_node("GuardShiftLab"))
 var t=g.view.guard_lab.screen.content
 var began:=Time.get_ticks_msec()
 while t.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(t):printerr("FAIL check-in fixture");quit(1);return
 t.set_process(false)
 # Verify actual seated player's compact captions and spatial radio voice
 # in the paid shift, before substituting the existing forced wave fixture.
 t.night.chatter=[[100,0,false]]
 t.night.radio={}
 t.night.seconds=100.
 t._radio_events()
 var chatter_voice:AudioStreamPlayer3D=t.supply.props.radio_voice
 check(is_instance_valid(chatter_voice) and chatter_voice.get_parent()==t.supply.props.radio,"ambient audio at physical radio")
 check(t.radio_caption.visible and "койота" in t.radio_caption.text,"ambient question visible in actual UI")
 t.night.seconds=103.2
 t._radio_events()
 check(t.radio_caption.visible and "медведя" in t.radio_caption.text,"ambient reply after three seconds")
 check(t.supply.props.radio_voice==chatter_voice,"one localized transmission per conversation")
 t.night.seconds=108.
 t._radio_events()
 check(not t.radio_caption.visible,"ambient subtitle clears")
 t.night.clear();t.night.merge(setup_wave(5))
 t.night.raids=[]
 t.attention.setup(t.night)
 t.supply_stock.satiety=71.
 if not is_instance_valid(t.radio_cast):
  t.radio_cast=Cast.new();t.radio_cast.setup(t.yard)
 if audio_capture:
  _at(t,79.7)
  t.supply.show_mode("radio")
  for i in 30:await process_frame
  t.set_process(true)
 _at(t,80.01)
 check(t.night.radio.warned and "Thrashers Radio" in t.notice.text,"same real guard shift delivers warning before realistic wave")
 var speaker:AudioStreamPlayer3D=t.supply.props.radio_voice
 check(is_instance_valid(speaker) and speaker.get_parent()==t.supply.props.radio,"dispatch is localized at the actual radio node")
 check(speaker.stream.get_length()>2. and speaker.stream.get_length()<9.,"spoken exchange fits within the existing warning lead")
 check(t.supply.props.radio_lamp.emission_enabled,"LED on during transmission")
 t._radio_events()
 check(t.supply.props.radio_voice==speaker,"no duplicate player on subsequent simulation tick")
 if audio_capture:
  var clip_frames:=ceili((speaker.stream.get_length()+.2)*12.)
  for i in clip_frames:await process_frame
  check(not speaker.playing and not t.supply.props.radio_lamp.emission_enabled,"voice and LED return to idle after the recorded transmission")
  t.set_process(false)
 await _pic("radio-warning")
 # Global command is now intentionally available even from the card desk.
 _at(t,100.75)
 check(not t.night.outside and t.night.radio.actors.size()==5 and t.radio_cast.active_nodes.size()==5,"actual tech-menu viewport has five separate moving bodies")
 await _pic("five-simultaneous-thieves")
 await _tap(t.dogs_button)
 check(t.night.radio.dog_used and t.night.dogs>0.,"real command deploys Zhuchka within concurrent encounter")
 var scared:=0
 for a:Dictionary in t.night.radio.actors:
  if a.watch.last=="dogs":scared+=1
 check(scared==2 and t.night.radio.actors.size()==5,"two chased while remaining three stay active")
 _at(t,127.)
 check(t.night.radio.done and t.night.lost==3 and Watch.valid(t.night),"other three independently escape, payroll remains valid")
 _at(t,137.)
 check(t.radio_cast.active_nodes.is_empty() and t.cozy.dog.is_processing() and not t.cozy.dog.has_meta("yard_driver") and not t.supply.props.dog_door_open,"finished wave releases real rig and shuts its separate door lease")
 g.queue_free();await process_frame

func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture=a.trim_prefix("capture=")
  if a=="radio-audio-capture":audio_capture=true
 var variant_counts:Dictionary={}
 var previous:int=-1
 for seed_value in 2048:
  var picked:=Props.pick_radio(seed_value,100.0,previous)
  check(picked>=0 and picked<Props.RADIO_DISPATCH.size() and picked!=previous,"radio selection has no immediate repetition")
  variant_counts[picked]=int(variant_counts.get(picked,0))+1
  previous=picked
 check(variant_counts.size()==3,"all three approved mission recordings play")
 for clip:AudioStream in Props.RADIO_DISPATCH:
  check(clip.get_length()>2. and clip.get_length()<9.,"each approved recording fits the warning window")
 var counts:Dictionary={}
 for seed_value in 2048:
  var n:=Watch.create(seed_value)
  var r:=Radio.plan(seed_value,n.raids)
  if r.is_empty():continue
  counts[r.wanted]=int(counts.get(r.wanted,0))+1
  check(Radio.valid(r,0.) and r.begin-r.warn_at>=16. and r.begin-r.warn_at<=28.,"valid radio job and warning lead")
  for row:Array in n.raids:
   check(r.begin>=float(row[0]+row[1]+row[2])+Watch.LENGTH.escaped+4.0 or r.begin+Radio.WINDOW+4.<float(row[0]),"no solo overlaps the reserved wave")
 check(counts.size()==4 and counts.values().reduce(func(a,b):return a+b,0)>300,"all four sizes occur rarely")
 var n:=setup_wave(5)
 check(clock_to(n,79.99).is_empty(),"old radio remains quiet ahead of intended time")
 check(clock_to(n,80.)==["radio"],"real warning boundary, exactly one call")
 n=bytes_to_var(var_to_bytes(n))
 check(Radio.valid(n.radio,n.seconds) and clock_to(n,99.99).is_empty(),"reloading warning does not replay chirp or reroll batch")
 check(clock_to(n,100.)==["wave"] and Radio.active(n) and n.radio.actors.size()==5,"five simultaneous arrivals")
 var bags:Dictionary={}
 for actor:Dictionary in n.radio.actors:
  bags[actor.bag]=true
  check(actor.watch.stage=="approach" and actor.watch.started==100.,"independent actor states all active on same start frame")
 check(bags.size()==5 and not bags.has(0),"every active visitor has unique live sack after prior solo loss")
 var y:=Yard.new();root.add_child(y);y.setup(false)
 var view:=Cast.new();view.setup(y);view.sync(n,0.)
 for i:int in 5:check(is_instance_valid(view.body(i)) and view.body(i).visible,"actual skinned visitor visible simultaneously")
 n.outside=true
 clock_to(n,105.6);view.sync(n,.1)
 var victim:Dictionary={}
 for actor:Dictionary in n.radio.actors:
  if Radio.armed(n,actor):victim=actor;break
 if victim.is_empty():
  clock_to(n,111.6);view.sync(n,.1)
  for actor:Dictionary in n.radio.actors:
   if Radio.armed(n,actor):victim=actor;break
 check(not victim.is_empty(),"ready physical target exists")
 if not victim.is_empty():
  check(Radio.shoot(n,victim,false) and victim.watch.has("sprint_at"),"miss affects selected actor and keeps aimable sprint alive")
  check(not Radio.shoot(n,victim,true),"reload applies between attempts")
  var at:=float(n.seconds)+Watch.RELOAD_S+.01
  if at<float(victim.watch.sprint_end):
   clock_to(n,at)
   check(Radio.shoot(n,victim,true) and victim.watch.last=="salt_hit","second hit removes only the target's threat")
 var stock:=Stock.fresh();stock.satiety=100.
 var dogs:=Radio.send_dog(n,stock,true)
 check(dogs==3 and stock.satiety<90. and n.dogs>0. and not Radio.dog_eligible(n),"healthy dog interrupts three actors once and consumes hunger/cooldown")
 check(clock_to(n,130.).has("end") and Radio.valid(n.radio,n.seconds) and Watch.valid(n),"short wave ends into valid ordinary watch")
 check(n.lost<=Watch.LOT and n.lost==Watch.LOT-Watch.spares(n).size(),"bag identities match physical count")
 for i:int in range(131,int(Watch.DURATION),3):clock_to(n,float(i))
 clock_to(n,Watch.DURATION)
 check(n.finished and Watch.valid(n,true) and n.lost<=Watch.LOT,"later ordinary raids don't mint extra sacks or invalidate payroll")
 n=setup_wave(3);clock_to(n,100.);stock=Stock.fresh();stock.satiety=79.999
 check(Radio.dog_step(n,stock)==0,"wave dog waits below 80%")
 stock.satiety=80.
 check(Radio.dog_step(n,stock)>0 and n.dogs>0.,"wave dog automatically intercepts at exactly 80%")
 n=setup_wave(3);clock_to(n,100.);stock=Stock.fresh();stock.satiety=62.
 check(Radio.dog_step(n,stock)==0 and Radio.send_dog(n,stock,false)==0,"hungry command dog never leaves on its own")
 n.outside=true
 check(Radio.send_dog(n,stock,false)==2,"command dog deters two actors")
 n=setup_wave(2);clock_to(n,100.);n.outside=true;stock.satiety=19.99
 check(Radio.send_dog(n,stock,false)==0,"hungry dog refuses the wave too")
 y.queue_free();await process_frame
 await _public_shift()
 print("GUARD RADIO: %d/%d; group counts %s"%[checks-bad,checks,counts])
 quit(int(bad>0))
