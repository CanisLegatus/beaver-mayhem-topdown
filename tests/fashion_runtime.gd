extends SceneTree
const Game=preload("res://scripts/game.gd")
const C=preload("res://scripts/jobs/fashion/contest.gd")
var lab
var folder=""
var total=0
var bad=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,what:String)->void:
 total+=1
 if not ok:bad+=1;printerr("FAIL ",what)
func take(name:String)->void:
 await process_frame;await process_frame
 if folder!="" and DisplayServer.get_name()!="headless":
  root.get_texture().get_image().save_png(folder+"/"+name+".png")
  print("FRAME ",name," DRAWS ",lab.vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," TRI ",lab.vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
func press(b:Button)->void:
 b.pressed.emit();await process_frame
func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):folder=a.trim_prefix("capture=")
 root.size=Vector2i(960,540)
 var g=Game.new();root.add_child(g);await process_frame
 await press(g.view.panel.get_node("FrontMenu").actions.Districts)
 if g.view.panel.has_node("OpenTestJobs"):await press(g.view.panel.get_node("OpenTestJobs"))
 await press(g.view.panel.get_node("JobTest_fashion"))
 lab=g.view.guard_lab
 for i in range(120):
  if lab.ready_play:break
  await process_frame
 check(lab.ready_play,"production menu entry")
 await take("01-grimerka")
 lab._context_action(0);await take("02-wardrobe")
 var options=lab.selection.get_children().filter(func(n):return n is Button)
 await press(options[2])
 check(lab.logic.outfit[0]==1,"outfit selected")
 lab._context_action(5);await take("03-mirror")
 check(lab.inspecting and lab.models[0].visible,"actual live equipped model")
 lab._close_selector()
 lab.body.position=Vector3(0,.01,-.72);await physics_frame;await process_frame
 check(lab.logic.state=="rivals","qualifying stage threshold")
 await take("04-rival")
 for i in range(13):await process_frame
 await press(lab.throw_button)
 for i in range(30):await process_frame
 check(lab.logic.throws==3,"tomato deducted")
 if DisplayServer.get_name()!="headless":await take("05-tomato")
 # Independent real game state over five full contests at controlled clock.
 var c=C.new();c.setup()
 for r in range(5):
  check(c.round_no==r,"round serial")
  if r==4:c.tick(C.PREP+.1);check(c.dq,"DQ occurred at deadline")
  else:check(c.enter(),"valid staging")
  for i in range(5):check(c.rival==i+1,"five rivals");c.tick(C.RIVAL_TIME+.01)
  if r<4:
   check(c.state=="walk","player walks")
   c.tick(.50);check(c.beat(),"timed step")
   c.arm_dodge(.50)
   c.tick(.50)
   check(c.dodge(),"simultaneous dodge window")
   check(c.beat(),"simultaneous step")
   check(not c.land(0) and c.hits[0]==0,"dodged projectile")
   c.land(0);check(c.hits[0]==1,"failed dodge changes stains")
   c.tick(C.WALK_TIME);check(c.state=="pose","pose stage")
   for k in 3:
    c.tick(c.pose_target()-c.clock);check(c.beat(c.pose_keys[k]),"timed three-step pose")
   c.tick(C.POSE_TIME);check(c.state=="results","score stage")
  check(c.result.rows.size()==6,"six participants judged")
  check(c.result.rows[0].parts[0][4]==-c.hits[0]*9,"actual tomato score deduction")
  if c.dq:check(c.result.rows[0].points==0,"DQ zero")
  c.next_round()
 check(c.state=="done" and c.history.size()==5,"five total")
 print("FASHION ",total-bad,"/",total)
 quit(bad)
