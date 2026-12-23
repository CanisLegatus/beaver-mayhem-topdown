extends "res://tests/district_pilot_walk.gd"
func _run()->void:
 Input.emulate_mouse_from_touch=true;root.size=Vector2i(960,540)
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 g=Game.new();game=g;root.add_child(g);await process_frame
 var until:=Time.get_ticks_msec()+90000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null or g.mode=="loading":_check(false,"missing world");quit(1);return
 g.resume();g.sound.muted=true;g.money=400;g.set_immortal(true)
 var s=g.strategy.state;var door:=Vector2.ZERO;var t:Dictionary={};var stop:Dictionary={}
 for row in g.transit_network.stops:
  if row.mode!="metro":continue
  var xy:Vector2=row.get("street_entrance",row.position)
  var territory:Dictionary=s.territories.get(s.key(Vector2i(xy/800)),{})
  if territory.get("owner","") in ["beaver","redneck","spacex"] and not territory.get("militia",[]).is_empty() and (_hub(row) if "--transfer" in OS.get_cmdline_user_args() else _boundary(row,territory.owner)):
   door=xy;t=territory;stop=row;break
 if t.is_empty():_check(false,"no owned station with genuine garrison");quit(1);return
 g.player.position=door;g.level.stream_at(door,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames()
 await _tap(g.view.hud.transit_button,"ordinary innocent entry");await _frames()
 _check(g.mode=="station" and g.station_pursuit==null,"no police proxies for innocent passenger")
 if g.mode!="station":quit(1);return
 g._close_separate();await _frames()
 # Fixture places ONE existing living roster member outside this station.
 var record:Dictionary={}
 for r in t.militia:
  if int(r.hp)>0:record=r;break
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
 station.set_process(false)
 for i in range(120):_step(.035)
 _check(bridge.rows.has(id),"original officer enters concourse")
 if not bridge.rows.has(id):quit(1);return
 _check(_walk(Vector2(0,-1.23)) and _walk(Vector2(-3.55,-1.23)),"walk to actual cashier")
 station._advance(.001);await _tap(station.action,"buy ticket");_check(station.ticket,"paid ticket")
 _check(_walk(Vector2(0,-1.23)) and _walk(Vector2(0,4.5)) and _walk(Vector2(0,20.0)),"descend stairs to platform")
 # Wait at the platform until the original officer reaches it.
 for i in 900:
  _step(.035)
  if bridge.rows.has(id) and Vector3(bridge.rows[id].p).z>16.3:break
 _check(bridge.rows.has(id) and Vector3(bridge.rows[id].p).z>16.3,"same officer reaches platform via stairs")
 print("OFFICER PLATFORM ",bridge.rows[id].p," player ",station.pose," owner ",t.owner," next ",station.next_stop.id," hall ",station.services_plan.hall_id()," route ",station.line.id)
 if not bridge.rows.has(id) or Vector3(bridge.rows[id].p).z<=16.3:quit(1);return
 if "--transfer" in OS.get_cmdline_user_args():
  var original_hall:int=station.services_plan.hall
  if station.services_plan.halls.size()<2:_check(false,"missing shared station");quit(1);return
  var sign_x:=1 if original_hall+1<station.services_plan.halls.size() else -1
  var before_origin:float=station.hall_origin
  _check(_walk(Vector2(0,21.1)) and _walk(Vector2(sign_x*20.,21.1)) and _walk(Vector2(sign_x*20.,10.)),"public platform transfer corridor")
  _check(_walk_global(Vector2(before_origin+sign_x*40.,10.)) and station.services_plan.hall==original_hall+sign_x,"walk continuously to other branch")
  _check(_walk(Vector2(-sign_x*20.,21.1)) and _walk(Vector2(0,21.1)),"exit physical transfer into new branch platform")
  for i in 1800:
   _step(.035)
   if bridge.rows.has(id) and absf(bridge.rows[id].p.x-station.gallery.origin)<18. and bridge.rows[id].p.z>16.2:break
  _check(bridge.rows.has(id) and absf(bridge.rows[id].p.x-station.gallery.origin)<18. and bridge.rows[id].p.z>16.2 and bridge.rows[id].actor.get_ref()==a,"the original officer crosses the physical branch seam without respawn")
  print("TRANSFER ",before_origin," => ",station.gallery.origin," officer ",bridge.rows[id].p," same actor ",instance)
  _aim_camera(bridge.rows[id].view);await _screen("officer-transfer")
  print("TRANSFER ",checks," checks, ",failures," failures");quit(failures);return
 var destination_direction:=_boundary_dir(stop,t.owner,station.services_plan.halls[station.services_plan.hall])
 if destination_direction<0:
  _check(await _go_platform(1),"walk to opposing platform")
 else:_check(_walk(Vector2(0.,24.52)),"walk to near platform")
 var side:=int(destination_direction<0)
 var target:=Deck.surface(Vector2(0.,24.95),side)
 _check(_walk(target),"stand adjacent to openable carriage doors")
 for i in 900:_step(.035)
 _check(_wait(func():return station.train_open and station.door_slide>.91 and station.track_side==side and bridge._owner()==t.owner,240.),"real timetable offers train")
 print("BOARD OFFER ",station.current_stop.id,"=>",station.next_stop.id," operator ",station.operator_id," track ",station.track_side," officer ",bridge.rows[id].p)
 # Place a second existing roster entry at the original door NOW, deliberately
 # late; this officer has the entire real concourse to cross.
 var late=null;var late_id:=""
 for member in t.militia:
  if member.id==record.id or member.hp<=0:continue
  late=g.strategy.soldiers.get(member.id)
  if not is_instance_valid(late):late=g.strategy._restore_soldier(member,from)
  late.position=from;late.faction=t.owner;late.home_cell=t.cell;late.operation_id="patrol:"+s.key(t.cell);late.set_meta("policing",true);late.set_physics_process(false)
  member.policing=true;member.position=from;member.physical=true;g.strategy.soldier_records[member.id]=member
  late_id=str(member.id);g.strategy.call_to_door(g,door);break
 _check(is_instance_valid(late) and g.doorway_pursuit.pending_count()>0,"second existing officer starts too far behind")
 var before:=str(station.current_stop.id);var expected:=str(station.next_stop.id)
 _check(_walk(Deck.surface(Vector2(0.,28.75),side)) and station.boarding,"player boards at open real door")
 for i in 450:
  _step(.035)
  if bridge.rows.has(id) and bridge.rows[id].aboard:break
 _check(bridge.rows.has(id) and bridge.rows[id].aboard,"officer physically enters same open train")
 if not bridge.rows.has(id) or not bridge.rows[id].aboard:print("BOARD FAILURE ",bridge.rows," train_open ",station.train_open," player ",station.pose);quit(1);return
 _check(bridge.rows[id].view.get_parent()==station.train and bridge.rows[id].actor.get_ref()==a,"same actor representation aboard train")
 _aim_camera(bridge.rows[id].view);await _screen("officer-aboard")
 _check(_wait(func():return station.moving,45.),"ordinary doors close and train departs")
 _check(not bridge.rows.has(late_id) and bridge.missed_departure>0 and late.position.distance_to(door)<12.2 and g.strategy.soldiers.get(late_id)==late,"late officer did not board and never rides or teleports to destination")
 var before_shots:int=bridge.shots
 _check(_wait(func():return station.travel>=station.leg_seconds*.50,station.leg_seconds),"actual moving train halfway")
 _check(bridge.shots>before_shots,"officer actively engages the player during real train motion")
 _check(bridge.rows.has(id) and bridge.rows[id].view.get_parent()==station.train and bridge.rows[id].actor.get_ref()==a,"same ID in moving train")
 _aim_camera(bridge.rows[id].view);await _screen("officer-moving-train")
 _check(_wait(func():return station.current_stop.id==expected and station.train_open and station.door_slide>.85,station.leg_seconds+20.),"arrive at actual next station")
 print("DEST ",before,"=>",station.current_stop.id," foreign ",bridge._owner()," source ",t.owner)
 _check(bridge._owner()!=t.owner,"test reaches actual other-faction station")
 for i in 180:_step(.035)
 var shots:int=bridge.shots
 _check(_walk(Deck.surface(Vector2(0.,24.95),station.track_side)) and not station.boarding,"player alights into foreign territory")
 for i in 180:_step(.035)
 _check(bridge.rows.has(id) and bridge.rows[id].aboard and bridge.rows[id].view.get_parent()==station.train and bridge.shots==shots,"foreign platform not entered, no more firing, same officer still aboard")
 _aim_camera(bridge.rows[id].view);await _screen("officer-foreign-platform")
 _check(s.civic_law.level(t.owner)>0,"source jurisdiction warrant remains")
 print("PASSAGE/BOARDING ",checks," checks, ",failures," failures");quit(failures)

func _aim_camera(sprite:Node3D)->void:
 var target:=sprite.global_position+Vector3.UP*.15
 if station.camera.global_position.distance_to(target)<.3:return
 station.camera.look_at(target,Vector3.UP)
 station.yaw=station.camera.rotation.y-(station.train.rotation.y-Deck.heading(station.track_side) if station.boarding else 0.)
 station.pitch=station.camera.rotation.x
 station._advance(.001)

func _hub(row:Dictionary)->bool:
 var n:=0
 for line in g.transit_network.lines:
  if line.mode=="metro" and line.stop_ids.has(row.id):n+=1
 return n>1

func _walk_global(point:Vector2)->bool:
 var start:Vector2=station.get_global_rect().size*Vector2(.16,.47)
 _touch(start,true)
 for i in range(1100):
  var here:=Vector2(station.pose)+Vector2(station.hall_origin,0.)
  var delta:=point-here
  if delta.length()<.13:break
  var drag:=InputEventScreenDrag.new();drag.index=3;drag.position=start+delta.limit_length(minf(delta.length()*3.2,1.)).rotated(station.yaw)*54.
  root.push_input(drag,true);_step(.035)
 _touch(start,false)
 return (Vector2(station.pose)+Vector2(station.hall_origin,0.)).distance_to(point)<.16

func _boundary(row:Dictionary,owner:String)->bool:
 for line in g.transit_network.lines:
  if line.mode=="metro" and _boundary_dir(row,owner,line)!=0:return true
 return false

func _boundary_dir(row:Dictionary,owner:String,line:Dictionary)->int:
 var ix:int=line.stop_ids.find(row.id)
 if ix<0:return 0
 for d in [1,-1]:
  if ix+d<0 or ix+d>=line.stop_ids.size():continue
  var other:Dictionary=g.transit_network.stop(line.stop_ids[ix+d])
  var door:Vector2=other.get("street_entrance",other.position)
  var s=g.strategy.state
  if str(s.territories.get(s.key(Vector2i(door/800)),{}).get("owner",""))!=owner:return d
 return 0

func _step(dt:float)->void:
 station._advance(dt)
 g._physics_process(dt)

func _walk(point:Vector2,max_seconds:=25.0)->bool:
 var bounds:Rect2=station.get_global_rect()
 var start:=bounds.position+bounds.size*Vector2(.16,.47)
 _touch(start,true)
 for i in range(ceili(max_seconds/.035)):
  var target:=point-Vector2(station.pose)
  if target.length()<.15:break
  var delta:=target.limit_length(minf(target.length()*3.2,1.0)).rotated(station.yaw)
  var drag:=InputEventScreenDrag.new();drag.index=3;drag.position=start+delta*54.
  root.push_input(drag,true)
  _step(.035)
 _touch(start,false)
 return station.pose.distance_to(point)<=.16

func _wait(when:Callable,seconds:=100.0)->bool:
 for i in range(ceili(seconds/.035)):
  if when.call():return true
  _step(.035)
 return bool(when.call())
