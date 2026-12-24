extends SceneTree
const S=preload("res://scripts/basement/sump.gd")
var bad:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
 print("IMPACT ",msg,": ",ok)
 if not ok:bad+=1
func snap(name:String)->void:
 if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().is_empty():return
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_jpg(OS.get_cmdline_user_args()[0]+"/"+name+".jpg",.94)
func step(c,n:int)->void:
 for i in n:
  await physics_frame
  c._physics_process(1./60.)
func run()->void:
 var c=S.new();c.setup(true,42);root.add_child(c);await process_frame
 c.set_physics_process(false);c.paused_input=false
 c.interact()
 var camera=c.cam
 var start:Vector2=c.at
 var touch:=InputEventScreenTouch.new()
 touch.index=3;touch.pressed=true;touch.position=Vector2(80,260);c._gui_input(touch)
 var drag:=InputEventScreenDrag.new()
 drag.index=3;drag.position=Vector2(140,310);c._gui_input(drag)
 check(c.stick.length()>.8,"touch movement accepted during descent")
 c.look(Vector2(15,9))
 await step(c,36)
 check(c.lift_state=="descending" and c.at.distance_to(start)>.6,"moving cabin and actual walking concurrently")
 check(absf(c.cam.position.y-c.lift_cab.position.y-1.48)<.02 and absf(c.cam.rotation.y-c.yaw)<.01,"continuous camera attached to cab and looking")
 check(c.CAB_WALK.grow(.001).has_point(c.at),"inside cabin bounds")
 await snap("01-live-walk-in-descending-lift")
 c.look(Vector2(-15,-9))
 c.stick=Vector2.UP
 var open_early:=false
 var readiness_deadline:=Time.get_ticks_msec()+20000
 # Fixed-fps headless mode may simulate hundreds of frames in milliseconds,
 # before the real worker or threaded resource request gets CPU time.
 # Give the asynchronous producer real scheduling time, but keep ticking the
 # same lift state and checking the door throughout the bounded wait.
 for i in 3000:
  await step(c,1)
  if c.lift_open>0. and not c.maze_ready:open_early=true
  if not c.lift_mode or Time.get_ticks_msec()>=readiness_deadline:break
  if DisplayServer.get_name()=="headless" and not c.maze_ready and c.build_phase<=1:OS.delay_msec(2)
 var arrived:bool=not c.lift_mode and c.maze_ready and c.cam==camera and c.lift_open==1.
 check(not open_early and arrived,"maze ready before doors and seamless handoff")
 if not arrived or c.bots.is_empty():
  print("IMPACT readiness failure phase=",c.build_phase," maze_ready=",c.maze_ready," bots=",c.bots.size())
  c.queue_free();await process_frame;await process_frame;quit(1);return
 touch.pressed=false;c._gui_input(touch)
 c.at=Vector2(0,2.4);c.yaw=0.;c.pitch=0.;c.stick=Vector2.UP
 await step(c,24);c.stick=Vector2.ZERO
 check(c.at.y<1.6,"player walks through the physical aperture")
 for bot in c.bots:bot.p=Vector2(500,500)
 c.at=Vector2(0,0);c.yaw=-PI*.5;c.pitch=-.11;c._camera()
 check(not c.fire(),"aiming at wall is not a hit")
 var bounces:=0;var floor_bounce:=false
 var snapped:=false
 for i in 96:
  await step(c,1)
  for row in c.debris:
   bounces=maxi(bounces,row.motion.bounces)
   if row.motion.bounces>1 and row.motion.normal.y>.65:
    floor_bounce=true
    if row.mesh.visible and not snapped:
     snapped=true;await snap("03-log-after-floor-bounce")
 check(bounces in [2,3] and floor_bounce,"wall contact then floor rebound, bounded 2–3 contacts")
 check(c.debris.all(func(r):return not r.mesh.visible) and c.health==3 and c.bots.all(func(b):return b.hp==2),"all cosmetics despawn; no secondary damage")
 var b:Dictionary=c.bots[0];b.p=Vector2(0,-.55);b.node.position=Vector3(0,.18,-.55)
 c.at=Vector2(0,1.14);c.cooldown=0.;c.yaw=0.
 var v:Vector3=b.node.to_global(Vector3(0,.35,0))-Vector3(c.at.x,1.48,c.at.y)
 c.pitch=asin(v.normalized().y);c._camera()
 var before:Vector2=b.p
 await snap("04-spider-before-impact")
 check(c.fire() and b.hp==1,"one shot applies exactly one HP")
 await step(c,8)
 check(b.p.distance_to(before)>.70 and b.node.position.y>.32,"same live spider visibly shoved and lifted")
 await snap("05-spider-knocked-back")
 c.cooldown=0.;v=b.node.to_global(Vector3(0,.35,0))-c.cam.position;c.yaw=atan2(-v.x,-v.z);c.pitch=asin(v.normalized().y);c._camera()
 check(c.fire() and b.hp==0 and b.has("ragdoll") and c.defeated==1,"second shot keeps actual death ragdoll")
 var back:=false
 c.closed.connect(func():c.set_meta("closed",true))
 c.at=c.GATE;c.interact();c.stick=Vector2.RIGHT
 for i in 340:
  await step(c,1)
  if c.has_meta("closed"):back=true;break
 check(back and c.CAB_WALK.grow(.001).has_point(c.at),"return lift still closes, rises, exits")
 c.queue_free();await process_frame;await process_frame
 quit(1 if bad>0 else 0)
