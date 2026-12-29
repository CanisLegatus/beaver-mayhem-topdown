extends "res://tests/guard_free_look.gd"
## Runtime inventory (not a frame-pacing benchmark). Public lab and real campaign.
func scripts_outside(n:Node,out:Array)->void:
 if n==table:return
 if n.get_script()!=null and n.can_process() and (n.is_processing() or n.is_physics_processing()):
  out.append([n.get_script().resource_path,n.is_processing(),n.is_physics_processing()])
 for child in n.get_children():scripts_outside(child,out)

func census(label:String)->void:
 var out:Array=[]
 scripts_outside(g,out)
 print("GUARD_CENSUS ",label," ",out)
 var active:Array=[]
 for n in g.world.find_children("*","",true,false):
  if n.can_process() and (n.is_processing() or n.is_physics_processing()):active.append(n.name)
 print("GUARD_WORLD_ACTIVE ",label," ",active)
 var candidates:Array=[g.work_board]
 for child in g.sound.get_children():
  if child.get_script()!=null and child.get_script().resource_path.get_file() in ["street_mix.gd","outdoor_bed.gd","district_soundscapes.gd"]:candidates.append(child)
 var callbacks:Array=[]
 for n in candidates:
  if n.is_processing() and n.can_process():callbacks.append(n)
 check(callbacks.is_empty(),"no dormant city audio or job badge polls in "+label)
 check(active.is_empty(),"no active world gameplay callbacks in "+label)
 if not "--bench-guard-global" in OS.get_cmdline_user_args():return
 var wall_samples:Array=[]
 for run in 7:
  var begin:=Time.get_ticks_usec()
  for frame in 10000:
   for n in callbacks:n._process(1./60.)
  wall_samples.append(float(Time.get_ticks_usec()-begin)/10000.)
 wall_samples.sort()
 print("GUARD_IDLE_CALLBACK_MICROBENCH mode=",label," eligible=",callbacks.size()," wall_us_per_cohort=",wall_samples[3]," (10000 x7 direct callback cohorts; not full frame time)")

func city_workers()->Dictionary:
 var state=g.strategy.state
 var pools={"world_load":g.experiment_jobs,"chunk":g.level.chunk_jobs,"local_nav":g.level.planner.local_jobs,
  "grid_nav":g.level.planner.grid_jobs,"civilian_routes":g.strategy.civilian_routes.route_tasks,
  "strategy_motion":g.strategy.motion.route_tasks,"soldier_routes":state.motion.route_tasks,"logistics":state.logistics.batch_jobs}
 var counts:Dictionary={}
 for key in pools:
  var worker=pools[key]
  counts[key]=[worker.completed,worker.tasks.keys().duplicate()]
 return counts

func _test()->void:
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 # A deliberately already-disabled city layer must stay disabled on return.
 g.sound.district_sound.set_process(false)
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 await wait(.55)
 census("lab")
 g.view.guard_lab.leave();await process_frame;await process_frame
 check(not g.sound.district_sound.is_processing() and g.work_board.is_processing(),"lab restores exact flags")
 g.sound.district_sound.set_process(true)
 g.start_level(42,8);g.resume();g.set_immortal(true);g.sound.muted=false
 var b:Node=g.work_board
 var post:Dictionary=b.nearest("guard",g.player.position)
 g.player.position=post.approach;g.level.stream_at(post.approach,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.external_action_age=0.;b.timer=0.
 await physics_frame;await process_frame;await process_frame
 await wait(.55)
 check(g.sound.city_horizon.region_gain>.01 and g.sound.street.active,"outside audio actually running before entry")
 b.open();await process_frame
 b.screen.find_child("Vacancy_guard",true,false).pressed.emit()
 await process_frame
 for bt in b.screen.find_children("*","Button",true,false):
  if bt.text=="Пройти на пост":bt.pressed.emit();break
 await process_frame
 check(b.contract.get("id","")=="guard" and b.screen.page=="shift","campaign shift started")
 if failure:quit(1);return
 table=b.screen.content
 var worker_counts:=city_workers()
 var before=g.strategy.state.snapshot().duplicate(true)
 var nav:int=g.level.nav_revision
 var chunks=g.level.loaded.keys()
 var world_id:int=g.world.get_instance_id()
 var held_location:Vector2=g.player.position
 await wait(.9)
 census("campaign")
 print("GUARD_CITY_WORKERS completed/outstanding_keys ",worker_counts," -> ",city_workers())
 check(worker_counts==city_workers(),"no accepted, rolled or replaced background jobs during shift")
 check(g.strategy.state.snapshot()==before and nav==g.level.nav_revision and chunks==g.level.loaded.keys(),"economy/factions/traffic/chunks unchanged during actual campaign")
 check(g.player.position==held_location and g.world.get_instance_id()==world_id,"actor and world identity preserved")
 b.leave();await process_frame
 await wait(.5)
 check(g.sound.district_sound.is_processing() and g.sound.street.is_processing() and g.sound.city_horizon.is_processing() and g.work_board.is_processing(),"global sinks resume")
 check(g.sound.city_horizon.region_gain>.01 and g.sound.street.active,"outside audio actually mixes on return")
 check(g.mode=="playing" and g.strategy.state.time>before.time,"campaign clock resumes without catch-up")
 print("GUARD_WORLD_CALLBACKS_R25 ",checks-failure,"/",checks)
 g.queue_free();await process_frame;await process_frame;quit(failure)
