extends SceneTree
func _initialize():run.call_deferred()
func run():
 var g=load("res://scenes/main.tscn").instantiate();root.add_child(g)
 for i in 20000:
  await process_frame
  if is_instance_valid(g.player) and g.mode!="loading":break
 if not is_instance_valid(g.player):push_error("campaign boot");quit(1);return
 g.resume();g.sound.muted=true;g.immortal=false
 g.player.position=g.level.home_site.door;g.level.stream_at(g.player.position,true)
 g.enter_home()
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
