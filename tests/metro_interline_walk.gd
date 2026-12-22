extends "res://tests/district_pilot_walk.gd"
## Follow ordinary service-generated transfers as a player, not a waypoint
## injection into an NPC. -- hub-index=0..10. Check all neighboring halls both ways.
const Hall=preload("res://scripts/transit/metro_interchange.gd")
func _world(r:Dictionary)->Vector2:return Vector2(station.gallery.origin,0.)+Vector2(r.p)
func _player_world()->Vector2:return Vector2(station.gallery.origin,0.)+Vector2(station.pose)
func _step_to(to:Vector2,dt:float)->void:
 var d:Vector2=to-_player_world()
 var local:=d.limit_length(minf(d.length()*2.2,1.)).rotated(station.yaw)
 station.stick=local
 # The same control field and collision walker as the on-screen joystick.
 station._advance(dt);station.stick=Vector2.ZERO

func _observe(sign_x:int)->bool:
 var flow=station.gallery.riders.flow
 var halls:Array=station.services_plan.halls
 var start:int=station.services_plan.hall
 var from:String=halls[start].id;var to:String=halls[start+sign_x].id
 const DT:=1./30.
 if not await _go_platform(0):return false
 if not _walk(Vector2(0.,20.05)) or not _walk(Vector2(sign_x*16.1,20.05)):return false
 var r:Dictionary={}
 for step in 14200:
  station._advance(DT)
  for w in flow.walkers:
   if w.state=="transfer" and w.other_hall==str(station.current_stop.id)+":"+to and w.portal_sign==sign_x and w.p.x*sign_x>13.4 and w.p.x*sign_x<16.0 and absf(w.p.y-20.05)<.30:
    r=w;break
  if not r.is_empty():break
 if r.is_empty():print("No naturally entering ",from," → ",to);return false
 var initial_origin:float=station.gallery.origin
 var last:=_world(r)
 var ident:int=r.id;var skin:String=r.look
 var count_at_start:int=station.handover_count
 var max_step:=0.;var breaks:=0;var bad_mouth:=0;var gaps:=0
 var heights:=Vector2(INF,-INF)
 var corners:=[false,false,false];var after:=false;var walking_frames:=0
 var trail:=PackedVector2Array([last])
 for step in 7000:
  var target:=trail[0]
  _step_to(target,DT)
  if not flow.residents.has(r):gaps+=1;break
  var world:=_world(r);var dx:float=(world.x-initial_origin)*sign_x
  var p:Vector2=world
  if r.ix<0 or r.layer!=0 or r.id!=ident or r.look!=skin:breaks+=1
  max_step=maxf(max_step,last.distance_to(world))
  if last.distance_to(world)>.008:walking_frames+=1
  last=world
  if p.distance_to(trail[-1])>.13:trail.append(p)
  if trail.size()>10:trail.remove_at(0)
  if dx>18 and dx<42 and p.y<16.1:
   var lane_ok:bool=(absf(dx-20.)<Hall.R or absf(dx-40.)<Hall.R or absf(p.y-Hall.Z)<Hall.R)
   if not lane_ok:bad_mouth+=1
   heights.x=minf(heights.x,r.xform.origin.y-r.h*.5);heights.y=maxf(heights.y,r.xform.origin.y-r.h*.5)
  if absf(dx-20.)<.85 and absf(p.y-10.)<.85:corners[0]=true
  if absf(dx-30.)<.85 and absf(p.y-10.)<.85:corners[1]=true
  if absf(dx-40.)<.85 and absf(p.y-10.)<.85:corners[2]=true
  if dx>37. and p.y>18 and station.services_plan.hall==start+sign_x:after=true
  if r.state=="wait" or r.state=="board":break
 var ok:bool=corners.all(func(b):return b) and after and gaps==0 and breaks==0 and max_step<.13 and walking_frames>300 and bad_mouth==0 and heights.x> -6.43 and heights.y< -6.31 and r.state in ["wait","board"] and r.line==to and int(station.handover_count)==count_at_start+1
 print("FOLLOW ",from," -> ",to," id=",ident," world max ",max_step," geometry errors ",bad_mouth," floor ",heights," corners ",corners," absent ",gaps," draw/ID ",breaks," frames ",walking_frames," final ",r.state,":",r.line," hall=",station.services_plan.hall," player ",station.pose," NPC ",r.p)
 return ok

func _run()->void:
 Input.emulate_mouse_from_touch=true;root.size=Vector2i(960,540)
 var index:=3
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("hub-index="):index=int(arg.trim_prefix("hub-index="))
 g=Game.new();game=g;root.add_child(g);await process_frame
 var until:=Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null or g.mode=="loading":_check(false,"missing world");quit(1);return
 var hubs:Array=[]
 for row in g.transit_network.stops:
  if row.mode!="metro":continue
  if g.transit_network.lines.filter(func(l):return l.mode=="metro" and l.get("service_class","")!="express" and row.id in l.stop_ids).size()>1:hubs.append(row)
 var pick:Dictionary=hubs[index]
 g.resume();g.money=400;g.sound.muted=true
 var street:Vector2=pick.get("street_entrance",pick.position)
 g.player.position=street;g.level.stream_at(street,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames();await _tap(g.view.hud.transit_button,"station via real street HUD");await _frames();station=g.separated
 if not station:_check(false,"entry");quit(1);return
 station.set_process(false);camera_id=station.camera.get_instance_id()
 _check(_walk(Vector2(0.,.1)) and _walk(Vector2(-3.55,-1.23)),"walk to cashier")
 await _tap(station.action,"fare")
 _check(station.ticket and _walk(Vector2(0.,.1)) and _walk(Vector2(0.,4.7)) and _walk(Vector2(0.,20.1)),"physical paid descent")
 for i in station.services_plan.hall:
  if not await _walk_to_service_hall(station.services_plan.halls[station.services_plan.hall-1].id):_check(false,"reach first branch");quit(1);return
 var edges:int=station.services_plan.halls.size()-1
 for side:int in [1,-1]:
  for i in edges:
   var passed:=await _observe(side)
   _check(passed,"continuous real resident in both mouths, in the middle and at the destination platform")
   if not passed:print("Stopped ",pick.name);quit(1);return
 print("RESULT ",pick.name,": ",checks," checks, ",failures," failures");quit(failures)
