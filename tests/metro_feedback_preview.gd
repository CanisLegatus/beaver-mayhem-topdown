extends "res://tests/district_pilot_walk.gd"

func _station_button(control:Button,label:String,key:String)->void:
 if g.has_method("uses_shared_hud") and g.uses_shared_hud():
  var arc=g.view.hud.arc
  await _frames()
  var local:Vector2=arc.centers[key]
  var at:Vector2=arc.get_global_transform_with_canvas()*local
  _check(arc.is_visible_in_tree() and root.get_visible_rect().has_point(at) and arc.hit(local)==key,label+" shared touch target fits")
  print("Touch shared ",label," · ",at)
  _touch(at,true);await process_frame
  _touch(at,false);await process_frame
 else:
  await _tap(control,label)

func _civilian_route(stop:Dictionary,territory:Dictionary)->void:
 station=g.separated;g.money=100
 _check(_walk(Vector2(0.,-.25)) and _walk(Vector2(-3.55,-1.23)),"actual touch walk to ticket counter")
 station._advance(.02);await _station_button(station.action,"pay fare","primary")
 _check(station.ticket and _walk(Vector2(0.,.1)) and _walk(Vector2(0.,4.7)) and _walk(Vector2(0.,20.1)),"actual paid stairs to civilian platform")
 var bridge=g.ensure_station_pursuit()
 for frame in 35:await physics_frame
 var foot:Vector3=bridge.world_sample(station.pose)
 var target:Dictionary={}
 for row:Dictionary in station.gallery.riders.flow.residents:
  if row.state!="wait" or row.ix<0 or row.layer!=0:continue
  var point:Vector2=row.p
  var at:=Vector3(station.gallery.origin+point.x,station._floor(point),point.y)
  if foot.distance_to(at)>5. or foot.distance_to(at)<1.9 or not bridge._clear_path(foot,at):continue
  target=row;break
 _check(not target.is_empty(),"ordinary live crowd has an addressable individual")
 if target.is_empty():quit(1);return
 await _station_button(bridge.button,"draw for civilian contact","mode")
 var left:Vector2=target.p
 var at:=Vector3(station.gallery.origin+left.x,station._floor(left)+.93,left.y)
 station.camera.look_at(at,Vector3.UP);station.yaw=station.camera.rotation.y;station.pitch=station.camera.rotation.x
 await _station_button(bridge.button,"real civilian contact","primary")
 for frame in 55:
  await physics_frame
  if bridge.civilian_hits>0:break
 _check(bridge.civilian_hits==1 and station.feedback.hit_time>0.,"one genuine visual contact acknowledges damage event")
 _check(g.strategy.state.civic_law.level(territory.owner)>=2,"contact produces assault in station owner's jurisdiction")
 var runners:Array=station.gallery.riders.flow.residents.filter(func(row):return row.state=="panic")
 _check(runners.size()==1 and int(runners[0].ix)>=0 and float(runners[0].panic_hit)>0.,"same live crowd record flashes and enters walking path")
 if not runners.is_empty():
  var runner:Dictionary=runners[0]
  var before:Vector2=runner.p
  await _screen("station-civilian-hit")
  for frame in 20:await physics_frame
  _check(Vector2(runner.p).distance_to(before)>.35,"panicked rider actually flees, not teleported")
  await _screen("station-civilian-runs")
 # Bounce is a presentation-only pooled object, no game damage callbacks.
 var hp:int=g.player.hp
 var at_floor:Vector3=bridge.world_sample(station.pose)+Vector3(1.,0.,-.5)
 station.feedback.clear_debris()
 station.feedback.scatter_log(at_floor+Vector3.UP*.15,Vector3(0.,1.5,-.4),0,bridge._metro_surface)
 _check(station.feedback.debris.size()==1,"spent toy prop borrows bounded visual slot")
 var piece:Dictionary=station.feedback.debris[0]
 var max_contacts:=0
 for frame in 90:
  station.feedback.update(1./60.,0.,false)
  max_contacts=maxi(max_contacts,int(piece.motion.bounces))
 _check(max_contacts==3 and station.feedback.debris.is_empty() and not piece.fx.visible,"prop bounces three times and returns to pool")
 _check(g.player.hp==hp,"isolated visual bounce cannot cause another hit")
 print("METRO CIVILIAN ",stop.id," ",checks," checks, ",failures," failures");quit(failures)

