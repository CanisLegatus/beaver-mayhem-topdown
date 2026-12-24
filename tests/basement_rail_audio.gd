extends SceneTree
const Sump=preload("res://scripts/basement/sump.gd")
const Rail=preload("res://scripts/basement/rail_passage.gd")
var failures:=0
var checks:=0
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1;push_error(label)
func _initialize():run.call_deferred()
func run():
 check(Rail.warning_due(Vector2(22.,0.),-100.),"approaching on tracks")
 check(not Rail.warning_due(Vector2(25.,0.),-100.),"safe shoulder")
 check(not Rail.warning_due(Vector2(22.,0.),-170.),"too far")
 check(not Rail.warning_due(Vector2(22.,0.),10.),"already passed")
 var s=Sump.new();s.setup(false,17);root.add_child(s);s._descend()
 for i in 2000:
  if not s.lift_mode:break
  await physics_frame
 check(not s.lift_mode and s.maze_ready,"lift entry")
 if s.lift_mode:quit(1);return
 check(s.vp.audio_listener_enable_3d,"active 3D audio listener")
 for b:Dictionary in s.bots:b.hp=0
 var y:float=s.LayoutJob.generate(17).cross_y*4.
 s.at=Vector2(24.99,y);s._camera()
 var entered:=false;var signaled:=false
 for i in 3800:
  await physics_frame
  if not is_instance_valid(s.rails.train) or not s.rails.train.visible:continue
  var distance:float=y-(s.rails.train.position.z+Rail.HALF_LENGTH)
  if distance>125. and not entered:
   check(is_instance_valid(s.rails.rolling),"rolling source present")
   check(s.rails.rolling.stream.loop and s.rails.rolling.max_distance>=200.,"loop and distant range")
   check(s.rails.horn_count==0,"no horn off the tracks")
   entered=true
  if entered and distance<=95. and distance>65. and not signaled:
   s.at=Vector2(22.,y);s._camera()
   await physics_frame
   await physics_frame
   check(s.rails.horn_count==1 and s.rails.horn.playing,"real horn triggered while in front on tracks")
   check(s.rails.horn.stream.get_length()>3.,"recorded warning plus echo")
   s.at=Vector2(24.99,y);s._camera();signaled=true
  if signaled and distance>18. and distance<40.:
   check(s.rails.horn_count==1 and not s.dead,"no repeated horn / safe shoulder")
   break
 check(entered and signaled,"normal lift and approaching timetabled train exercised")
 print("Rail audio: ",checks-failures,"/",checks)
 s.queue_free();await process_frame;quit(1 if failures else 0)
