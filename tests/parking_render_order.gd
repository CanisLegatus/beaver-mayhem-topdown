extends SceneTree
# Reproduce an NPC crossing its HQ parking marks through the native
# traffic presenter, not by painting a stand-in. The same seed/park/car
# are captured against the unmodified checkout with --reference.
const Game=preload("res://scripts/game.gd")
const Traffic=preload("res://scripts/transit/street_traffic.gd")
const Civ=preload("res://scripts/strategy/civilian_life.gd")
const HQ:="zone-3-3"
func _initialize()->void:_test.call_deferred()

func _test()->void:
 var args:=OS.get_cmdline_user_args()
 var target:="";var reference:="--reference" in args
 for arg:String in args:
  if arg.begins_with("--capture="):target=arg.trim_prefix("--capture=")
 root.size=Vector2i(1280,576)
 var g:=Game.new();g.low_quality=true;root.add_child(g)
 var deadline:=Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(g.player):printerr("FAIL world did not boot");quit(2);return
 g.resume();g.sound.muted=true
 var t:Dictionary=g.strategy.state.territories[HQ]
 var center:Vector2=t.base.parking.get_center()
 var point:Vector2=t.base.slots.back()+Vector2(29.,-23.)
 g.player.position=center+Vector2(-45.,58.);g.camera.position_smoothing_enabled=false
 g.camera.zoom=Vector2.ONE*1.65;g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.level.stream_at(center,true);g.strategy.update_structures()
 for i in 12:await process_frame
 g.world.process_mode=Node.PROCESS_MODE_DISABLED;g.set_process(false)
 g.player.set_pedestrian_art_visible(false)
 g.strategy.state.time=fposmod(12.*Civ.DAY/24.-Civ.OPEN,Civ.DAY)
 g.atmosphere.refresh=0.;g.atmosphere._atmosphere_step(0.)
 var traffic:Traffic=g.street_traffic
 var base:Node2D=g.strategy.bases.get(HQ)
 if base==null or traffic==null or not t.base.parking.has_point(point):printerr("FAIL missing real yard/traffic");quit(2);return
 var car:=Traffic.Car.new();car.skin=1;car.parked=true
 var d:=Traffic.traffic_dimensions(car.skin)
 car.width=d.x;car.length=d.y;car.pos=point;car.angle=-PI*.5;car.direction=Vector2.UP
 traffic.cars.clear();traffic.cars.append(car);traffic.queue_redraw()
 var ground:=base.get_node_or_null("ParkingPavement") as Node2D
 var valid:=ground==null if reference else (ground!=null and not ground.z_as_relative and ground.z_index<13 and ground.z_index<traffic.z_index and base.z_index>traffic.z_index)
 print("PARKING layout=",g.level.model.world_pack.layout_id," base=",base.z_index," ground=",ground.z_index if ground else base.z_index," optics=13 traffic=",traffic.z_index," lot=",t.base.parking," car=",car.pos)
 if DisplayServer.get_name()!="headless" and not target.is_empty():
  for i in 3:await RenderingServer.frame_post_draw
  valid=g.display.viewport.get_texture().get_image().save_png(target)==OK and valid
 print("PARKING ", "PASS" if valid else "FAIL")
 g.queue_free();await process_frame;quit(0 if valid else 1)
