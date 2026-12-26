extends SceneTree
func _initialize():run.call_deferred()
func run():
 var g=load("res://scenes/main.tscn").instantiate();root.add_child(g)
 # V7's atlas is prepared by a real background worker. Fixed-fps headless
 # can exhaust a simulated-frame budget before that worker gets CPU time.
 var deadline:=Time.get_ticks_msec()+120000
 while (not is_instance_valid(g.player) or g.mode=="loading") and Time.get_ticks_msec()<deadline:
  await process_frame
  OS.delay_msec(2)
 if not is_instance_valid(g.player) or g.mode!="menu":push_error("campaign boot: "+str(g.mode));quit(1);return
 g.sound.muted=true;g.immortal=false
 # Follow the same New Game and residence selection as a fresh player.
 var front=g.view.panel.get_node_or_null("FrontMenu")
 if not is_instance_valid(front):push_error("campaign menu");quit(1);return
 front.actions.NewGame.pressed.emit()
 await process_frame
 var picker=g.view.panel.get_node_or_null("ResidencePicker")
 if not is_instance_valid(picker) or g.mode!="residence":push_error("campaign residence picker");quit(1);return
 picker.cards["beaver-bank-127"].pressed.emit()
 picker.confirm.pressed.emit()
 await process_frame
 if g.residence_id!="beaver-bank-127":push_error("campaign residence selection");quit(1);return
 var home=g.home_room
 if not is_instance_valid(home):push_error("campaign home");quit(1);return
 home.avatar=home.cell_center(home.cellar_hatch_cell());home._open_cellar()
 var s=home.cellar;s.interact()
 for i in 1200:
  await physics_frame
  if not s.lift_mode:break
  if s.build_phase<2:OS.delay_msec(1)
 if s.lift_mode or s.observation==null:push_error("live lift / observed line");quit(1);return
 print("Campaign lift ready, real timetable ",s.observation.leg.line," / ",s.observation.leg.side)
 var d=s.LayoutJob.generate(s.run_seed);s.at=Vector2(22.,d.cross_y*4.)
 for b:Dictionary in s.bots:b.hp=0
 var count:int=g.strategy.respawns
 for i in 5200:
  await physics_frame
  if not is_instance_valid(s):break
  if s.dead and s.rails.deaths!=1:push_error("duplicate death");quit(1);return
 print("Campaign recovery ",g.mode," counter ",count," -> ",g.strategy.respawns)
 if g.strategy.respawns!=count+1 or g.player.dead:push_error("missing hospital/home respawn");quit(1);return
 quit(0)
