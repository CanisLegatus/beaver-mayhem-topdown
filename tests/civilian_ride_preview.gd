extends SceneTree
const Game=preload("res://scripts/game.gd")
const Flow=preload("res://scripts/transit/street_traffic.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
var g
var failures:=0
var checks:=0
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1
 print("PASS " if ok else "FAIL ",label)
func _initialize():run.call_deferred()
func press(k):
 var ev:=InputEventKey.new();ev.keycode=k;ev.physical_keycode=k;ev.pressed=true;g._input(ev)
func run():
 var capture:=""
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture=arg.trim_prefix("capture=")
 if not capture.is_empty():
  root.content_scale_size=Vector2i(960,540);root.size=Vector2i(1280,720)
  root.gui_embed_subwindows=true
  RenderingServer.render_loop_enabled=false
 g=Game.new();root.add_child(g);await process_frame
 while not is_instance_valid(g.level) or g.mode=="loading":await process_frame
 g.mode="residence";g._confirm_residence("beaver-bank-127");g._close_home()
 for i in 5:await physics_frame
 var c=g.personal_car;var t=g.street_traffic;t.set_process(false)
 var p:Vector2=g.level.home_site.path
 var a=Flow.Car.new();a.token=t.next_token;t.next_token+=1;a.pos=p;a.skin=1;a.speed=0.;a.parked=true;t.cars.append(a)
 var f=c.jurisdiction(p);var s=g.strategy.state;s.civic_law.on_death()
 var own:Vector2=c.position;g.player.position=p+Vector2(4,0)
 press(KEY_E);check(g.mode=="ride_confirm" and not c.driving,"public E requests confirmation")
 if not is_instance_valid(c.pending_dialog):quit(1);return
 await process_frame;await process_frame
 for b:Button in [c.pending_dialog.get_ok_button(),c.pending_dialog.get_cancel_button()]:
  print("THEFT MODAL ",b.text," input size ",b.get_rect().size," minimum ",b.get_minimum_size())
  check(b.get_rect().size.y>=44. and b.get_rect().size.x>=120.,"actual confirmation button comfortable: "+b.text)
 if not capture.is_empty() and DisplayServer.get_name()!="headless":
  RenderingServer.render_loop_enabled=true
  await process_frame;await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(capture.path_join("08-car-confirm.png"))==OK,"actual native confirmation saved")
  RenderingServer.render_loop_enabled=false
 c.pending_dialog.get_cancel_button().pressed.emit();await process_frame
 check(g.mode=="playing" and t.cars.has(a) and s.civic_law.level(f)==0,"cancel keeps traffic and warrant")
 press(KEY_E);c.pending_dialog.get_ok_button().pressed.emit();await process_frame
 check(c.driving and not t.cars.has(a) and c.skin==1 and s.civic_law.level(f)==1 and c.parked.owned.at==own,"confirm atomically claims car and raises warrant once; owned stays parked")
 var key:String=c.current_id
 var snapshot=c.snapshot()
 check(snapshot.at==own and not snapshot.driving and snapshot.civilian_rides.selected==key and snapshot.civilian_rides.occupied,"owned and active identities serialized once")
 check(Save.new().save_game(g)==OK,"save through public slot")
 press(KEY_F9)
 if g.mode=="notice":g.resume()
 for i in 6:await physics_frame
 c=g.personal_car;t=g.street_traffic;t.set_process(false);s=g.strategy.state
 check(c.current_id==key and c.driving and c.parked.owned.at==own and s.civic_law.level(f)==1,"public F9 keeps same selected car, own car and existing warrant")
 print("STREET RIDE ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
