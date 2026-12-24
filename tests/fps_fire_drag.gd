extends "res://tests/unified_3d.gd"
## Real campaign → physical basement and metro, using only live HUD input.
const FIRE:=4
const MOVE:=1
func drag(from:Vector2,to:Vector2,id:int)->void:
 var e:=InputEventScreenDrag.new()
 e.index=id;e.position=to;e.relative=to-from
 root.push_input(e,true)

func cancel_finger(at:Vector2,id:int)->void:
 var e:=InputEventScreenTouch.new()
 e.index=id;e.position=at;e.pressed=false;e.canceled=true
 root.push_input(e,true)

func acquire_move()->Vector2:
 var thumb:Vector2=h.get_global_transform_with_canvas()*h.stick_home(false)
 finger(thumb,true,MOVE)
 drag(thumb,thumb+Vector2(0,-32),MOVE)
 ck(game.controls.left_id==MOVE and game.controls.movement.length()>.3,"second finger owns walking independently")
 return thumb+Vector2(0,-32)

func burst(room:Control,label:String,metro:bool)->void:
 refresh();await settle()
 var thumb:=acquire_move()
 var button:=pt("primary")
 var yaw0:float=room.yaw
 var pitch0:float=room.pitch
 var pos0:Vector2=room.pose if metro else room.at
 finger(button,true,FIRE)
 var bridge=game.station_pursuit if metro else null
 var last_cd:float=game.player.cooldown if metro else room.cooldown
 ck(a.aiming_id==FIRE and a.fps_touch_room!=null and last_cd>0.,label+" starts on press with ordinary fire cooldown")
 ck(is_equal_approx(room.yaw,yaw0) and is_equal_approx(room.pitch,pitch0),label+" press does not jump the reticle")
 var native_projectile:bool=(is_instance_valid(bridge) and not bridge.bolts.is_empty()) if metro else room.log_fx.visible
 ck(native_projectile,label+" launches an actual projectile effect")
 var shot_count:=1
 var entered_control:=false
 var p:=button
 for tick in 78:
  if tick<28:
   var to:=p+Vector2(-9,-1.2)
   drag(p,to,FIRE);p=to
  if tick==5:await snap(label+"-held")
  await physics_frame
  var cd:float=game.player.cooldown if metro else room.cooldown
  if cd>last_cd+.09:shot_count+=1
  last_cd=cd
  if tick==35:entered_control=game.controls.left_id==MOVE and game.controls.movement.length()>.3
 ck(p.distance_to(button)>a.shoulder*1.65 and a.aiming_id==FIRE,label+" fire survives drag far outside existing button")
 ck(absf(wrapf(room.yaw-yaw0,-PI,PI))>.8 and absf(room.pitch-pitch0)>.07,label+" same firing finger steers yaw and pitch")
 var moved:Vector2=(room.pose if metro else room.at)-pos0
 ck(entered_control and moved.length()>.15,label+" walks while holding and turning")
 ck(shot_count>=3,label+" launches at least three shots before release: "+str(shot_count))
 var release:Vector2=h.pause_button.get_global_rect().get_center()
 drag(p,release,FIRE)
 finger(release,false,FIRE)
 ck(a.aiming_id==-99 and a.fps_touch_room==null and not a.is_physics_processing(),label+" release over a different HUD control ends fire without activating it")
 ck(game.controls.left_id==MOVE,label+" releasing fire does not release movement")
 finger(thumb,false,MOVE)
 var after:float=game.player.cooldown if metro else room.cooldown
 var clean:=true
 for i in 45:
  await physics_frame
  var cd:float=game.player.cooldown if metro else room.cooldown
  if cd>after+.03:clean=false
  after=cd
 ck(clean and after<=.001 and game.controls.left_id<0,label+" no extra release-shot or stuck trigger")
 finger(button,true,FIRE);cancel_finger(button,FIRE)
 ck(a.fps_touch_room==null and not a.is_physics_processing(),label+" cancelled touch also ends fire")
 await settle()

func run()->void:
 Input.emulate_mouse_from_touch=true
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):capture=arg.get_slice("=",1)
 root.size=Vector2i(960,540);root.content_scale_size=root.size
 game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
 await settle()
 var deadline:=Time.get_ticks_msec()+120000
 while (game.level==null or game.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(game.player):ck(false,"shipped campaign started");quit(1);return
 game.resume();game.immortal=true;game.sound.muted=true
 game.world.process_mode=Node.PROCESS_MODE_DISABLED;game.set_process(false);game.view.set_process(false)
 h=game.view.hud;a=h.arc
 if game.level.home_site.is_empty():ck(false,"home exists");quit(1);return
 game.player.position=game.level.home_site.door;game.level.stream_at(game.player.position,true)
 game.camera.reset_smoothing();refresh();await settle()
 tap(pt("mode"));await settle();refresh()
 tap(pt("context"));await settle();refresh()
 if game.mode!="home" or not is_instance_valid(game.home_room):ck(false,"real home entry");quit(1);return
 var home=game.home_room
 var entry:Vector2=home.avatar
 home.avatar=home.cell_center(home.cellar_hatch_cell());refresh();await settle()
 tap(pt("context"));await settle();refresh()
 if not is_instance_valid(home.cellar):ck(false,"real basement entrance");quit(1);return
 var sump:Control=home.cellar
 tap(pt("context"));await settle();refresh()
 var lift_deadline:=Time.get_ticks_msec()+20000
 for i in 3000:
  await physics_frame
  if not sump.lift_mode or Time.get_ticks_msec()>=lift_deadline:break
  if DisplayServer.get_name()=="headless" and not sump.maze_ready and sump.build_phase<=1:OS.delay_msec(2)
 if sump.lift_mode:ck(false,"real lift loaded");quit(1);return
 await burst(sump,"cellar",false)
 finger(pt("primary"),true,FIRE)
 home._close_cellar()
 await physics_frame;await physics_frame
 ck(a.fps_touch_room==null and not a.is_physics_processing(),"closing the held-fire scene drops ownership")
 finger(pt("primary"),false,FIRE)
 home.avatar=entry;refresh();await settle()
 tap(pt("context"));await settle();refresh()
 if game.mode!="playing":ck(false,"home exit");quit(1);return
 var stop:Dictionary={}
 for row in game.transit_network.stops:
  if row.mode=="metro":stop=row;break
 if stop.is_empty():ck(false,"real station exists");quit(1);return
 game.player.position=stop.get("street_entrance",stop.position);game.level.stream_at(game.player.position,true);game.external_action_age=0.;game._update_external_actions(true);refresh();await settle()
 tap(h.transit_button.get_global_rect().get_center());await settle();refresh()
 if game.mode!="station":ck(false,"real station entry");quit(1);return
 var station:Control=game.separated
 await burst(station,"metro",true)
 var button:=pt("primary")
 finger(button,true,FIRE)
 game.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 ck(a.fps_touch_room==null and not a.is_physics_processing(),"focus loss cancels a held touch")
 finger(button,false,FIRE)
 game.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 for i in 45:await physics_frame
 # Confirm this is a fresh shot, not the cooldown left by the touch above.
 ck(game.player.cooldown<=.001,"idle before mouse test")
 for down in [true,false]:
  var event:=InputEventMouseButton.new()
  event.position=button;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down
  root.push_input(event,true)
  if down:ck(a.fps_touch_room==null and game.player.cooldown<=.001,"real mouse keeps previous release-to-fire behavior")
 ck(game.player.cooldown>0.,"legacy real-mouse tap still fires")
 game._close_separate()
 print("FPS FIRE-DRAG ",count-failures,"/",count);quit(1 if failures else 0)
