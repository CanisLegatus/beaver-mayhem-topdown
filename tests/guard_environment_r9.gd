extends "res://tests/guard_free_look.gd"
## Uses the actual job-test entry, authored stage, guard sky, materials and
## acoustic players. A fixed camera and clock samples are visual fixtures.
const Sound=preload("res://scripts/jobs/guard_sound.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Lights=preload("res://scripts/jobs/guard_neighborhood_lights.gd")
const Weather=preload("res://scripts/jobs/guard_weather.gd")

func at_minutes(minutes:float)->float:
 return Watch.active_seconds_at_minutes(minutes,Watch.duration(table.night),int(table.night.get("clock_profile",0)))

func sample(minutes:float,photo:String="")->void:
 var seconds:=at_minutes(minutes)
 table.night.seconds=seconds
 table.yard.observe(table.night,0.)
 table.weather.observe(seconds)
 table._refresh_environment()
 table.sky.apply_cloud_cover(0.,0.,0.,14.)
 table._apply_sky_exposure(table.yard.darkness(seconds),0.,0.,false)
 table.sky.refresh_clouds_now()
 table.camera.fov=65.
 table.camera.look_at_from_position(Vector3(4.6,1.57,-16.3),Vector3(-1.6,3.8,-28.6))
 var site:Node3D=table.head_look.walk.site
 site.sync_district_visibility()
 site.window_lights.observe(minutes/780.,1.-table.yard.darkness(seconds))
 if not photo.is_empty():
  await process_frame
  await frame(photo)
 print("GUARD ENV clock=",Watch.clock(table.night)," sun_deg=",table.sky.solar_elevation," stage_dark=",table.yard.darkness(seconds)," native=",table.viewport.size)

func _test()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):pictures=arg.trim_prefix("capture=")
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 g.sound.muted=false;g.sound.music_muted=true
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 print("GUARD ENV reached real shift")
 # Software-render QA only: rendering the existing warm queue at thumbnail
 # size avoids llvmpipe spending minutes presenting unseen loading frames.
 # The production viewport size is restored before any full native capture.
 var frame_size:Vector2i=table.viewport.size
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:
  if not pictures.is_empty():table.viewport.size=Vector2i(144,81)
  await process_frame
 if not pictures.is_empty():table.viewport.size=frame_size
 check(not table.has_meta("guard_warming"),"real guard warmup completes")
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(2);return
 table.set_process(false)
 table.head_look.set_process(false)
 table.head_look.walk.set_physics_process(false)
 table.weather.plan={"kind":"clear","start":0.0,"end":0.0,"strikes":[]}
 var houses:Array[Node3D]=table.yard.residential_blocks
 check(houses.size()==2,"actual large and small tenement present")
 for house:Node3D in houses:
  var bounds:MeshInstance3D=house.find_children("*","MeshInstance3D",true,false).front()
  var world_bounds:AABB=bounds.global_transform*bounds.get_aabb()
  check(world_bounds.end.z<table.yard.ROAD_NORTH_EDGE-.75,"world geometry clears both asphalt lanes and sidewalk")
  var panes:MultiMeshInstance3D=house.get_node("OccupiedWindowPanes")
  check(panes.multimesh.instance_count==36 and panes.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"authored 36 independent facade apertures share one batch")
 var site:Node3D=table.head_look.walk.site
 check(site.window_lights.materials.size()>=5 and site.window_lights.windows.size()>60,"distant glazing has connected pane schedules without new light nodes")
 var windows:Array[Color]=table.yard.residential_windows.windows
 var totals:Array[int]=[]
 for minutes:float in [0.,145.,280.,345.,460.,650.]:
  var count:=0
  for w:Color in windows:
   if Lights.is_occupied(w,minutes):count+=1
  totals.append(count)
 print("GUARD ENV active houses ",totals)
 check(totals[0]==0 and totals[1]>40 and totals[2]<totals[1] and totals[3]<totals[2] and totals[4]<totals[3] and totals[5]==0,"starts dim, partial evening occupancy, fades into night without synchronizing")
 var wakeups:=0
 for w:Color in windows+site.window_lights.windows:
  if w.a<.972:continue
  var waking:=335.+145.*w.b
  if not Lights.is_occupied(w,waking-3.) and Lights.is_occupied(w,waking+5.) and not Lights.is_occupied(w,waking+17.):wakeups+=1
 check(wakeups>0,"rare independent overnight light returns")
 await sample(0.,"01-summer-shift-arrival")
 check(Watch.clock(table.night)=="20:00" and table.sky.solar_elevation>7. and table.yard.darkness(0.)==0.,"20:00 clear summer sun is above horizon")
 await sample(90.)
 check(Watch.clock(table.night)=="21:30" and table.sky.solar_elevation<-.8 and table.yard.darkness(table.night.seconds)<1.,"same civil minutes drive dimmer twilight")
 await sample(145.,"02-residents-evening")
 await sample(345.,"03-residents-asleep")
 check(table.sky.solar_elevation< -8. and table.yard.darkness(table.night.seconds)>.99,"deep night lit naturally, physical summer twilight floor retained")
 await sample(540.,"04-after-sunrise")
 check(Watch.clock(table.night)=="05:00" and table.sky.solar_elevation>7.,"real dawn on same in-game clock")
 var profile:int=int(table.night.get("clock_profile",0))
 check(profile==Watch.CLOCK_PROFILE,"ordinary paid guard uses night-weighted clock")
 var first_light:=Watch.active_seconds_at_minutes(480.,Watch.duration(table.night),profile)
 check(first_light>=.89*Watch.duration(table.night) and first_light<=.91*Watch.duration(table.night),"summer sunrise occurs near final 10 percent, civil clock agrees")
 for phase:float in [0.,.10,.18,.50,.78,.90,1.]:
  var active_seconds:float=phase*Watch.duration(table.night)
  var civil_minutes:float=Watch.civil_fraction(active_seconds,Watch.duration(table.night),profile)*Watch.SHIFT_MINUTES
  check(absf(Watch.active_seconds_at_minutes(civil_minutes,Watch.duration(table.night),profile)-active_seconds)<.001,"civil to active inverse")
 check(is_equal_approx(Watch.civil_fraction(480.,960.,0),.5),"quarry and legacy clock remain linear")
 var attention=preload("res://scripts/jobs/guard_attention.gd").new()
 attention.setup(Watch.create(1))
 var first_yawn:=-1.
 for i in range(1,1405):
  attention.advance(.25)
  if attention.take_yawn() and first_yawn<0.:first_yawn=i*.25
  if attention.sleeping():
   check(absf(i*.25-350.)<.30,"unassisted sleep at 5:50")
   break
 check(absf(first_yawn-238.)<.30 and attention.sleeping(),"slightly faster fatigue, first yawn near 3:58")
 var duration:=Watch.duration(table.night)
 check(Sound.phase_mix(0.,duration,0.,12,int(table.night.get("clock_profile",0))).x<.001,"no cricket bed at well-lit 20:00")
 check(Sound.phase_mix(at_minutes(62.),duration,0.,12,int(table.night.get("clock_profile",0))).x>.4,"real insect bed fades in near warm sunset")
 check(Sound.phase_mix(at_minutes(62.),duration,.8,12,int(table.night.get("clock_profile",0))).x<.001,"cold hard rain does not play insect bed")
 check(Sound.phase_mix(at_minutes(242.),duration,0.,12,int(table.night.get("clock_profile",0))).x<.001,"insect loop does not persist in cold deepest night")
 check(Sound.phase_mix(at_minutes(540.),duration,0.,12,int(table.night.get("clock_profile",0))).z>.4,"real birds at dawn")
 var seen_rain_late:=false
 for seed_value:int in 100:
  var classic:=Weather.forecast(seed_value,720.)
  var extended:=Weather.forecast(seed_value,960.)
  check(classic.kind==extended.kind and absf(extended.end-classic.end*4./3.)<.003,"forecast duration scales, seeded type unchanged")
  seen_rain_late=seen_rain_late or extended.end>699.
 check(seen_rain_late,"rain is not artificially confined to old first 12 minutes")
 var sound:Node=table.sound
 print("GUARD AUDIO mode=",g.mode," table_can=",table.can_process()," focused=",sound.focused," muted=",g.sound.muted," receipt=",table.receipt_sent," is_visible=",table.is_visible_in_tree()," page=",table.get_parent().page," paused=",paused," listen=",table.viewport.audio_listener_enable_3d)
 check(sound._available() and table.viewport.audio_listener_enable_3d,"physical 3D audio uses actual camera listener")
 check(sound.player_whistle.stream.get_length()>.9 and sound.checkout_voice.stream.get_length()>4.5 and sound.checkout_bell.stream.get_length()>3.8,"real recorded streams loaded")
 # Trigger the actual guard action (valid manual call) at the active shift.
 table.night.stage="quiet";table.night.dogs=0.;table.supply_stock.satiety=70.
 table._intercept("dogs")
 check(sound.whistle_count==1 and sound.dog_reply_tier=="ready","valid actual call triggers recorded whistle before hunger debit")
 var paid_satiety:float=table.supply_stock.satiety
 check(table.head_look.dog_status.visible and table.head_look.dog_status.text.ends_with(" с"),"guard HUD shows remaining cooldown beside dog icon")
 table._intercept("dogs")
 check(table.supply_stock.satiety==paid_satiety and "отдыхает" in table._guard_dog_block_reason(),"second command during cooldown cannot silently consume food")
 var cooldown:float=table.night.dogs
 table.night.dogs=0.;table.cozy.dog.set_meta("yard_driver",123)
 check(not table._guard_dog_action_ready() and "во дворе" in table._guard_dog_block_reason(),"route lock prevents re-dispatch while dog still outside")
 table.cozy.dog.remove_meta("yard_driver");table.night.dogs=cooldown
 check(sound.player_whistle.global_position.distance_to(table.camera.global_position)>.15 and sound.player_whistle.global_position.distance_to(table.camera.global_position)<.30,"whistle emitted at player mouth")
 sound._update_spatial(1.3)
 check(sound.dog_reply_count==1 and sound.dog_reply.global_position.distance_to(table.cozy.dog.global_position)<.44,"dog reply is a distinct physical source")
 check(Sound.reply_tier(90.)=="eager" and Sound.reply_tier(50.)=="ready" and Sound.reply_tier(20.)=="slow" and Sound.reply_tier(19.9)=="refuse","all four hunger response thresholds")
 sound._take_dog_reply("slow")
 check(sound.dog_reply.stream==Sound.DogWhine,"hungry dogs use the real distinct whine sample")
 sound._take_dog_reply("refuse")
 check(sound.dog_reply.stream==Sound.DogRefusal,"starving refusal has a different recorded phrase")
 sound.checkout_ring()
 check(sound.checkout_ring_count==1 and sound.checkout_bell.global_position.distance_to(table.supply.props.phone.global_position)<.05,"bell comes from desk telephone base")
 var length:float=sound.checkout_answer()
 check(sound.checkout_voice_count==1 and length>4.5 and sound.checkout_voice.global_position.distance_to(table.supply.props.handset.global_position)<.01,"recorded adult line originates from handset, pending pickup stops bell")
 print("GUARD ENV R9 ",checks-failure,"/",checks)
 g.queue_free();await process_frame;await process_frame
 quit(0 if failure==0 else 1)
