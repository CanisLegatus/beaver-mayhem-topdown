extends SceneTree
const Game=preload("res://scripts/game.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
var g
var fails:=0
var count:=0
func check(ok:bool,label:String):
 count+=1
 if not ok:fails+=1
 print("PASS " if ok else "FAIL ",label)
func _initialize():run.call_deferred()
func press(k):
 var ev:=InputEventKey.new();ev.keycode=k;ev.physical_keycode=k;ev.pressed=true;g._input(ev)
func shot(label:String):
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var image=root.get_texture().get_image()
 if image!=null and not image.is_empty():print("SHOT ",label," ",image.save_png("/tmp/beaver-combined-2412/visual/"+label+".png"))
func run():
 root.size=Vector2i(960,540);root.gui_embed_subwindows=true
 g=Game.new();root.add_child(g);await process_frame
 while not is_instance_valid(g.level) or g.mode=="loading":await process_frame
 g.mode="residence";g._confirm_residence("beaver-bank-127");g._close_home()
 for i in 5:await physics_frame
 var c=g.personal_car;var rt=g.strategy;var s=rt.state
 var row:Dictionary={};var d:=INF
 for v in s.fleet.vehicles.values():
  if v.has("station") and v.faction=="beaver" and g.player.position.distance_to(v.position)<d:row=v;d=g.player.position.distance_to(v.position)
 var vid:String=row.id;var f:String=row.faction;var original:Vector2=c.position
 g.player.position=row.position+Vector2(45,0);g.level.stream_at(g.player.position,true);g.camera.reset_smoothing();g.camera.force_update_scroll();rt.update_transport()
 await physics_frame
 if not rt.vehicle_nodes.has(vid):check(false,"native vehicle available");quit(1);return
 var node=rt.vehicle_nodes[vid];print("STA ",vid," ",row.home," model=",row.model)
 check(c._service_available(node,row),"native unoccupied police car available")
 var occupied:Array=row.passengers
 row.passengers=["test-blocked"];check(not c._service_available(node,row),"occupied car not claimable");row.passengers=occupied
 node.velocity=Vector2(50,0);check(not c._service_available(node,row),"moving police car not claimable");node.velocity=Vector2.ZERO
 print("TARGET ",c._target(true))
 press(KEY_E);check(g.mode=="ride_confirm","native E checks service car theft")
 if not is_instance_valid(c.pending_dialog):quit(1);return
 await shot("01-confirm-service")
 c.pending_dialog.get_ok_button().pressed.emit()
 check(c.driving and c.current_id=="fleet:"+vid and row.status=="Leased" and not rt.vehicle_nodes.has(vid) and row.passengers.is_empty() and c.parked.owned.at==original,"atomic lease with correct fleet ID and no duplicate")
 await shot("02-leased-service")
 check(s.civic_law.level(f)==1 and not s.fleet.available(row.home,"infantry").has(row),"real warrant; dispatcher cannot double-assign")
 # Proof fixture places the legitimately leased service car on its own
 # precinct's road entry. All acceleration and steering below use the native HUD.
 var road:Vector2=s.civic_sites[row.home].police.road_entry
 var start:=road
 var heading:=0.
 for angle in range(16):
  var h:=TAU*angle/16.
  var free:=true
  for i in [0.,40.,80.,120.]:
   if g.level.blocked(road+Vector2.from_angle(h)*i,28.):free=false;break
  if free:heading=h;break
 c.position=start;c.rotation=heading;c.speed=0.;c.velocity=Vector2.ZERO;c._reset_dynamics()
 g.player.position=start;g.level.stream_at(start,true);g.camera.reset_smoothing();g.camera.force_update_scroll()
 for i in 8:await physics_frame
 await shot("01-turn-start")
 var before:float=c.rotation
 await touch("gas",true,12)
 for i in 28:await physics_frame
 await touch("left",true,13)
 for i in 36:await physics_frame
 await shot("02-turn-mid")
 for i in 20:await physics_frame
 await touch("left",false,13);await touch("gas",false,12)
 await shot("03-turn-end")
 print("NATIVE STEER displacement ",c.position-start," yaw ",rad_to_deg(wrapf(c.rotation-before,-PI,PI))," speed ",c.speed," lateral ",c.lateral_speed)
 check(c.position.distance_to(start)>30. and absf(wrapf(c.rotation-before,-PI,PI))>.12,"actual touch steering rotates and moves the combined vehicle")
 check(c.current_id=="fleet:"+vid and s.civic_law.level(f)>0,"law and service identity remain while driving")
 quit(0 if fails==0 else 1)

func touch(key:String,on:bool,id:int)->void:
 var hud=g.personal_car.hud
 var q:Vector2=hud.get_global_transform_with_canvas()*hud.regions[key].get_center()
 var event:=InputEventScreenTouch.new()
 event.index=id;event.pressed=on;event.position=q
 root.push_input(event,true)
 await process_frame
