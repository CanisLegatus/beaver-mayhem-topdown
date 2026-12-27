extends SceneTree
const Game=preload("res://scripts/game.gd")
const Contest=preload("res://scripts/jobs/fashion/contest.gd")
var lab
var good=0
var bad=0
func _initialize():run.call_deferred()
func check(ok:bool,what:String):
 if ok:good+=1
 else:bad+=1;printerr("FAIL ",what)
func frames(n=1):
 for i in n:await process_frame
func point(node:Control)->Vector2:return node.get_global_transform_with_canvas()*(node.size*.5)
func touch(pos:Vector2,id:int,down:bool):
 var e=InputEventScreenTouch.new();e.position=root.get_screen_transform()*pos;e.index=id;e.pressed=down;Input.parse_input_event(e);await frames()
func swipe(pos:Vector2,relative:Vector2,id:int):
 var e=InputEventScreenDrag.new();e.position=root.get_screen_transform()*pos;e.relative=root.get_screen_transform().basis_xform(relative);e.index=id;Input.parse_input_event(e);await frames()
func tap(node:Control,id:=0):
 var pos=point(node);await touch(pos,id,true);await touch(pos,id,false)
func route()->bool:
 var start:Vector2=point(lab.joystick);var current:Vector2=start;await touch(start,5,true)
 var t:float=lab.elapsed
 while lab.logic.state=="prep" and lab.elapsed-t<6.:
  var p:Vector3=lab.body.position;var goal:=Vector3(0,0,-.8) if absf(p.x)<.22 else Vector3(0,0,maxf(1.,p.z))
  var b=Basis(Vector3.UP,lab.yaw);var v=goal-p;v.y=0.
  var local=Vector2(v.dot(b.x),v.dot(b.z)).limit_length()*55.
  var next:Vector2=start+lab.get_global_transform_with_canvas().basis_xform(local)
  await swipe(next,next-current,5);current=next;await frames(2)
 await touch(current,5,false)
 print("physical stage ",lab.body.position," ",lab.logic.state)
 return lab.logic.state=="rivals" and not lab.logic.dq
func run():
 root.size=Vector2i(1280,576);Input.emulate_mouse_from_touch=true
 var g=Game.new();root.add_child(g);await frames(10)
 await tap(g.view.panel.get_node("FrontMenu").actions.Districts)
 if g.view.panel.has_node("OpenTestJobs"):await tap(g.view.panel.get_node("OpenTestJobs"))
 await tap(g.view.panel.get_node("JobTest_fashion"));lab=g.view.guard_lab
 if not is_instance_valid(lab):printerr("FAIL real menu");quit(2);return
 while not lab.ready_play:await process_frame
 for r in range(5):
  if r==1:root.size=Vector2i(2048,921);await frames(5)
  if r==3:root.size=Vector2i(540,960);await frames(5)
  if r==4:root.size=Vector2i(1280,576);await frames(5)
  check(lab.logic.round_no==r and lab.logic.state=="prep","actual round start "+str(r))
  if r==2:
   var t:float=lab.elapsed
   while lab.logic.state=="prep" and lab.elapsed-t<Contest.PREP+1.:await frames()
   check(lab.logic.dq and lab.advance_button.visible,"visible DQ continuation")
   await tap(lab.advance_button,1)
  else:
   check(await route(),"actual touch walk to doorway "+str(r))
   var rivals:Dictionary={};var thrown=false;var t:float=lab.elapsed
   while lab.logic.state=="rivals" and lab.elapsed-t<41.:
    rivals[lab.logic.rival]=true
    if not thrown and lab.logic.clock>.93:
     thrown=true;await tap(lab.throw_button,1)
    if r in [1,4] and lab.logic.clock>1.5:await tap(lab.advance_button,1)
    await frames()
   check(lab.logic.state=="walk" and lab.step_button.visible and lab.progress.visible and lab.timing_marker.visible,"QTE actual visible "+str(r))
   if r in [0,3]:check(rivals.size()==5,"all five rivals actual "+str(r))
   check(thrown and lab.logic.throws==3,"tomato raw touch")
   var max_appeals=0;var dodge=false;var last_step=-1.;var t2:float=lab.elapsed
   # Hold another thumb on stage background; timing must be direct second-touch press.
   await touch(lab.get_global_transform_with_canvas()*Vector2(470,280),0,true)
   while lab.logic.state=="walk" and lab.elapsed-t2<10.:
    if lab.logic.dodge_at>=0. and not dodge and absf(lab.logic.clock-lab.logic.dodge_at)<.08:
     await tap(lab.dodge_button,2);dodge=true
    if lab.logic.step_at!=last_step and absf(lab.logic.clock-lab.logic.step_at)<.08:
     last_step=lab.logic.step_at;await tap(lab.step_button,1)
    max_appeals=maxi(max_appeals,lab.logic.appeals);await frames()
   await touch(lab.get_global_transform_with_canvas()*Vector2(470,280),0,false)
   check(max_appeals>=8 and dodge,"second-thumb timed steps/dodge "+str(r)+" count "+str(max_appeals))
   check(lab.logic.state=="pose" and lab.progress.visible and lab.pose_buttons[0].visible,"pose QTE actual")
   t2=lab.elapsed;var p=-1
   while lab.logic.state=="pose" and lab.elapsed-t2<4.:
    if lab.logic.pose_index<3 and lab.logic.pose_index!=p and absf(lab.logic.clock-lab.logic.pose_target())<.09:
     p=lab.logic.pose_index;await tap(lab.pose_buttons[lab.logic.pose_keys[p]],1)
    await frames()
   check(lab.logic.appeals>=max_appeals+6,"pose input actual scoring "+str(r))
  check(lab.logic.state=="results" and is_instance_valid(lab.score) and lab.logic.history.size()==r+1,"actual jury "+str(r))
  if lab.logic.state!="results":break
  print("ROUND ",r+1," points ",lab.logic.result.rows[0].points," appeals ",lab.logic.appeals," dq ",lab.logic.dq," viewport ",root.get_visible_rect().size)
  var buttons=lab.score.find_children("*","Button",true,false);await tap(buttons[0],1)
 check(lab.logic.state=="done" and lab.logic.history.size()==5,"all 5 rounds through real buttons")
 print("FASHION_TOUCH_ROUNDS ",good,"/",good+bad)
 quit(bad)
