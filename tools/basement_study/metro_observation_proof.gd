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
  if c.lift_open>0. and (not c.maze_ready or not c.observed_requests.is_empty() or c.rails.trains.size()!=c.planned_owners.size()):premature_open=true
  if not c.lift_mode or Time.get_ticks_msec()>=lift_deadline:break
  if DisplayServer.get_name()=="headless" and not c.maze_ready and (c.build_phase<=1 or not c.observed_requests.is_empty()):OS.delay_msec(2)
 if premature_open or c.lift_mode or not c.maze_ready:print("lift did not open maze");quit(1);return
 c.set_physics_process(false)
 # The lift now prepares every train before opening. Assert this contract
 # rather than pumping a removed asynchronous post-arrival loader.
 if not c.observed_requests.is_empty() or not c.floor_request.is_empty() or c.rails.trains.size()!=c.planned_owners.size():
  print("observation resources were not prepared before arrival");quit(1);return
 for owner:String in c.planned_owners:
  if not c.rails.trains.has(owner) or not is_instance_valid(c.rails.trains[owner].node):
   print("missing preloaded train ",owner);quit(1);return
 if c.observation==null or not is_instance_valid(c.rails.host):print("missing nearest real leg / physical rail bore");quit(1);return
 var o=c.observation;var leg:Dictionary=o.leg
 var pair:Array=o.hall_clocks[leg.line]
 print("real leg ",leg.anchor.id," -> ",leg.neighbor.id," / ",leg.line," distance ",leg.distance," doors ",g.level.home_site.door)
 var layout:Dictionary=c.LayoutJob.generate(c.run_seed)
 c.at=Vector2(18.,float(layout.cross_y)*4.);c.yaw=-PI/2.;c.pitch=0.;c._camera()
 if not c._clear(c.at,.24) or not c._clear(Vector2(c.rails.MID.x,c.at.y),.24):print("missing real track crossing");quit(1);return
 var clock=pair[leg.side]
 var base:float=g.strategy.state.time;var observed:Dictionary={}
 for i in 5400:
  g.strategy.state.time=base+float(i)/60.;g.separated_clock=0.
  c.rails.step(1./60.)
  if clock.stage==3 and not c.observation_sample.is_empty() and is_instance_valid(c.rails.train) and c.rails.train.visible and absf(c.rails.train.position.z-c.at.y)<8.:
   observed=c.observation_sample.duplicate()
   break
 if observed.is_empty():print("no actual clock passage");quit(2);return
 print("sample ",observed," actual clock ",clock.current.run_id," ",clock.current.operator_id," ",clock.offset())
 if clock.current.run_id!=observed.run_id or clock.current.operator_id!=observed.operator or not is_equal_approx(c.rails.train.position.z,float(observed.projected_z)):quit(3);return
 if c.dead or c.rails.deaths!=0:print("safe shoulder incorrectly hit");quit(3);return
 await snap("01-live-train")
 var before=c.rails.train.position.z
 for j in 16:
  g.strategy.state.time+=1./60.;g.separated_clock=0.;c.rails.step(1./60.)
 if not is_instance_valid(c.rails.train) or is_equal_approx(before,c.rails.train.position.z):print("not moving");quit(4);return
 await snap("02-train-passed")
 var station_script=load("res://scripts/transit/metro_station.gd")
 var metro=station_script.new()
 metro.setup(g,leg.anchor)
 var adopted=metro.hall_clocks[leg.line][leg.side]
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