func _screen_device(bridge,kind:String)->void:
 var station=g.separated
 if capture_dir.is_empty():return
 for row:Dictionary in bridge.classes.props:
  if row.kind!=kind:continue
  var node:MeshInstance3D=row.sprite
  var saved:=Vector2(station.yaw,station.pitch)
  station.camera.look_at(node.global_position+Vector3.UP*(.40 if kind=="turret" else .19),Vector3.UP)
  station.yaw=station.camera.rotation.y;station.pitch=station.camera.rotation.x
  await _screen("station-engineer-"+kind+"-mesh")
  station.yaw=saved.x;station.pitch=saved.y
  return

func _class_route(bridge,a,style:String)->void:
 var args:=OS.get_cmdline_user_args()
 var visible_only:bool="--capture-first-ability" in args
 if style=="spacex":
  g.set_immortal(true)
  _check(bridge.classes.deployments.is_empty(),"no preview deployable injected by fixture")
  for frame in 520:
   await physics_frame
   if not bridge.classes.deployments.is_empty():break
  _check(bridge.classes.deployments==["turret"],"engineer deploys original turret after live cooldown")
  _check(bridge.classes.props.size()==1 and int(bridge.classes.props[0].hp)==48,"one bounded device, using original HP")
  await _screen_device(bridge,"turret")
  _check(bridge.classes.props[0].sprite is MeshInstance3D and bridge.classes.props[0].sprite.mesh.get_aabb().size.y>.30,"real volumetric Sculta prop at live deployment")
  if not visible_only:
   var captured_electric:=false
   for frame in 1130:
    await physics_frame
    if bridge.classes.deployments.size()==2 and not captured_electric:
     await _screen_device(bridge,"electric");captured_electric=true
    if bridge.classes.deployments.size()>=3:break
   await _screen_device(bridge,"guard")
   _check(bridge.classes.deployments.slice(0,3)==["turret","electric","guard"],"ordinary engineer rotates through three authored abilities")
   _check(bridge.classes.props.size()<=3 and a.abilities.turret_clock>0.,"common active device cap and existing cooldown")
   for frame in 120:
    await physics_frame
    if a.shield_time>0.:break
   _check(a.shield_time>0.,"guard effect shares actual tactical actor shield timer")
  g.set_immortal(false)
 else:
  var hp:int=g.player.hp
  var primed:=false
  for frame in 440:
   await physics_frame
   if bridge.rows.has(str(a.strategic_id)) and bridge.rows[str(a.strategic_id)].class_stage=="charge":
    primed=true;break
  _check(primed,"lumberjack telegraphs charge before moving")
  await _screen("station-lumberjack-charge-preview")
  var rush_hit:=false
  for frame in 130:
   await physics_frame
   if bridge.classes.rushes>0 and g.player.last_damage==80 and g.player.hp<hp:rush_hit=true;break
  _check(bridge.classes.rushes>0 and rush_hit,"rush moves along the real space and distinct contact decreases HP")
 print("METRO CLASS ",style," ",checks," checks, ",failures," failures");quit(failures)

