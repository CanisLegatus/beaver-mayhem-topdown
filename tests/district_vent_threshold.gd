extends "res://tests/district_soundscapes.gd"
## Separate Gen9 proof: no provider for the native sound samples. The only
## artificial candidate lives in the negative test and must be inaudible.
func live_utility() -> Dictionary:
 var sites:Array=game.building_portals.by_id.values().filter(func(p):
  return p.get("faction")=="spacex" and p.get("role") in ["sx_lab","sx_hangar"])
 sites.sort_custom(func(a,b):return a.id<b.id)
 for site in sites:
  var fake:=District.source_identity("spacex","vent","day",site.door)
  fake.portal=site.id
  if mix._is_active_vent(fake):return site
 return {}

func walk_deep(room)->void:
 var best:=0.0
 var plan:Dictionary=room.plan
 var step:=Vector2i(room._cell(room.avatar))
 var door:Vector2=room._centre(plan.entry)
 var longest:=PackedVector2Array()
 for y in int(plan.height):
  for x in int(plan.width):
   var cell:=Vector2i(x,y)
   var pos:Vector2=room._centre(cell)
   var depth:=pos.distance_to(door)
   if not room._clear(pos) or depth<=best or depth>225.0:continue
   var route:PackedVector2Array=room._route(step,cell)
   if route.is_empty() or route.size()>8:continue
   best=pos.distance_to(door);longest=route
 if not longest.is_empty():room.walk_route=longest
 print("UTILITY native depth target local distance ",best," route points ",longest.size())

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game);await process_frame
 game.start_level(42,9);game.resume()
 game.sound.muted=false;game.sound.music_muted=true;game.low_quality=true;game.immortal=true
 mix=District.install(game,game.sound);heads=buses()
 mic.buffer_length=7.;field.buffer_length=7.
 AudioServer.add_bus_effect(0,mic)
 await _wait(.15)
 _check(not mix.provider.is_valid(),"native Gen9 remains independent of the test provider")
 var naked_vent:=District.source_identity("spacex","vent","day",game.player.global_position)
 _check(not mix._is_active_vent(naked_vent),"fictional coordinate with no native building cannot start a decoder")
 var silent_porch:Vector2=District._shell("beaver",0.0)
 var beaver_back:Vector2=District._shell("beaver",250.0)
 var lumber_porch:Vector2=District._shell("redneck",0.0)
 var space_back:Vector2=District._shell("spacex",250.0)
 _check(silent_porch.y>beaver_back.y and lumber_porch.y>silent_porch.y and space_back.y<beaver_back.y and space_back.x<beaver_back.x,
  "shell coefficients keep wood/dam/metal distinct")
 var host:=live_utility()
 if host.is_empty():
  print("NATIVE GEN9 SPACEX: BLOCKED, no actual powered SpaceX laboratory/hangar portal in this selected world.")
  quit(3);return
 var live:Dictionary=game.building_portals.resolve(game.level,host.id)
 if live.is_empty():live=host
 print("UTILITY ",host.id," ",host.role," ",host.province," ",host.door," site ",host.approach)
 await _approach(live.approach);await _wait(.75)
 var exterior:=await capture("01 real SpaceX ventilation outside",4.25)
 _check(current_role("spacex:vent:") and exterior.x>.002,"real SpaceX worksite produces unobtrusive location-only field")
 var sample:=District.source_identity("spacex","vent","day",host.door)
 sample.portal=host.id
 host.building["powered"]=false
 _check(not mix._is_active_vent(sample),"closed/powered-off real infrastructure cannot act as emitter")
 await _wait(.92)
 _check(not current_role("spacex:vent:"+str(host.id)),"voice id retires when actual site is unpowered")
 host.building.erase("powered")
 await _wait(.74)
 _check(mix._is_active_vent(sample),"same mapped site is allowed after power resumes")
 var entered:bool=game._enter_resolved_building(live)
 _check(entered and game.mode=="building","real door mounts actual SpaceX interior")
 if entered:
  var room=game.separated
  await _wait(.78)
  var threshold:=await capture("02 inside native SpaceX threshold",3.65)
  _check(threshold.x>0.00010 and threshold.x<exterior.x*.67,"wall mutes highs and levels at the physical threshold")
  var prior:Vector2=room.avatar
  var stamp:int=game.sound.stamp
  walk_deep(room)
  var moving:=await capture("03 existing footfall into the room",3.70)
  _check(room.avatar.distance_to(prior)>30. and game.sound.stamp>stamp and moving.y>.020,"indoor Foley via the existing per-step path")
  for i in 34:
   if room.walk_route.is_empty() and not room.moving:break
   await _wait(.12)
  await _wait(.60)
  _check(room.walk_route.is_empty() and not room.moving,"deep recording starts only after the genuine walk ends")
  var deep:=await capture("04 native deep room after walking (no added idle footsteps)",3.70)
  _check(deep.x<threshold.x*.56 and deep.y<moving.y*.75 and mix.cutoff_hz<1800.,"deep room quieter than the door; footsteps stop naturally")
  game._close_separate()
  await _wait(.85)
  var return_at:=await capture("05 transfer back through same exterior door",3.0)
  _check(game.mode=="playing" and return_at.x>deep.x*2.2,"native outside ambience restored without modifying metro")
  game.sound.muted=true;await _wait(.33)
  var muted:=await capture("06 mute",.48,false)
  _check(muted.y<.00001 and buses()==heads,"mute returns literal zero Master and removes district bus")
  game.sound.muted=false
 _check(mix.voices.size()==2,"no extra voice slot for the new faction")
 _save_proof()
 game.queue_free();await process_frame;await process_frame
 _check(buses()==heads,"all scoped effect buses freed on teardown")
 AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
 print("DISTRICT SPACEX THRESHOLD ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
