extends "res://tests/district_pilot_walk.gd"
## Real street button, five actual owners, five authored doors, fare, downstairs and the train.
## Optional capture=/directory with a graphical Godot process records the real player viewport.
var style:="beaver"
func run_door(name_:String,point:Vector2,through:Vector2)->bool:
 var idx:=-1
 for i in station.gallery.authored.annex.leaves.size():
  if station.gallery.authored.annex.leaves[i].node.name==name_:idx=i
 if idx<0:return false
 var leaf:Dictionary=station.gallery.authored.annex.leaves[idx]
 if not _walk(point):print("Cannot reach door handle ",name_," ",station.pose);return false
 station._advance(.085)
 var closed_solid:bool=not station._can_move(Vector2(leaf.p.x,leaf.p.y+leaf.width*.50))
 _check(closed_solid,name_+" closed leaf solid")
 _check(station._near_door()==idx and station.action.visible,name_+" live action target and button")
 if station._near_door()!=idx:return false
 await process_frame # finger release from walking must reach the native input pipeline
 station._advance(.005)
 var rect:Rect2=station.action.get_global_rect()
 _check(station.action.is_visible_in_tree() and not station.action.disabled and root.get_visible_rect().grow(.5).encloses(rect),name_+" native touch target fits")
 var at:Vector2=rect.get_center()
 _touch(at,true,3);await process_frame
 print("DOOR_LATCH press id=",station.door_touch_id," target=",station.door_touch_target," expected=",idx," shown=",station.door_action_index," pose=",station.pose)
 _touch(at,false,3);await process_frame
 print("DOOR_LATCH release goal=",leaf.goal," id=",station.door_touch_id," pose=",station.pose)
 for i in 36:station._advance(.035)
 print("DOOR_LATCH angle=",leaf.a," blocked=",leaf.blocked)
 var opened:bool=absf(leaf.a)>deg_to_rad(85.)
 _check(opened,name_+" opens continuously on fitted hinge")
 var moved:=_walk(through)
 _check(moved,name_+" real character fits through the open door")
 return opened and moved

