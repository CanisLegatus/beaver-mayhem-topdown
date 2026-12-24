extends SceneTree
# Native capture: scripted touch pedals on the actual world and owned car.
const Game=preload("res://scripts/game.gd")
const CROSS=Vector2(40350,102050)
var g
var c
var out:String
var held:Dictionary={}
func _initialize()->void:run.call_deferred()
func pedal(k:String,on:bool)->void:
 if held.get(k,false)==on:return
 held[k]=on
 var ev:=InputEventScreenTouch.new()
 ev.index=int({"gas":0,"brake":1,"right":2,"left":3}[k])
 ev.position=c.hud.get_global_transform_with_canvas()*c.hud.regions[k].get_center()
 ev.pressed=on
 g._input(ev)
func run()->void:
 root.size=Vector2i(960,540)
 out=OS.get_environment("DRIVE_FRAMES")
 g=Game.new();root.add_child(g);await process_frame
 while not is_instance_valid(g.level) or g.mode=="loading":await process_frame
 g.mode="residence";g._confirm_residence("lumber-pine-128");g._close_home()
 for i in 4:await physics_frame
 c=g.personal_car;g.player.position=c.position.move_toward(g.level.home_site.door,82.)
 if not c.can_board():printerr("board failed");quit(2);return
 c.toggle()
 var start:=CROSS+Vector2(-330,-15)
 c.position=start;c.rotation=0.;c.speed=0.;c._reset_dynamics()
 g.player.position=start;g.level.stream_at(start,true)
 g.camera.position_smoothing_enabled=false;g.camera.zoom=Vector2.ONE*.85;g.camera.reset_smoothing();g.camera.force_update_scroll()
 for i in 6:await physics_frame
 var phase:=0;var timer:=0.;var frames:=0;var max_speed:=0.;var hp0:float=c.hp
 var transitions:Array=[]
 for i in 420:
  var gas:=false;var brake:=false;var right:=false;var left:=false
  match phase:
   0:
    gas=c.speed<105.
    if c.position.x>CROSS.x-111.:phase=1;timer=0.
   1:
    gas=c.speed<104.;right=true
    if c.rotation>1.45:phase=2;timer=0.
   2:
    gas=c.speed<124.
    if timer>1.2:phase=3;timer=0.
   3:
    brake=true
    if c.speed< -12.:phase=4;timer=0.
   4:
    brake=true;right=true
    if timer>1.45:phase=5;timer=0.
   5:
    gas=c.speed<-.001
    if timer>1.25:phase=6;timer=0.
  if transitions.is_empty() or transitions[-1]!=phase:
   transitions.append(phase);print("STAGE ",phase," t=",i/30.," pos=",c.position," v=",c.speed," yaw=",c.rotation)
  pedal("gas",gas);pedal("brake",brake);pedal("right",right);pedal("left",left)
  await process_frame;await RenderingServer.frame_post_draw
  timer+=1./30.;max_speed=maxf(max_speed,absf(c.speed))
  if not out.is_empty() and i%2==0:
   root.get_texture().get_image().save_jpg(out.path_join("f%04d.jpg"%frames),.85);frames+=1
  if phase==6:break
 print("CAPTURE frames=",frames," stages=",transitions," hp=",hp0,"->",c.hp," speedpeak=",max_speed)
 var ok:bool=phase==6 and c.hp==hp0
 g.queue_free();await process_frame;quit(0 if ok else 1)
