extends SceneTree
# Real world, real player vehicle and Camera2D. No replacement camera.
const Game=preload("res://scripts/game.gd")
const Car=preload("res://scripts/transit/personal_car.gd")
var g
var checks:=0
var bad:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 checks+=1
 if not ok:bad+=1
 print("PASS " if ok else "FAIL ",label)
func step_camera(seconds:float,hz:int):
 for i in roundi(seconds*hz):g._step_drive_camera(1./hz)
func capture(name:String):
 if DisplayServer.get_name()=="headless" or OS.get_environment("BM_CAMERA_PROOF").is_empty():return
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("BM_CAMERA_PROOF")+"/"+name+".png")
func run():
 g=Game.new();root.add_child(g)
 var start:=Time.get_ticks_msec()
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()-start<80000:await process_frame
 if g.level==null or g.mode=="loading":quit(2);return
 g.mode="residence";g._confirm_residence("beaver-bank-127");g._close_home()
 for i in 4:await physics_frame
 var c:Car=g.personal_car
 var arrival:Vector2=c.position.move_toward(g.level.home_site.door,82.)
 g.player.position=arrival
 var ev:=InputEventKey.new();ev.keycode=KEY_E;ev.physical_keycode=KEY_E;ev.pressed=true;g._input(ev)
 check(c.driving,"board actual car through E")
 c.set_physics_process(false)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 var base:float=g.camera_zoom()
 check(is_equal_approx(g.camera.zoom.x,base),"parked uses chosen preset")
 await capture("parked")
 c.speed=c.top_speed()
 g.player.velocity=Vector2.RIGHT*c.top_speed()
 g.level.stream_at(g.player.position,true)
 check(g.level.loaded.size()<=32 and g.level.loaded.size()>=4,"bounded streaming; total "+str(g.level.loaded.size()))
 step_camera(.4,60)
 check(g.drive_camera_scale<.80 and g.drive_camera_scale>.55,"zoom transitions, not instant")
 step_camera(2.,60)
 await capture("speed")
 var fast:float=g.camera.zoom.x
 check(fast/base>=.49 and fast/base<.56,"full speed widens view at least 78% per axis")
 var ratios:Array[float]=[]
 for speed:float in [0.,110.,300.,500.,800.,1000.,1145.]:
  c.speed=speed;ratios.append(g.drive_camera_target())
 check(ratios[0]==1.0 and ratios[1]>.95 and ratios[-1]==.49,"stationary/slow reverse remain close; highway twice as wide")
 check(ratios[2]<ratios[1] and ratios[3]<ratios[2] and ratios[4]<ratios[3] and ratios[5]<ratios[4] and ratios[6]<ratios[5],"strictly progressive speed-based zoom")
 c.speed=c.top_speed()
 check(absf(g.view_world_half().x*2.*fast-g.get_viewport_rect().size.x)<.01,"actual visible area used by culling")
 var half:Vector2=g.view_world_half()
 check(g.level.camera_rect_ready(Rect2(g.camera.get_screen_center_position()-half,half*2.)),"expanded view has all chunks published")
 g.drive_camera_scale=1.;g.update_camera_zoom()
 step_camera(.4,30)
 var at30:float=g.drive_camera_scale
 g.drive_camera_scale=1.;g.update_camera_zoom()
 step_camera(.4,60)
 check(absf(at30-g.drive_camera_scale)<.00001,"30/60 Hz identical zoom progression")
 c.speed=0.;g.player.velocity=Vector2.ZERO
 var previous:float=g.drive_camera_scale
 step_camera(.1,60)
 check(g.drive_camera_scale>previous and g.drive_camera_scale<1.,"braking eases in")
 step_camera(2.,60)
 check(is_equal_approx(g.camera.zoom.x,g.camera_zoom()),"stopped returns exactly to normal")
 g.level.stream_at(g.player.position,true)
 check(g.level.loaded.size()<=9,"stopped releases camera-only chunks")
 c.speed=-Car.MAX_REVERSE
 check(g.drive_camera_target()>.95,"slow reversing remains close")
 c.speed=0.;g.drive_camera_scale=.49;g.update_camera_zoom()
 c.leave();step_camera(2.,60)
 print("exit state ",c.driving," zoom ",g.drive_camera_scale," actual ",g.camera.zoom.x," base ",base)
 check(not c.driving and g.drive_camera_scale==1. and is_equal_approx(g.camera.zoom.x,base),"exit restores pedestrian scale")
 print("VEHICLE_CAMERA ",checks-bad,"/",checks)
 quit(1 if bad else 0)