func _run()->void:
 Input.emulate_mouse_from_touch=true;root.size=Vector2i(960,540)
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("style="):style=arg.trim_prefix("style=")
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=");DirAccess.make_dir_recursive_absolute(capture_dir)
 g=Game.new();game=g;root.add_child(g);await process_frame
 var until:=Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null or g.mode=="loading":_check(false,"missing fixed world");quit(1);return
 var pick:Dictionary={}
 for row in g.transit_network.stops:
  if row.mode!="metro":continue
  var owner:=str(row.get("faction",""))
  if owner.is_empty() and row.has("cell"):owner=str(g.level.model.owner_at(row.cell))
  if (owner==style or style=="neutral" and owner not in ["beaver","redneck","spacex","outcast"]) and not row.get("street_entrance",row.position)==Vector2.ZERO:
   pick=row;break
 # Outcasts have no founding territory on this map. Use the same province capture used by the game.
 if pick.is_empty() and style=="outcast":
  for row in g.transit_network.stops:
   if row.mode=="metro" and str(row.get("faction",""))=="redneck":pick=row;break
  if not pick.is_empty():
   g.strategy.state.change_owner(str(pick.get("province",pick.zone)),"outcast",true)
 if pick.is_empty():_check(false,"no station for owner "+style);quit(1);return
 g.resume();g.money=400;g.sound.muted=true;g.strategy.state.time=690.
 var street:Vector2=pick.get("street_entrance",pick.position)
 g.player.position=street;g.level.stream_at(street,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames();await _tap(g.view.hud.transit_button,"ordinary street entrance");await _frames();station=g.separated
 if not station:_check(false,"real station missing");quit(1);return
 station.set_process(false);camera_id=station.camera.get_instance_id()
 var room=station.gallery.authored
 print("ACTUAL STOP ",pick.name," requested ",style," actual ",room.family if room else "MISSING")
 _check(room!=null and station.gallery.authored_enabled,"authored production architecture installed by normal scene")
 if not room:quit(1);return
 _check(room.family==style,"style follows actual station holdings")
 _check(room.parts.size()>=15 and room.annex.leaves.size()==5 and room.lamps.size()>0 and room.lamps.size()<=6,"sections, hinges and mobile lamp budget")
 for id in ["entry","shaft","platform","facilities","bridge","city","interchange","interchange_west","shutter_east","shutter_west","direct"]:
  var section:Dictionary=room.parts.get(id,{})
  _check(not section.is_empty() and section.near!=null and section.far!=null,id+" both authored detail levels")
 station.yaw=2.5;station._advance(.01);await _screen(style+"-entry")
 _check(_walk(Vector2(2.7,-4.35)),"upper hall")
 var public_ok:=await run_door("wc",Vector2(4.21,-4.35),Vector2(6.25,-4.35))
 if not public_ok:print("WC failed at ",station.pose);quit(1);return
 var cubicle_ok:=await run_door("cubicle_a",Vector2(7.16,-6.15),Vector2(8.9,-6.15))
 if not cubicle_ok:print("Cubicle failed at ",station.pose);quit(1);return
 station.yaw=PI*.5;station._advance(.01);await _screen(style+"-cubicle")
 _check(_walk(Vector2(7.10,-6.15)) and _walk(Vector2(7.10,-4.20)),"walk to second cubicle")
 if not await run_door("cubicle_b",Vector2(7.12,-4.20),Vector2(8.9,-4.20)):quit(1);return
 # Walk via middle of both door leaves, never force a scene position.
 _check(_walk(Vector2(7.10,-4.20)) and _walk(Vector2(6.0,-4.35)) and _walk(Vector2(4.15,-4.35)),"return via both open leaves")
 _check(_walk(Vector2(4.,.95)),"staff door approach")
 var staff_ok:=await run_door("staff",Vector2(4.12,.95),Vector2(6.2,.95))
 if not staff_ok:print("Staff failed at ",station.pose);quit(1);return
 # Photos inside real staff room, after operating its working door, with actual scene lights.
 var exhibit={"beaver":Vector3(7.55,.89,-.88),"redneck":Vector3(9.58,1.08,-1.0),"spacex":Vector3(6.96,1.44,-.90),"outcast":Vector3(7.10,.99,3.33),"neutral":Vector3(6.73,.28,3.22)}
 var obj:Vector3=exhibit[style]
 var cam:Camera3D=station.camera
 var snap:=cam.transform
 cam.global_position=obj+Vector3(.34,.48,-1.53 if obj.z>0 else 1.53)
 cam.look_at(obj);room.update_camera(cam)
 await _screen(style+"-furniture")
 cam.transform=snap
 _check(_walk(Vector2(7.65,2.35)),"janitor door approach")
 if not await run_door("janitor",Vector2(7.78,2.35),Vector2(9.30,2.35)):quit(1);return
 _check(_walk(Vector2(7.70,2.35)) and _walk(Vector2(6.2,.95)) and _walk(Vector2(4.1,.95)) and _walk(Vector2(0.,.1)) and _walk(Vector2(-3.55,-1.23)),"walk out of annex to real cashier")
 await _tap(station.action,"fare")
 _check(station.ticket and _walk(Vector2(0.,.1)) and _walk(Vector2(0.,4.7)) and _walk(Vector2(0.,20.1)),"physical paid descent")
 station.yaw=PI-.48;station._advance(.01);await _screen(style+"-platform")
 var start:int=station.gallery.riders.boarded+station.gallery.riders.alighted
 for i in 3200:
  station._advance(.035)
  if station.train_open and station.door_slide>.85 and station.gallery.riders.boarded+station.gallery.riders.alighted>start+1:break
 _check(station.gallery.riders.boarded+station.gallery.riders.alighted>start,"physical train exchange with modeled art active")
 await _screen(style+"-train")
 var found=null
 for step in range(6000):
  for service in [station.gallery.vehicle,station.gallery.other_vehicle]:
   if service.faction!=style or not is_instance_valid(service.body) or not service.body.is_visible_in_tree() or absf(service.body.global_position.x)>48.:continue
   var current_car:Node3D=service.body.get_node_or_null("Car2")
   if current_car and current_car.visible:found=current_car;break
  if found:break
  station._advance(.085)
  if step%60==0:await process_frame
 if found:
  var eye:Camera3D=station.camera
  eye.global_position=found.to_global(Vector3(5.15,1.52,.12));eye.look_at(found.to_global(Vector3(-3.55,1.30,-.30)));await _screen(style+"-cabin-wide")
  eye.global_position=found.to_global(Vector3(-1.83,1.63,-.69));eye.look_at(found.to_global(Vector3(-2.51,2.035,-2.047)));await _screen(style+"-rack")
  print("VERIFIED WAGON ",style," ",found.global_position)
 else:print("NO MATCHING PASSENGER SERVICE ",style)
 print("AUTHORED ",style,": ",checks," checks, ",failures," failures");quit(failures)
