extends "res://tests/district_pilot_walk.gd"
# Enter Willow Grove through the ordinary street HUD, use its actual hinged leaves,
# and check the same perspective projection through a physical aspect resize.
var play_area:=Rect2()
func _run()->void:
 Input.emulate_mouse_from_touch=true
 if DisplayServer.get_name()!="headless":RenderingServer.render_loop_enabled=false
 var args:=OS.get_cmdline_user_args()
 for arg:String in args:
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 if not capture_dir.is_empty():DirAccess.make_dir_recursive_absolute(capture_dir)
 root.content_scale_size=Vector2i(960,540)
 root.size=Vector2i(2048,921)
 g=Game.new();game=g;root.add_child(g);await process_frame
 var deadline:=Time.get_ticks_msec()+120000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if g.level==null or g.mode=="loading":_check(false,"native fixed campaign loads");quit(1);return
 var pick:Dictionary={}
 for row:Dictionary in g.transit_network.stops:
  if row.mode!="metro":continue
  var door:Vector2=row.get("street_entrance",row.position)
  var district:String=g.level.model.investigation.district(Vector2i(door/800.))
  if str(row.name)=="Willow Grove" or district=="Willow Grove" and str(row.get("faction",""))=="beaver":
   pick=row;break
 if pick.is_empty():
  for row:Dictionary in g.transit_network.stops:
   if row.mode=="metro" and str(row.get("faction",""))=="beaver":pick=row;break
 if pick.is_empty():_check(false,"beaver metro stop exists");quit(1);return
 g.resume();g.sound.muted=true;g.money=400;g.immortal=true;g.strategy.state.time=690.
 g.player.position=pick.get("street_entrance",pick.position);g.level.stream_at(g.player.position,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.;g._update_external_actions(true)
 await process_frame;await process_frame
 await _tap(g.view.hud.transit_button,"ordinary street entrance")
 station=g.separated
 if not is_instance_valid(station) or g.mode!="station":_check(false,"actual metro entered");quit(1);return
 station.set_process(false);camera_id=station.camera.get_instance_id()
 var room=station.gallery.authored
 print("ACTUAL STOP ",pick.name," family=",room.family," visible=",root.get_visible_rect())
 _check(room.family=="beaver","native beaver hall")
 await _aspect("wide entry",2048,921,true)
 station.yaw=PI;station._advance(.01)
 await _shot_wc("01-wide-entry")
 var r=room.parts.facilities.near.get_node_or_null("Craft_beaver_washroom")
 _check(is_instance_valid(r) and r.find_children("*","MeshInstance3D",true,false).size()==6,"six separate native washroom assemblies")
 await _look_drag()
 await _aspect("16:9 shrink",960,540,false)
 await _aspect("wide resize restored",2048,921,true)
 _check(_walk(Vector2(4.21,-4.35)),"actual movement reaches public toilet")
 _check(station._near_door()==0,"public toilet leaf is interactive")
 await _tap(station.action,"open public toilet")
 for i in 36:station._advance(.035)
 _check(absf(room.annex.leaves[0].a)>deg_to_rad(85.),"public door actually swung")
 _check(_walk(Vector2(6.10,-4.35)),"through public toilet door")
 _check(_walk(Vector2(6.80,-6.27)),"sink aisle remains walkable")
 _check(not station._can_move(Vector2(6.27,-7.11)),"washstand has bounded physical collision")
 _aim_and_update(Vector3(6.745,1.08,-7.31))
 await _shot_wc("02-wide-washstands")
 _check(_walk(Vector2(7.16,-6.15)),"walk up to cubicle")
 _check(station._near_door()==2,"cubicle leaf is interactive")
 await _tap(station.action,"open cubicle")
 for i in 36:station._advance(.035)
 _check(absf(room.annex.leaves[2].a)>deg_to_rad(85.),"cubicle door actually swung")
 _check(_walk(Vector2(8.92,-6.15)),"walk into cubicle with real touch and door collision")
 _check(not station._can_move(Vector2(10.1,-6.19)),"porcelain body has bounded physical collision")
 _aim_and_update(Vector3(10.16,.60,-6.23))
 await _shot_wc("03-wide-cubicle")
 _check(_walk(Vector2(7.12,-6.15)) and _walk(Vector2(6.15,-4.35)) and _walk(Vector2(4.1,-4.35)),"leave both opened doors normally")
 _check(_walk(Vector2(0.,.1)) and _walk(Vector2(-3.55,-1.23)),"walk to station cashier")
 # Test the normal ticket and platform path. Determine the physical offered track.
 station._feedback();g.view.refresh_values();g.view.hud.refresh(0.)
 print("FARE before: ",station.pose," ",station.field_action_text()," ",station.line.get("id","")," $",g.money)
 await _tap(station.action,"buy fare")
 station._advance(.05)
 if not station.ticket:
  print("Touch did not buy fare on this station; try the supported keyboard action for viewport continuation")
  var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;root.push_input(e,true)
  station._advance(.05)
 _check(station.ticket and g.money==392,"real paid fare")
 print("FARE after: ",station.ticket," $",g.money," direct:",station.has_direct_link)
 for goal:Vector2 in [Vector2(0.,.1),Vector2(0.,4.7),Vector2(0.,20.1)]:
  var moved:=_walk(goal)
  _check(moved,"paid descent checkpoint "+str(goal)+" got "+str(station.pose))
 if station.ticket:
  await _aspect("wide platform",2048,921,true)
  await _shot_wc("04-wide-platform")
  var open:=_wait(func():return station.train_open and station.door_slide>.92,85.)
  _check(open,"real scheduled doors opened")
  if open:
   var side:int=station.track_side
   if await _go_platform(side) and _walk(Deck.surface(Vector2(0.,28.70),side)) and station.boarding:
    await _aspect("wide onboard",2048,921,true)
    await _shot_wc("05-wide-train")
   else:_check(false,"real moving player boarded")
 g._close_separate()
 g.view.refresh_values()
 _check(g.view.panel.size.is_equal_approx(Vector2(960,540)),"return to legacy 960×540 menu layout")
 print("METRO WIDE AND WC ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)

func _aspect(label:String,w:int,h:int,safe:bool)->void:
 root.size=Vector2i(w,h)
 for i in 3:await process_frame
 var viewport:=root.get_visible_rect()
 var area:=Rect2(viewport.position+Vector2(46,8),viewport.size-Vector2(63,15)) if safe else viewport
 for i in 2:await process_frame
 g.view._layout_panel(viewport,area);g.view.hud.layout(area)
 var rect:Rect2=station.get_global_rect()
 var wrap:SubViewportContainer=station.get_child(0)
 var vp:SubViewport=wrap.get_child(0)
 var cam:Camera3D=station.camera
 var center:Vector2=Vector2(vp.size)*.5
 var aim:=cam.global_position-cam.global_basis.z*9.
 var ray:=cam.project_ray_normal(center)
 var pixels_ok:bool=root.size==Vector2i(w,h)
 _check(pixels_ok,label+" physical window size")
 _check(rect.size.distance_to(viewport.size)<.6 and rect.position.distance_to(viewport.position)<.6,label+" no centred 16:9 panel")
 _check(Vector2(vp.size).distance_to(viewport.size)<1.9 and absf(float(vp.size.x)/vp.size.y-float(w)/h)<.012,label+" actual rendered camera aspect, not stretch")
 _check(cam.unproject_position(aim).distance_to(center)<.03 and ray.dot(-cam.global_basis.z)>.99999,label+" centred optical ray")
 var marker:Label=station.get_node("MetroReticle")
 _check(marker.get_global_rect().get_center().distance_to(viewport.get_center())<1.6,label+" visible reticle aligned with optical centre")
 if safe:
  var hud:Rect2=g.view.hud.get_global_rect()
  _check(area.grow(.5).encloses(hud) and rect.size.x>hud.size.x,label+" HUD inside asymmetric safe area, world stays full")
 play_area=area
 print("ASPECT ",label,": pixels=",root.size," logical=",viewport.size," 3D=",vp.size," safe=",area)

func _look_drag()->void:
 var old_yaw:float=station.yaw;var old_pitch:float=station.pitch
 var point:=play_area.position+play_area.size*Vector2(.71,.48)
 _touch(point,true,9)
 var drag:=InputEventScreenDrag.new();drag.index=9;drag.position=point+Vector2(65,-29);drag.relative=drag.position-point
 root.push_input(drag,true)
 _touch(drag.position,false,9);station._advance(.01)
 _check(absf(wrapf(station.yaw-old_yaw,-PI,PI))>.12 and absf(station.pitch-old_pitch)>.04,"right-side native look drag keeps both axes")
 _check(station.camera.get_instance_id()==camera_id,"aspect resize doesn't replace camera")

func _aim_and_update(target:Vector3)->void:
 var delta:Vector3=target-station.camera.global_position
 station.yaw=atan2(-delta.x,-delta.z)
 station.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
 station._advance(.01)

func _shot_wc(filename:String)->void:
 if capture_dir.is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 RenderingServer.render_loop_enabled=false
 _check(img.get_size()==Vector2i(2048,921) and img.save_jpg(capture_dir+"/"+filename+".jpg",.94)==OK,"native wide screenshot "+filename)
