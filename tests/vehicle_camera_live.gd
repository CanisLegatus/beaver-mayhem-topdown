extends SceneTree
# Production Metropolis map, real PersonalCar/HUD/Camera2D and normal asynchronous
# stream. Only initial parked test position is placed on an actual main road.
const Game=preload("res://scripts/game.gd")
const Car=preload("res://scripts/transit/personal_car.gd")
const START:=Vector2(103000.,102020.)
var g
var c:Car
var checks:=0
var failures:=0
var max_loaded:=0
var max_wanted:=0
var min_zoom:=1.0
var max_jump:=0.0
var last_scale:=1.0
var speed_peak:=0.0
var max_lead:=0.0
var holes:=0
var frames:=0
var moved_cells:Dictionary={}
var pages_new:Dictionary={}
var initial_pages:Dictionary={}
func _initialize():run.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1
 print("PASS " if ok else "FAIL ",msg)
func key(code:Key)->void:
 var ev:=InputEventKey.new()
 ev.keycode=code;ev.physical_keycode=code;ev.pressed=true
 g._input(ev)
func touch(name:String,index:int,pressed:bool)->void:
 var h:Control=c.hud
 var ev:=InputEventScreenTouch.new()
 ev.index=index;ev.position=h.get_global_transform_with_canvas()*h.regions[name].get_center();ev.pressed=pressed
 g._input(ev)
func view_ready()->bool:
 var half:Vector2=g.view_world_half()
 return g.level.camera_rect_ready(Rect2(g.camera.get_screen_center_position()-half,half*2.))
func sample()->void:
 frames+=1;speed_peak=maxf(speed_peak,c.speed)
 var scale:float=g.drive_camera_scale
 min_zoom=minf(min_zoom,scale);max_jump=maxf(max_jump,absf(scale-last_scale));last_scale=scale
 max_lead=maxf(max_lead,g.camera.offset.length())
 max_loaded=maxi(max_loaded,g.level.loaded.size());max_wanted=maxi(max_wanted,g.level.previous_stream_keys.size())
 if not view_ready():
  holes+=1
  if holes<=12:print("MISSING frame=",frames," pos=",c.position," scale=",scale," center=",g.camera.get_screen_center_position()," loaded=",g.level.loaded.keys()," pending=",g.level.pending)
 moved_cells[Vector2i((c.position/800.).floor())]=true
 for page:Vector2i in g.level.loaded:
  if not initial_pages.has(page):pages_new[page]=true
 if frames%60==0:print("TRACE frame=",frames," pos=",c.position," speed=",c.speed," yaw=",rad_to_deg(c.rotation)," scale=",scale," loaded=",g.level.loaded.size()," wanted=",g.level.previous_stream_keys.size())
func frame()->void:
 await physics_frame
 await process_frame
 sample()
func run()->void:
 if OS.get_environment("XDG_DATA_HOME").is_empty():quit(2);return
 root.size=Vector2i(2048,921)
 g=Game.new();root.add_child(g)
 var start:=Time.get_ticks_msec()
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()-start<55000:await process_frame
 if g.level==null or g.mode=="loading":quit(2);return
 g.mode="residence";g._confirm_residence("beaver-bank-127");g._close_home()
 for i in 12:await process_frame
 c=g.personal_car
 ck(is_instance_valid(c) and c.visible and c.speed==0.0,"owned stationary car is present")
 c.position=START;c.rotation=0.;g.player.position=START+Vector2(0.,-58.)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 start=Time.get_ticks_msec()
 while (not view_ready() or not g.level.pending.is_empty() or Time.get_ticks_msec()-start<750) and Time.get_ticks_msec()-start<10000:await process_frame
 ck(view_ready() and g.level.pending.is_empty(),"normal streaming settled at actual roadway")
 ck(not g.level.blocked(c.position,31.) and c.can_board(),"road and shoulder valid")
 for p:Vector2i in g.level.loaded:initial_pages[p]=true
 key(KEY_E)
 for i in 3:await process_frame
 ck(c.driving and absf(c.speed)<.01 and is_equal_approx(g.drive_camera_scale,1.0),"stationary real cockpit starts at base zoom")
 touch("gas",1,true)
 ck(c.hud.axes()==Vector3(1.,0.,0.),"touch gas captured by production HUD")
 for i in 405:
  await frame()
  if c.position.x>105580. or not c.driving:break
 ck(speed_peak>380. and c.position.x>105450.,"real engine accelerated across boundaries")
 var heading:=c.rotation
 touch("right",2,true)
 for i in 8:await frame()
 var turn:=absf(c.rotation-heading)
 touch("right",2,false)
 touch("left",2,true)
 for i in 9:await frame()
 touch("left",2,false)
 ck(turn>.015 and absf(c.rotation-heading)<.18 and max_lead>25. and max_lead<=Car.MAX_CAMERA_LEAD+.1,"bounded lookahead through corrective steering")
 touch("gas",1,false)
 var brake_zoom:float=g.drive_camera_scale
 var brake_speed:=c.speed
 touch("brake",3,true)
 for i in 230:
  await frame()
  if c.speed<1.0 or not c.driving:break
 touch("brake",3,false)
 ck(brake_speed>380. and absf(c.speed)<1.0 and c.driving and g.drive_camera_scale>brake_zoom,"braking eases zoom in without engaging reverse")
 key(KEY_E)
 for i in 125:await frame()
 ck(not c.driving and is_equal_approx(g.drive_camera_scale,1.) and is_equal_approx(g.camera.zoom.x,g.camera_zoom()),"exit restores foot zoom exactly")
 ck(g.level.loaded.size()==9 and g.level.pending.is_empty(),"post-exit streamer releases expanded pages")
 ck(holes==0,"no missing visible chunks during motion, braking, exit; holes="+str(holes))
 ck(moved_cells.size()>=3 and pages_new.size()>=3,"normal async streamer publishes new pages across multiple chunk borders")
 ck(min_zoom<.94 and max_jump<.04,"gradual dynamic zoom measured every frame")
 ck(max_loaded>9 and max_loaded<=16 and max_wanted<=16,"loaded and wanted chunk budgets remain bounded")
 ck(c.hp==Car.HP and not g.player.dead,"collision-free roadmap drive")
 print("VEHICLE_CAMERA_LIVE ",checks-failures,"/",checks," size=",g.get_viewport_rect().size," pages_peak=",max_loaded," wanted_peak=",max_wanted," new=",pages_new.size()," cells=",moved_cells.keys()," min_zoom=",min_zoom," max_step=",max_jump," peak_speed=",speed_peak," no_hole_frames=",frames-holes,"/",frames)
 g.queue_free()
 await process_frame
 quit(1 if failures>0 else 0)
