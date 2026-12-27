extends SceneTree
const Lab=preload("res://scripts/jobs/maritime/lab.gd")
var frames:=0
var folder:=""
func _initialize()->void:_test.call_deferred()
func _snap(name:String)->void:
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 if not image.is_empty():image.save_jpg(folder.path_join(name+".jpg"),.90)
func _test()->void:
 folder=OS.get_cmdline_user_args()[0]
 var l:=Lab.new();root.add_child(l);l.begin(null,null)
 l.set_physics_process(false)
 l.weather_mode=0;l._weather(.16)
 for i in 12:await process_frame
 await _snap("01-deck-at-berth")
 for i in 192:
  l.walk_local(Vector2(0,-1),1./60.)
  l.voyage.advance(1./60.);l._render()
  if i%5==0:
   l._ui()
   await _snap("frame-%04d"%frames);frames+=1
 l.yaw=0.;l.pitch=-.80;l._render();l._ui()
 await _snap("02-wheelhouse")
 for i in 19:
  l.walk_local(Vector2(.42,.42),.01667);l._render()
 var control:Vector3=Vector3(.28,1.66,-3.20)-l.camera.position
 l.yaw=atan2(-control.x,-control.z);l.pitch=atan2(control.y,Vector2(control.x,control.z).length());l._render()
 print("Focus before departure ",l._focus()," pose ",l.walker)
 if l._focus()=="helm":l.perform_action();l.perform_action()
 else:push_error("capture did not reach helm")
 l._throttle(.75)
 l.yaw=0.;l.pitch=-.04
 for i in 120:
  l.voyage.advance(.05);l._render()
  if i%3==0:
   l._ui()
   await _snap("frame-%04d"%frames);frames+=1
 await _snap("03-outbound")
 l._instrument("chart");await _snap("04-chart")
 l._instrument("sonar");await _snap("05-sonar")
 l._instrument("radar");await _snap("06-radar")
 l._instrument("gps");await _snap("07-gps")
 l._instrument("hide");l.weather_mode=2
 for i in 222:l.voyage.advance(.08)
 l._weather(.16)
 for i in 180:l.voyage.advance(.08)
 l._render();l._ui()
 for i in 12:await process_frame
 await _snap("08-storm")
 print("Capture frames: ",frames," actual state p=",l.voyage.p," fuel=",l.voyage.fuel," sea=",l.voyage.sea_state)
 l.audio.stop_all();l.queue_free();await create_timer(.11).timeout;quit()
