extends SceneTree
const Game=preload("res://scripts/game.gd")
const Tap=preload("res://tests/field_hud_tap.gd")
const Observation=preload("res://scripts/transit/metro_observation.gd")
func _initialize():run.call_deferred()
func snap(s:String):
 if DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_jpg(OS.get_cmdline_user_args()[0]+"/"+s+".jpg",.9)
func run():
 var g=Game.new();g.disposable_job_world=true;root.add_child(g);await process_frame
 g.start_level(42,int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size()>1 else 10);g.resume();g.sound.muted=false;g.set_immortal(true);g.player.position=g.level.home_site.door;g.level.stream_at(g.player.position,true)
 for i in 7:await physics_frame
 await Tap.tap(g.view.hud.interact);var room=g.home_room
 room.restore_standing(room.cell_center(room.cellar_hatch_cell()),Vector2.DOWN)
 for i in 5:await process_frame
 g.view.hud.refresh(0.)
 await Tap.tap(g.view.hud.interact);var c=room.cellar
 if not is_instance_valid(c) or g.shared_3d_field_room()!=c:print("missing actual cellar lift");quit(1);return
 c.paused_input=false
 for i in 5:await process_frame
 g.view.hud.refresh(0.)
 if c.field_action_text()!="Спуск ↓":print("missing lift context");quit(1);return
 await Tap.tap(g.view.hud.interact)
 # The physical lift has closing/descent/wait and opening states. Let the
 # real simulation and resource pumping complete before sampling the maze.
 var lift_deadline:=Time.get_ticks_msec()+20000
 var premature_open:=false
 for i in 3000:
  await physics_frame
  if c.lift_open>0. and not c.maze_ready:premature_open=true
  if not c.lift_mode or Time.get_ticks_msec()>=lift_deadline:break
  if DisplayServer.get_name()=="headless" and not c.maze_ready and c.build_phase<=1:OS.delay_msec(2)
 if premature_open or c.lift_mode or not c.maze_ready:print("lift did not open maze");quit(1);return
 c.set_physics_process(false)
 var observation_deadline:=Time.get_ticks_msec()+20000
 for i in 3000:
  c._poll_observed_resources()
  if c.observed_requests.is_empty() or Time.get_ticks_msec()>=observation_deadline:break
  if DisplayServer.get_name()=="headless":OS.delay_msec(2)
  await process_frame
 if not c.observed_requests.is_empty():print("observation resources did not load");quit(1);return
 if c.observation==null or c.window_views.is_empty():print("missing nearest real leg");quit(1);return
 var o=c.observation;var leg:Dictionary=o.leg
 var pair:Array=o.hall_clocks[leg.line]
 print("real leg ",leg.anchor.id," -> ",leg.neighbor.id," / ",leg.line," distance ",leg.distance," doors ",g.level.home_site.door)
 var win:Vector2i=c.window_views[0].cell;c.at=Vector2(win)*4.;c.yaw=-PI/2.;c.pitch=0.;c._camera()
 var base:float=g.strategy.state.time;var observed:Dictionary={}
 for i in 5400:
  g.strategy.state.time=base+float(i)/60.;g.separated_clock=0.
  c._observe_train()
  if not c.observation_sample.is_empty() and is_instance_valid(c.observation_train) and absf(c.observation_sample.projected_z)<8.:
   observed=c.observation_sample.duplicate()
   break
 if observed.is_empty():print("no actual clock passage");quit(2);return
 var clock=pair[observed.side];print("sample ",observed," actual clock ",clock.current.run_id," ",clock.current.operator_id," ",clock.offset())
 if clock.current.run_id!=observed.run_id or clock.current.operator_id!=observed.operator or not is_equal_approx(clock.offset(),observed.offset):quit(3);return
 await snap("01-live-train")
 var before=c.observation_train.position.z
 for j in 16:
  g.strategy.state.time+=1./60.;g.separated_clock=0.;c._observe_train()
 if not is_instance_valid(c.observation_train) or is_equal_approx(before,c.observation_train.position.z):print("not moving");quit(4);return
 await snap("02-train-passed")
 var station_script=load("res://scripts/transit/metro_station.gd")
 var metro=station_script.new()
 metro.setup(g,leg.anchor)
 var adopted=metro.hall_clocks[leg.line][observed.side]
 if adopted!=clock or adopted.current.run_id!=clock.current.run_id:print("not same object");quit(5);return
 print("same rail clock object through real station setup; id=",adopted.current.run_id," time=",o.timestamp)
 print("OBSERVATION PASS nearest real route / clock identity / operator / motion / station handoff / active visual train nodes=",c.train_hosts.size())
 # This station is deliberately setup-only; _ready/gallery.install never
 # ran. Its five preconstructed Node3Ds are not children yet.
 for node:Node3D in [metro.gallery.platform,metro.gallery.station_art.near,metro.gallery.station_art.far,metro.gallery.station_art.entrance,metro.gallery.station_atelier.holder]:
  assert(is_instance_valid(node) and node.get_parent()==null)
  node.free()
 metro.free();g.queue_free();await process_frame;await process_frame
 quit()