func _run()->void:
 Input.emulate_mouse_from_touch=true;root.size=Vector2i(960,540)
 var wanted_style:="beaver"
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("style="):wanted_style=arg.trim_prefix("style=")
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 g=Game.new();game=g;root.add_child(g);await process_frame
 var until:=Time.get_ticks_msec()+90000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null or g.mode=="loading":_check(false,"missing world");quit(1);return
 g.resume();g.sound.muted=true
 var s=g.strategy.state;var door:=Vector2.ZERO;var t:Dictionary={};var stop:Dictionary={}
 for row in g.transit_network.stops:
  if row.mode!="metro":continue
  var xy:Vector2=row.get("street_entrance",row.position)
  var territory:Dictionary=s.territories.get(s.key(Vector2i(xy/800)),{})
  if territory.get("owner","")==wanted_style and not territory.get("militia",[]).is_empty():
   door=xy;t=territory;stop=row;break
 if t.is_empty():_check(false,"no owned station with genuine garrison");quit(1);return
 g.player.position=door;g.level.stream_at(door,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames()
 await _tap(g.view.hud.transit_button,"ordinary innocent entry");await _frames()
 _check(g.mode=="station" and g.station_pursuit==null,"no police proxies for innocent passenger")
 if g.mode!="station":quit(1);return
 if "--check-civilians" in OS.get_cmdline_user_args():await _civilian_route(stop,t);return
 g._close_separate();await _frames()
 # Fixture places ONE existing living roster member outside this station.
 var record:Dictionary={}
 for r in t.militia:
  if int(r.hp)>0 and str(r.kind)=={"beaver":"beaver","redneck":"lumberjack","spacex":"engineer"}.get(wanted_style,"beaver"):record=r;break
 if record.is_empty():_check(false,"missing living officer");quit(1);return
 var from:=Vector2.INF
 for n in 32:
  var sample:=door+Vector2.from_angle(n*TAU/32.)*102.
  if g._door_pursuit_segment(sample,door,17.):from=sample;break
 if not from.is_finite():_check(false,"station street lacks walkable entry route");quit(1);return
 var a=g.strategy.soldiers.get(record.id)
 if not is_instance_valid(a):a=g.strategy._restore_soldier(record,from)
 a.position=from;a.faction=t.owner;a.home_cell=t.cell;a.operation_id="patrol:"+s.key(t.cell);a.set_meta("policing",true);a.set_physics_process(false)
 record.policing=true;record.position=from;record.physical=true;g.strategy.soldier_records[record.id]=record
 var incident:Dictionary=s.record_player_crime(s.key(Vector2i(door/800)),"theft",true,true,t.owner,"pursuit.preview",door)
 var id:=str(a.strategic_id);var instance:int=a.get_instance_id();var hp:int=g.player.hp
 _check(not incident.is_empty() and s.civic_law.encounter(t.owner).kind=="combat","real aggressive warrant")
 g.proximity_frame=-1;g.external_action_age=0.;g._update_external_actions(true);await _frames()
 await _tap(g.view.hud.transit_button,"wanted street entry");await _frames()
 station=g.separated;var bridge=g.station_pursuit
 if g.mode!="station" or bridge==null:_check(false,"no mounted police scene");quit(1);return
 _check(not bridge.rows.has(id) and g.player.hp==hp,"not teleported or hit during load")
 _check(_walk(Vector2(.0,-1.10)),"thumbstick walks from ticket entrance into public hall")
 station.yaw=0.;station.pitch=-.11;station._advance(.001)
 await _screen("station-before-arrival")
 for frame in 340:
  await physics_frame
  if bridge.rows.has(id):break
 print("ENTRY ",stop.id," / ",id," source-distance ",a.position.distance_to(door)," mode ",g.mode," pending ",g.doorway_pursuit.pending_count()," rows ",bridge.rows.keys())
 if not bridge.rows.has(id):_check(false,"real officer did not reach entrance");quit(1);return
 _check(bridge.rows[id].view.get_meta("metro_role","")=={"spacex":"engineer","redneck":"lumberjack","beaver":"beaver"}[wanted_style],"current jurisdiction resolves defender role")
 _check(a.position.distance_to(door)<=12.2 and bridge.rows[id].actor.get_ref().get_instance_id()==instance,"same source actor admitted after actually walking to doorway")
 station.yaw=0.;station.pitch=-.12;station._advance(.001)
 var arrived:Vector3=bridge.rows[id].p
 _check(Vector2(arrived.x,arrived.z).distance_to(Vector2(0,-6.96))<.20,"officer starts at interior door, not player")
 await _screen("station-pursuit-entry")
 if "--check-classes" in OS.get_cmdline_user_args():
  await _class_route(bridge,a,wanted_style)
  return
 for frame in 38:await physics_frame
 _check(Vector3(bridge.rows[id].p).distance_to(arrived)>.70,"same officer advances continuously into the public hall")
 await _screen("station-pursuit-walk")
 for frame in 240:
  await physics_frame
  if bridge.shots>0:break
 _check(bridge.shots>0 and bridge.bolts.size()>0 and g.player.hp==hp,"actual visible flight before damage")
 var fx=bridge.bolts[0].fx if not bridge.bolts.is_empty() else null
 var kind:String={"beaver":"log","redneck":"axe","spacex":"blueprint"}[wanted_style]
 _check(fx is MeshInstance3D and fx.mesh==load("res://assets/interior_combat/"+kind+".res") and fx.mesh.get_aabb().size.z>.08,"actual officer type emits correct volumetric "+kind)
 _check(is_instance_valid(fx) and fx.get_node("TravelTrail").visible,"existing ballistics asset has a visible trajectory accent")
 _check(not station.feedback.weapon.visible,"peaceful mode weapon hidden")
 for frame in 4:await physics_frame
 await _screen("station-visible-police-projectile")
 for frame in 80:
  await physics_frame
  if bridge.hits>0:break
 _check(bridge.shots>0 and bridge.hits>0 and g.player.hp<hp,"station projectile arrival damages real player")
 _check(station.feedback.direction_time>0.,"real wound reveals directional cue")
 _check(station.feedback.hurt>0.0,"confirmed hits invoke non-strobing damage feedback")
 await _screen("station-confirmed-damage-direction")
 if "--check-miss" in OS.get_cmdline_user_args():
  # A visible valid launch to a point outside the player's actual hit disk
  # must not debit HP, even though its attacker and owner are otherwise valid.
  var row:Dictionary=bridge.rows[id];bridge._clear_bolts()
  var held_hp:int=g.player.hp
  row.cool=5.;row.wind=-1.
  var start:Vector3=row.p;var target:Vector3=bridge.world_sample(station.pose)+Vector3(1.7,0.,0.)
  _check(bridge._clear_path(start,target),"a physically reachable but missed aim point")
  bridge._launch(a,null,start,target,false,false,"log",true)
  _check(not bridge.bolts.is_empty(),"miss travels as visible object")
  for j in 35:await physics_frame
  _check(g.player.hp==held_hp and bridge.bolts.is_empty(),"miss resolves without ghost damage")
  row.cool=5.

 await _screen("station-confirmed-hit")
 var initial_hp:int=a.hp
 if not g.equipment.combat or not g.equipment.uses_classic():await _station_button(bridge.button,"draw","mode")
 var target:Vector3=bridge.rows[id].view.global_position+Vector3.UP*.16
 station.camera.look_at(target,Vector3.UP)
 # Set scene camera angles, so its ordinary next update keeps the target centered.
 station.yaw=station.camera.rotation.y;station.pitch=station.camera.rotation.x
 await _screen("station-armed-classic")
 _check(station.feedback.weapon.visible and station.feedback.weapon is MeshInstance3D and station.feedback.weapon.mesh.get_surface_count()==11,"actual equipped classic launcher visible, modeled materials and paws")
 await _station_button(bridge.button,"ordinary resistance fire","primary")
 for frame in 120:
  await physics_frame
  if a.hp<initial_hp:break
 _check(a.hp<initial_hp,"native touch returns a hit on original officer")
 _check(station.feedback.hit_time>0.,"only accepted harm opens confirmation")
 _check(bridge._swept_body(Vector3.ZERO,Vector3(0,0,2),Vector3(.4,0,1),.59) and not bridge._swept_body(Vector3.ZERO,Vector3(0,0,2),Vector3(.8,0,1),.59),"swept segment detects intermediate contact but not clean miss")
 await _screen("station-return-confirmed-hit")
 if "--check-backup" in OS.get_cmdline_user_args():
  # Further exercise: tick the same bounded game loops and ordinary dispatch.
  g.set_immortal(true)
  var home_id:=str(s.key(Vector2i(door/800)))
  var arrivals:Dictionary={};var offered:Dictionary={};var authority:Dictionary={}
  for v in s.fleet.vehicles.values():
   if v.home==home_id and not v.get("officers",[]).is_empty():
    offered[v.id]=v.officers.map(func(r):return r.id)
    for r in v.officers:authority[str(r.id)]=true
  var patrols:=0;var reserve:=0
  for r in t.militia:
   if r.hp>0:authority[str(r.id)]=true
   if r.get("policing",false):patrols+=1
   elif not r.get("physical",false):reserve+=1
  print("DISPATCH: ",home_id," owner ",t.owner," has-site ",s.civic_sites.get(home_id,{}).get("police",{}).has("vehicle_access")," ready ",s.civic_dispatch_ready," crews ",offered," street patrols ",patrols," reserve ",reserve)
  for frame in 10800:
   if g.mode!="station":break
   g._process(1./30.);g._physics_process(1./30.)
   if frame%150==0:
    for item in bridge.rows.keys():
     if item!=id:arrivals[item]=true
    if not arrivals.is_empty():break
  print("DISPATCH: additional arrivals ",arrivals," pending ",g.doorway_pursuit.pending_count()," vehicle-crews ",offered)
  # A local reserve may be mobilized on foot before any vehicle crew is
  # assigned. Require every arrival to be an existing authoritative ID,
  # the very same live actor, and admitted via the actual street gate.
  var valid_arrivals:bool=not arrivals.is_empty() and s.response_door.is_equal_approx(g.indoor_entrance.approach)
  for item in arrivals:
   var admitted:Dictionary=bridge.rows[item]
   var responder=admitted.actor.get_ref()
   valid_arrivals=valid_arrivals and authority.has(item) and is_instance_valid(responder) and g.strategy.soldiers.get(item)==responder and responder.get_meta("policing",false) and not admitted.has("metro_route") and not admitted.walked.is_empty() and bridge.local(admitted.walked[0]).is_equal_approx(bridge.GATE)
  _check(valid_arrivals,"existing authoritative reinforcements dispatched to this entrance physically arrive via its gate")
  var durations:Array[int]=[]
  for frame in 300:
   var begin:=Time.get_ticks_usec()
   bridge.step(1./60.)
   durations.append(Time.get_ticks_usec()-begin)
  durations.sort()
  print("HEADLESS 4.7.2 bridge.step ONLY ",bridge.rows.size()," officers, 300 ticks, us p50=",durations[150]," p95=",durations[285]," max=",durations[299])
 g.graphics.interior_motion=false
 station._advance(.035)
 _check(station.feedback.motion_scale==0. and station.feedback.offset.is_zero_approx() and station.feedback.roll==0.,"reduced motion switch disables walking and hit shake")
 g.graphics.interior_motion=true
 var after:Dictionary=s.civic_law.encounter(t.owner)
 var foreign:=""
 for f in ["beaver","redneck","spacex"]:
  if f!=t.owner:foreign=f;break
 var old_faction:String=a.faction;a.faction=foreign
 _check(not g._door_jurisdiction(a),"foreign officers cannot enter even if this door is within sight")
 a.faction=old_faction
 var copy=load("res://scripts/strategy/civic_law.gd").new();copy.restore(s.civic_law.snapshot())
 _check(copy.encounter(t.owner)==after,"existing law snapshot roundtrip preserves pressure and aggression")
 print("RESISTANCE hp ",initial_hp," -> ",a.hp," player ",hp," -> ",g.player.hp," incident ",incident," after ",after)
 _check(int(after.get("level",0))>int(incident.get("level",0)),"resistance escalates real warrant")
 _check(bridge.rows.size()+g.doorway_pursuit.pending_count()<=6,"cap on entry-owned police")
 # Normal exit area at head of entry hall, same stop, via station action.
 if _walk(Vector2(0,-6.8)):
  station._advance(.01);await _station_button(station.action,"exit through same station","context" if g.equipment.combat else "primary")
 await _frames()
 _check(g.mode=="playing" and g.station_pursuit==null and g.strategy.soldiers.get(id)==a,"street return releases view without producing another officer")
 _check(s.civic_law.encounter(t.owner).kind=="combat","warrant survives destination")
 _check(a.has_meta("inside_station_return") and not a.visible and not a.targetable(),"officer deep inside does not snap back outside with player")
 for frame in 520:
  await physics_frame
  if not a.has_meta("inside_station_return"):break
 _check(a.is_visible_in_tree() and a.targetable() and a.get_instance_id()==instance,"same officer walks back to street and becomes targetable")
 if "--check-save" in OS.get_cmdline_user_args():
  # Only run with a disposable XDG_DATA_HOME: exercise the exact, fixed-layout shipping save path.
  var store=load("res://scripts/investigation/save_store.gd").new()
  var faction:String=t.owner;var saved_hp:int=a.hp;var grade:int=s.civic_law.level(faction)
  var saved:Error=store.save_game(g)
  _check(saved==OK,"full campaign saves through canonical fixed-world slot")
  var loaded:Error=store.load_game(g) if saved==OK else ERR_INVALID_DATA
  _check(loaded==OK,"canonical campaign load including full police-world state")
  if loaded==OK:
   var authority=g.strategy.state
   var found:=0;var recovered_hp:=-1
   for region in authority.territories.values():
    for member in region.militia:
     if str(member.id)==id:found+=1;recovered_hp=int(member.hp)
   _check(authority.civic_law.level(faction)==grade and found==1 and recovered_hp==saved_hp,"officer ID/HP and warrant survive true save/load exactly once")
  print("SAVE ",saved," LOAD ",loaded)
 bridge=null;station=null
 g.queue_free();await process_frame;await process_frame
 print("STATION PURSUIT ",checks," checks, ",failures," failures");quit(failures)
