extends SceneTree
const Lab=preload("res://scripts/jobs/maritime/lab.gd")
var folder:=""
func _initialize()->void:_test.call_deferred()
func snap(id:String)->void:
 for i in 3:await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_jpg(folder.path_join(id+".jpg"),.94)
func _test()->void:
 folder=OS.get_cmdline_user_args()[0]
 var l:=Lab.new();root.add_child(l);l.begin(null,null);l.set_physics_process(false)
 l.weather_mode=0;l._weather(.16)
 await snap("01-live-deck")
 l.camera.position=Vector3(-8.8,5.5,9.0)
 l.camera.look_at(l.ship.to_global(Vector3(0,1.8,-.4)))
 await snap("02-asset-orbit-debug")
 l.camera.position=Vector3(-9.8,4.0,-8.6)
 l.camera.look_at(l.ship.to_global(Vector3(0.,1.4,-.33)))
 await snap("03-bow-asset-orbit-debug")
 l.walker=Vector3(.32,0,-2.62);l.yaw=0.;l.pitch=-.22;l._render();l._ui()
 await snap("04-live-bridge")
 l.walker=Vector3(-.25,0.,.72);l.yaw=PI;l.pitch=-.34;l._render();l._ui()
 await snap("05-live-workdeck")
 l.audio.stop_all();l.queue_free();await create_timer(.11).timeout;quit()
