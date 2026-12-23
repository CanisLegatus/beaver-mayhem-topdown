extends SceneTree
const Game=preload("res://scripts/game.gd")
const Access=preload("res://scripts/interiors/house_access.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
var g
var failures:=0
var checks:=0
var capture_dir:=""

func _initialize()->void:_test.call_deferred()

func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1
 print(("PASS " if ok else "FAIL ")+msg)

func delay(seconds:float)->void:
 await create_timer(seconds).timeout

func snap(title:String)->void:
 if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 var picture:=root.get_texture().get_image()
 check(picture!=null and not picture.is_empty() and picture.save_png(capture_dir+"/"+title+".png")==OK,"real Godot "+title)

func tap(b:Button)->void:
 if not is_instance_valid(b):check(false,"missing button");return
 check(b.is_visible_in_tree() and not b.disabled,"visible enabled "+b.text)
 var pos:=b.get_global_rect().get_center()
 for down:bool in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.index=3;event.position=pos;event.pressed=down
  root.push_input(event,true)
  await process_frame
 await process_frame

func key(code:Key)->void:
 var event:=InputEventKey.new()
 event.keycode=code;event.pressed=true
 root.push_input(event,true)
 await process_frame

func relocate(at:Vector2)->void:
 g.player.position=at;g.player.force_update_transform();g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.level.stream_at(at,true)
 g.external_action_age=0.0
 for i in 4:await process_frame
 g.view.refresh_values();g.view.hud.refresh(0.)

func open_qte(site:Dictionary)->bool:
 await relocate(site.approach)
 var b:Button=g.view.hud.building_button if g.view.hud.building_button.visible else g.view.hud.interact
 check(b.text.ends_with("ВЗЛОМ"),"locked lot offers ВЗЛОМ")
 await tap(b)
 var ok:bool=g.mode=="house_access" and is_instance_valid(g.house_access.panel)
 check(ok,"real HUD opens live QTE")
 return ok

func measure_voice(capture:AudioEffectCapture,v:AudioStreamPlayer,label:String)->Vector2:
 capture.clear_buffer()
 v.play(1.0)
 await delay(.55)
 var samples:=capture.get_buffer(capture.get_frames_available())
 var energy:=0.0
 var peak:=0.0
 for sample:Vector2 in samples:
  energy+=sample.length_squared()*.5
  peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
 var rms:=sqrt(energy/maxi(1,samples.size()))
 print("MIX ",label," gain_db=",v.volume_db," frames=",samples.size()," rms_db=",linear_to_db(rms)," peak_db=",linear_to_db(peak))
 check(samples.size()>1000 and rms>.001 and peak<.97,"actual mixed recording "+label+" audible without clipping")
 return Vector2(linear_to_db(rms),linear_to_db(peak))

func _test()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture_dir=a.trim_prefix("capture=")
 for row:Array in [[.5,true,false,.5,true,false],[.58,true,false,.58,true,true],[.7,true,true,.7,true,true],[.08,false,false,.08,false,true]]:
  for coin:bool in [false,true]:
   var i:=3 if coin else 0
   var result:=Access.verdict(row[i],.5,coin)
   check(result.success==row[i+1] and result.alarm==row[i+2],"correct "+str(result.band)+" roll "+str(coin))
 g=Game.new();root.add_child(g)
 var boot_deadline:=Time.get_ticks_msec()+35000
 while Time.get_ticks_msec()<boot_deadline:
  if g.level!=null and g.mode!="loading":break
  await process_frame
 if g.level==null or g.mode=="loading":
  check(false,"actual fixed world boots, current mode="+g.mode);quit(1);return
 print("WORLD READY generation=",g.level.model.generation)
 g.resume();g.sound.muted=false
 var rows:Array=g.building_portals.query(Access.HOMES)
 var locks:=0
 var occupied_open:=0
 var states:Dictionary={}
 for row:Dictionary in rows.slice(0,160):
  if g.house_access.locked(g,row):locks+=1
  elif not g.building_occupants(row).is_empty():occupied_open+=1
  var amount:=Access.cash_value(g.world_seed,row.id)
  var tier:=0 if amount==0 else 1 if amount<=40 else 2 if amount<=100 else 3
  states[tier]=int(states.get(tier,0))+1
 check(locks>rows.slice(0,160).size()*.76 and occupied_open>0,"most residences locked; scheduled residents found at open houses")
 check(states.size()==4 and states[0]>45,"deterministic cash mix includes empty, common and rare")
 print("DISTRIBUTION locks=",locks," occupied_open=",occupied_open," total=",rows.slice(0,160).size()," cash=",states)
 var civic:Array=g.building_portals.query(["police","hospital","civil_admin","shop"])
 var locked_civic:=0
 for public_site:Dictionary in civic:
  if g.house_access.locked(g,public_site):locked_civic+=1
 check(locked_civic==0 and civic.size()>3,"public service doors excluded")
 var site:Dictionary={}
 var second:Dictionary={}
 # Use the actual door geometry and an existing precinct; evaluate the
 # expensive resident schedule only after narrowing candidates spatially.
 var scored:Array[Dictionary]=[]
 for row:Dictionary in rows:
  if Access.cash_value(g.world_seed,row.id)==0:continue
  var zone:String=g.strategy.state.key(Vector2i(Vector2(row.approach)/800.))
  if zone=="frontier":continue
  var town:Dictionary=g.strategy.state.civic_sites.get(zone,{}).get("police",{})
  if town.is_empty():continue
  var dist:float=Vector2(town.approach).distance_squared_to(Vector2(row.approach))
  scored.append({"row":row,"dist":dist})
 scored.sort_custom(func(a:Dictionary,b:Dictionary):return float(a.dist)<float(b.dist))
 print("PRECINCT CANDIDATES ",scored.size())
 for item:Dictionary in scored.slice(0,120):
  var row:Dictionary=item.row
  if not g.house_access.locked(g,row):continue
  g.level.stream_at(row.approach,true)
  var full:Dictionary=g.building_portals.resolve(g.level,row.id)
  if full.is_empty() or g.building_portals.nearby(g.level,full.approach).get("id","")!=full.id:continue
  if site.is_empty():site=full
  elif full.id!=site.id:second=full;break
 check(not site.is_empty() and not second.is_empty(),"two live lockable houses by a precinct")
 if site.is_empty() or second.is_empty():quit(1);return
 var faction:String=g.strategy.state.territories[site.province].owner
 var alarm_faction:String=g.strategy.state.territories[second.province].owner
 if not await open_qte(site):quit(1);return
 await delay(.16);await snap("01-live-qte")
 await key(KEY_ESCAPE)
 check(g.mode=="playing" and g.house_access.snapshot().breached.is_empty(),"cancel changes no lock or incident")
 if not await open_qte(site):quit(1);return
 await delay(.15)
 var modal:Control=g.house_access.panel
 # QTE deliberately guards against the opening tap using real monotonic time.
 while is_instance_valid(modal) and Time.get_ticks_usec()<modal.ready_at_usec:await process_frame
 if not is_instance_valid(modal):
  check(false,"QTE expired before the test click");quit(1);return
 modal.marker=modal.target
 var choose:Button=modal.choose
 var down:=InputEventScreenTouch.new();down.index=4;down.position=choose.get_global_rect().get_center();down.pressed=true
 root.push_input(down,true)
 var up:=down.duplicate() as InputEventScreenTouch;up.pressed=false;root.push_input(up,true)
 await process_frame
 check(modal.result.get("band","")=="precise","native touch precise result")
 await snap("02-perfect-feedback")
 await delay(.90)
 check(g.mode=="building" and g.active_portal.id==site.id and g.strategy.state.civic_law.level(faction)==0,"perfect entry opens actual interior without warrant")
 if g.mode!="building":quit(1);return
 var room:Control=g.separated
 check(room.cash_chest.is_finite() and room._clear(room.cash_chest),"stock room contains a reachable authored chest visual")
 if not room.cash_chest.is_finite():quit(1);return
 # Place test avatar near an existing in-world prop; interaction remains real.
 room.avatar=room.cash_chest;room._place();g.view.hud.refresh(0.)
 var before:int=g.money
 await snap("03-chest-in-room")
 await tap(g.view.hud.interact)
 check(g.money==before+Access.cash_value(g.world_seed,site.id),"live HUD collects the expected amount")
 g.view.hud.refresh(0.);await tap(g.view.hud.interact)
 check(g.money==before+Access.cash_value(g.world_seed,site.id),"same chest pays once")
 room.request_exit(true);await process_frame
 check(g.mode=="playing" and not g.house_access.locked(g,site),"opened home remains open on return")
 var store:=Save.new()
 var slot:=Save.fixed_path_for(g.level.model)
 check(not slot.is_empty() and store.save_game(g,slot)==OK,"real fixed map save")
 if slot.is_empty() or not FileAccess.file_exists(slot):quit(1);return
 g.house_access.restore({})
 check(store.load_game(g,slot)==OK and g.house_access.claimed.has(site.id) and g.house_access.breached.has(site.id),"real fixed save reload persists both sparse sets")
 var raw:=FileAccess.open(slot,FileAccess.READ);var save:Dictionary=raw.get_var(false);raw.close()
 save.erase("house_access")
 raw=FileAccess.open(slot,FileAccess.WRITE);raw.store_var(save);raw.close()
 check(store.load_game(g,slot)==OK and g.house_access.claimed.is_empty(),"old fixed save still opens")
 await process_frame
 g.resume()
 if not await open_qte(second):quit(1);return
 await delay(.15)
 modal=g.house_access.panel
 while is_instance_valid(modal) and Time.get_ticks_usec()<modal.ready_at_usec:await process_frame
 if not is_instance_valid(modal):
  check(false,"QTE expired before the test click");quit(1);return
 modal.marker=modal.target+.20
 await key(KEY_SPACE)
 check(modal.result.get("band","")=="gray" and modal.result.get("alarm",false),"gray tap always raises alarm")
 await snap("04-alarm-feedback")
 check(g.strategy.state.civic_law.level(alarm_faction)==1 and g.strategy.state.civic_law.encounter(alarm_faction).kind=="combat","one existing combat warrant, level 1")
 await delay(.95)
 check(g.mode=="building" and g.strategy.state.response_door.is_finite(),"existing doorway pursuers keep dispatch address")
 var sfx:AudioStreamPlayer=g.house_access.voice
 check(is_instance_valid(sfx) and sfx.playing and not sfx.stream_paused and sfx.volume_db==-3.0,"real recording audible inside")
 if "mix-probe" in OS.get_cmdline_user_args():
  # Capture the alarm alone on a temporary bus feeding SFX/Master. The
  # production voice's distance attenuation and level are still authoritative.
  AudioServer.add_bus()
  var index:=AudioServer.bus_count-1
  AudioServer.set_bus_name(index,"HouseAlarmQA")
  AudioServer.set_bus_send(index,"SFX")
  var capture:=AudioEffectCapture.new()
  capture.buffer_length=1.5
  AudioServer.add_bus_effect(index,capture)
  sfx.bus="HouseAlarmQA"
  var inside_mix:=await measure_voice(capture,sfx,"inside")
  # Freeze only the owner update for a same-clip, former-gain control.
  # AudioStreamPlayer and Godot's actual mixer remain active.
  g.set_process(false)
  sfx.volume_db=-12.0
  var baseline_inside:=await measure_voice(capture,sfx,"previous gain")
  g.set_process(true)
  check(inside_mix.x-baseline_inside.x>7.5,"interior gain is clearly raised")
  g.separated.request_exit(true)
  await process_frame;await process_frame
  var near:=Vector2(g.house_access.alarm_site.door)+Vector2(12,0)
  g.player.position=near
  g.house_access.advance(g,0.0)
  var near_mix:=await measure_voice(capture,sfx,"near street")
  g.player.position=Vector2(g.house_access.alarm_site.door)+Vector2(365,0)
  g.house_access.advance(g,0.0)
  var far_mix:=await measure_voice(capture,sfx,"far street")
  check(near_mix.x-far_mix.x>14.0,"strong but retained spatial attenuation")
  sfx.bus="SFX"
  AudioServer.remove_bus(index)
  print("HOUSE MIX: ",checks-failures,"/",checks)
  g.queue_free();await process_frame;quit(int(failures>0));return
 if "officer-probe" in OS.get_cmdline_user_args():
  var law=g.strategy.state
  var z:=str(g.active_portal.get("province",""))
  var locals:Dictionary=law.territories.get(z,{})
  print("ALARM AT ",g.active_portal.get("id","")," zone ",z," rosters ",locals.get("militia",[]).size())
  var arrived:=false
  for i in range(3300):
   await physics_frame
   if i%600==0:
    var fleet:=0
    for v:Dictionary in law.fleet.vehicles.values():
     if v.home==z and v.has("officers"):fleet+=1
    print("RESPONSE frame=",i," cars=",fleet," doorway=",g.doorway_pursuit.pending_count()," mode=",g.mode)
   if g.mode!="building":break
   if g.indoor_pursuers_active():
    arrived=true;break
  check(arrived,"addressed real officer enters the same burglarized house")
  if arrived:
   await snap("05-police-entered")
   var old_hp:int=g.player.hp
   for i in range(320):
    await physics_frame
    if g.player.hp<old_hp:break
   check(g.player.hp<old_hp,"actual interior combat damages player")
 if g.mode=="building":g.separated.request_exit(true);await process_frame;await process_frame
 if "officer-probe" not in OS.get_cmdline_user_args():
  check(is_instance_valid(sfx) and sfx.playing and not sfx.stream_paused and sfx.volume_db!=-3.0,"same recording audible outside portal")
 print("HOUSE ACCESS: ",checks-failures,"/",checks)
 g.queue_free();await process_frame;quit(int(failures>0))
