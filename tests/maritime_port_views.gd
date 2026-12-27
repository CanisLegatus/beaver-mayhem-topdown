extends SceneTree
const Lab=preload("res://scripts/jobs/maritime/lab.gd")
var folder:=""
func _initialize()->void:_test.call_deferred()
func snap(id:String)->void:
 for i in 3:await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_jpg(folder.path_join(id+".jpg"),.94)
func _test()->void:
 folder=OS.get_cmdline_user_args()[0]
 var l:=Lab.new();root.add_child(l)
 l.set_voyage({"port_id":"north-harbor-authority","campaign_berth":Vector2(103200.,-1360.),"campaign_terminal":Vector2(103200.,-914.),"sky_fraction":.97})
 l.begin(null,null);l.set_physics_process(false)
 if not l.actual_port:push_error("authored main-port asset integration not loaded");quit(1);return
 l.weather_mode=0;l._weather(.16)
 l.walker=Vector3(-.2,0.,1.95);l.yaw=2.96;l.pitch=-.10;l._render();l._ui()
 await snap("01-live-berth")
 l.walker=Vector3(-.60,0.,3.02);l.yaw=PI;l.pitch=-.07;l._render();l._ui()
 await snap("02-live-looking-ashore")
 l.camera.position=Vector3(-15.,10.5,-19.)
 l.camera.look_at(l.ship.to_global(Vector3(3.2,1.4,8.0)))
 await snap("03-shared-dock-review-camera")
 l.camera.position=Vector3(-18.5,13.2,69.0)
 l.camera.look_at(l.ship.to_global(Vector3(4.0,12.0,300.0)))
 await snap("04-authored-main-port-review-camera")
 print("ACTUAL PORT ",l.harbor.get_child_count()," linked berth ",l.voyage.campaign_berth)
 l.audio.stop_all();l.queue_free();await create_timer(.11).timeout;quit()
