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
 var selector=Rail.new();selector.horn_rng.seed=44271
 var last:=-1
 for batch in 10:
  var seen:={}
  for j in 3:
   var selected:int=selector._choose_horn()
   seen[selected]=true
   check(selected!=last and selected>=0 and selected<Rail.HORN_VARIANTS.size(),"valid diverse random selection")
   last=selected
  check(seen.size()==3,"all three recordings in each shuffled bag")
 for stream:AudioStream in Rail.HORN_VARIANTS:
  check(stream.get_length()>=9.,"real source plus echo")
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
 var approaches:={};var heard:={};var checked:={};var actual_variants:={}
 for i in 16000:
  await physics_frame
  if not is_instance_valid(s.rails.train) or not s.rails.train.visible:continue
  var run_id:String=s.rails.previous_run
  if run_id.is_empty():continue
  var distance:float=y-(s.rails.train.position.z+Rail.HALF_LENGTH)
  if distance>125. and not approaches.has(run_id):
   check(is_instance_valid(s.rails.rolling),"rolling source present")
   check(s.rails.rolling.stream.loop and s.rails.rolling.max_distance>=200.,"loop and distant range")
   check(s.rails.horn_count==heard.size(),"no horn off the tracks")
   approaches[run_id]=true
  if approaches.has(run_id) and distance<=95. and distance>65. and not heard.has(run_id):
   s.at=Vector2(22.,y);s._camera()
   await physics_frame
   await physics_frame
   check(s.rails.horn_count==heard.size()+1 and s.rails.horn.playing,"real horn triggered while in front on tracks")
   check(s.rails.horn.stream.get_length()>9.,"recorded warning plus echo")
   check(s.rails.horn.stream==Rail.HORN_VARIANTS[s.rails.horn_index],"actual timetabled train plays its selected source")
   actual_variants[s.rails.horn_index]=true
   s.at=Vector2(24.99,y);s._camera();heard[run_id]=true
  if heard.has(run_id) and not checked.has(run_id) and distance>18. and distance<40.:
   check(s.rails.horn_count==heard.size() and not s.dead,"no repeated horn / safe shoulder")
   checked[run_id]=true
   if checked.size()==3:break
 check(approaches.size()>=3 and heard.size()==3 and checked.size()==3,"three timetabled trains exercised")
 check(actual_variants.size()==3,"all three distinct audio files played by the actual train")
 print("Rail audio: ",checks-failures,"/",checks)
 s.queue_free();await process_frame;quit(1 if failures else 0)
