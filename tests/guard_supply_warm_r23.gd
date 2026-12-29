extends SceneTree
# Enter real public shift scene and inspect actual warmup render states,
# including one deliberately empty jug/stock fixture.
const Game=preload("res://scripts/game.gd")
const Warm=preload("res://scripts/jobs/guard_shift_warm.gd")
const Grid=preload("res://scripts/jobs/guard_power_grid.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",msg)
func click(b:Button)->void:
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.button_index=MOUSE_BUTTON_LEFT;event.position=b.get_global_rect().get_center();event.pressed=pressed
  root.push_input(event,true);await process_frame
 await process_frame
func _test()->void:
 root.size=Vector2i(640,360)
 var g:=Game.new();root.add_child(g);await process_frame
 await click(g.view.panel.get_node("FrontMenu").actions.Districts)
 await click(g.view.panel.get_node("OpenTestJobs"))
 await click(g.view.panel.get_node("GuardShiftLab"))
 var t:Control=g.view.guard_lab.screen.content
 var p=t.supply.props
 if DisplayServer.get_name()=="headless":
  # Exercise the difficult empty-jug restore path in the true mounted scene.
  t.supply.stock.water_ml=0;p.sync(t.supply.stock)
 var stock:Dictionary=t.supply.stock.duplicate(true)
 var clock:float=t.night.seconds
 var actual_grid:Dictionary=t.power_grid.state
 var grid_before:=actual_grid.duplicate(true)
 var power_before:bool=t.power_available
 var frame_state:Array=[p.jug.transform,p.water_amount,p.water_normal,p.water_mesh.visible,p.feeding.visible,p.can_show.visible,p.can_show.transform,p.pour.visible,t.yard.breaker_mask]
 var water_before:Mesh=p.water_mesh.mesh
 if DisplayServer.get_name()=="headless":
  var warm:=Warm.new();t.add_child(warm);warm.start(t,true)
 var actual_light_frames:=0
 var refill_frames:=0
 var feed_frames:=0
 var warm_faces:Dictionary={}
 var deadline:=Time.get_ticks_msec()+150000
 while t.has_meta("guard_warming") and Time.get_ticks_msec()<deadline:
  await process_frame
  if not t.has_meta("guard_warming"):break
  check(t.night.seconds==clock and t.supply.stock==stock,"no time, stock or money consumed during loading")
  check(t.attention.state.grid==grid_before,"durable panel mask/hazard untouched even while warm lamps are on")
  check(is_instance_valid(p.radio_voice) and not p.radio_voice.playing and p.radio_voice.stream==null,"radio voice pre-mounted but no false dispatch")
  if t.shed_light.visible and t.yard.lamp.visible and t.cozy.ceiling_fill.visible and p.court_light.visible:
   actual_light_frames+=1
   check(t.shed_light.light_energy>0. and t.yard.lamp.light_energy>0. and t.cozy.ceiling_fill.light_energy>0. and p.court_light.light_energy>0.,"real indoor, front and rear light variants have energy")
  if p.pour.visible:
   refill_frames+=1
   check(p.pour.mesh.get_surface_count()==1 and p.water_mesh.visible and p.water_amount==2500.,"actual nonempty ImmediateMesh stream and tilted liquid")
   check((p.jug.global_basis*p.water_normal).normalized().dot(Vector3.UP)>.999,"real warm liquid surface horizontal")
   check(not t.camera.is_position_behind(p.jug.global_position),"jug in actual refill camera frustum")
  for i in t.durak_tray.card_pool.size():
   var card:MeshInstance3D=t.durak_tray.card_pool[i]
   if card.visible:
    warm_faces[i]=true
    check(not t.camera.is_position_behind(card.global_position),"real prepared physical card is in front of camera")
  check(t.durak_tray.table_cards.is_empty() and not t.durak_panel._started,"warming physical faces never starts or reveals a deal")
  if p.feeding.visible:
   feed_frames+=1
   check(p.can_show.visible and not t.camera.is_position_behind(p.feeding.global_position),"actual can and meal in feed camera")
 check(not t.has_meta("guard_warming") and actual_light_frames>=3 and refill_frames>=1 and feed_frames>=1 and warm_faces.size()==36,"all powered / physical refill / feeding / 36 card-face passes executed")
 for card:MeshInstance3D in t.durak_tray.card_pool:check(not card.visible,"physical pooled card hidden after loading")
 check(t.power_grid.state==grid_before and t.attention.state.grid==grid_before and t.power_available==power_before,"actual grid restored before gameplay")
 check(is_same(t.power_grid.state,actual_grid),"exact original durable state dictionary restored")
 check([p.jug.transform,p.water_amount,p.water_normal,p.water_mesh.visible,p.feeding.visible,p.can_show.visible,p.can_show.transform,p.pour.visible,t.yard.breaker_mask]==frame_state,"all initial visual/amount states restored")
 # Restoring full water from warm preview may legitimately build the same
 # geometry; zero water is explicitly hidden regardless of retained mesh.
 if p.water_amount<=.01:check(not p.water_mesh.visible,"empty jug remains physically empty")
 check(p.pour.mesh.get_surface_count()==1 and not p.pour.visible,"prepared real refill surface remains resident, hidden before use")
 print("SUPPLY WARM light_frames=",actual_light_frames," refill=",refill_frames," feed=",feed_frames," card_faces=",warm_faces.size())
 g.queue_free();await process_frame;await process_frame
 print("GUARD SUPPLY WARM R23: ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
