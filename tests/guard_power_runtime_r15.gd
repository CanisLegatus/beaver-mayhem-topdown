extends "res://tests/guard_walk_runtime.gd"
const Grid=preload("res://scripts/jobs/guard_power_grid.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const RoomIsolation=preload("res://scripts/jobs/guard_room_isolation.gd")

func panel_bounds()->AABB:
 var board:Node3D=table.breaker_bank
 var combined:=AABB()
 var first:=true
 for mesh:MeshInstance3D in board.find_children("*","MeshInstance3D",true,false):
  var bounds:=RoomIsolation._relative(mesh,board)*mesh.get_aabb()
  combined=bounds if first else combined.merge(bounds)
  first=false
 return combined

func panel_in_frame(bounds:AABB)->bool:
 var camera:Camera3D=table.camera
 var board:Node3D=table.breaker_bank
 for i in 8:
  var p:=board.to_global(bounds.get_endpoint(i))
  if camera.is_position_behind(p) or not Rect2(Vector2.ZERO,Vector2(table.viewport.size)).has_point(camera.unproject_position(p)):
   print("OUT OF FRAME ",camera.unproject_position(p)," viewport ",table.viewport.size," camera ",camera.global_position," FOV ",camera.fov)
   return false
 return true


func dark_fixtures()->bool:
 var y=table.yard
 var c=table.cozy
 return not table.lamp_on and not table.desk_lamp_on and table.shed_light.light_energy==0. and table.card_fill.light_energy==0. and c.ceiling_fill.light_energy==0. and c.wall_lamp.light_energy==0. and c.rear_fill.light_energy==0. and c.fill.light_energy==0. and c.dog_light.source.light_energy==0. and y.lamp.light_energy==0. and y.sack_spot.light_energy==0. and y.street_lamp.light_energy==0. and y.yard_spots.all(func(l):return l.light_energy==0.) and y.workshop_spots.all(func(l):return l.light_energy==0.) and table.supply.props.court_light.light_energy==0. and y.front_lens_materials.all(func(m):return m.emission_energy_multiplier==0.) and y.workshop_lens_materials.all(func(m):return m.emission_energy_multiplier==0.)

func circuit_lit(i:int)->bool:
 var y=table.yard
 match i:
  0:return y.lamp.visible and y.sack_spot.visible and y.lamp.light_energy>0. and y.sack_spot.light_energy>0.
  1:return y.yard_spots[0].visible and y.yard_spots[0].light_energy>0.
  2:return y.yard_spots[1].visible and y.yard_spots[1].light_energy>0.
  3:return y.street_lamp.visible and y.street_lamp.light_energy>0.
  4:return y.workshop_spots[0].visible and y.workshop_spots[0].light_energy>0.
  5:return y.workshop_spots[1].visible and y.workshop_spots[1].light_energy>0.
  6:return table.supply.props.court_light.visible and table.supply.props.court_light.light_energy>0. and table.cozy.porch_bulb.emission_energy_multiplier>0.
  7:return table.desk_lamp_on and table.shed_light.light_energy>0. and table.cozy.task_bulb.emission_energy_multiplier>0.
  8:return table.lamp_on and table.cozy.ceiling_fill.visible and table.cozy.wall_lamp.visible and table.cozy.rear_fill.light_energy>0.
 return false

func _test()->void:
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):pictures=arg.trim_prefix("capture=");sparse_capture=true
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:
  if sparse_capture:table.viewport.size=Vector2i(160,90)
  await process_frame
 if sparse_capture:
  table.viewport.size=Vector2i(960,540)
  table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 head=table.head_look;flow=table.supply;walker=head.walk
 check(not table.has_meta("guard_warming") and table.checkin_waiting() and walker.outdoor,"real precheck-in yard entry")
 check(table.power_grid.mask()==0 and dark_fixtures(),"all nine fixtures truly off by default, including desk and invisible bounce")
 var room_layer:=1<<17
 var inner_count:=0;var ext_count:=0
 var joist_triangles:=0;var leaked_joists:=0
 for part:MeshInstance3D in table.booth_roof.find_children("*","MeshInstance3D",true,false):
  if (part.layers&room_layer)!=0 and (part.layers&1)==0:inner_count+=1
  if (part.layers&1)!=0:ext_count+=1
  if part.mesh==null:continue
  # The old partition only protected flat ceiling boards (y>=2.40);
  # count real exposed joist polygons, not mesh AABBs or authored names.
  var xform:=RoomIsolation._relative(part,table.booth_roof)
  var faces:=part.mesh.get_faces()
  for i in range(0,faces.size(),3):
   var at:=xform*((faces[i]+faces[i+1]+faces[i+2])/3.)
   if absf(at.x)<=2.625 and at.z>=-4.375 and at.z<=-.965 and at.y>=1.9 and at.y<2.4:
    joist_triangles+=1
    if (part.layers&1)!=0:leaked_joists+=1
 print("JOIST PROOF ",joist_triangles," / leaked ",leaked_joists)
 check(joist_triangles>0 and leaked_joists==0,"actual interior joist triangles also exclude outdoor practicals")
 check(inner_count>0 and ext_count>0 and table.yard.lamp.light_cull_mask==1,"actual ceiling faces excluded from outdoor illumination, roof exterior retained")
 check(table.yard.front_lens_materials.size()==4 and table.yard.workshop_lens_materials.size()==2 and table.breaker_bank.toggles.size()==9,"all actual outdoor lenses and nine physical levers")
 await align_target(walker.GATE_TARGET)
 await button(head.primary);await wait(.75)
 check(await walk_to(Vector3(5.04,0.,-17.05),6.),"enter physical gate from street")
 await wait(.75)
 check(await walk_to(Vector3(2.42,0.,-15.35),8.),"cross clear corner away from dumpster")
 check(await walk_to(Vector3(2.00,0.,-12.40),8.),"follow gap between dumpster and bags")
 check(await walk_to(Vector3(1.95,0.,-6.75),12.),"walk from gate to cabin")
 check(await walk_to(Vector3(3.35,0.,-4.80),8.),"walk to cabin side")
 check(await walk_to(Vector3(3.95,0.,-3.18),8.),"walk to actual breaker panel on right exterior")
 check(walker.outdoor and table.breaker_bank.near(walker.body.position),"panel accessible outside")
 var bounds:=panel_bounds()
 check(bounds.size.x>.72 and bounds.size.x<.80 and bounds.size.y>.80 and bounds.size.y<.89 and bounds.size.z>.16 and bounds.size.z<.24,"actual authored panel enclosure has metric proportions, not unit cubes")
 var tiny_levers:=true
 for lever:MeshInstance3D in table.breaker_bank.toggles:
  tiny_levers=tiny_levers and lever.get_aabb().size.length()<.075 and lever.get_aabb().size.x>.025
 check(tiny_levers,"all nine real individual lever meshes have centimetre dimensions")
 check(not bounds.has_point(table.breaker_bank.to_local(table.camera.global_position)) and table.breaker_bank.to_local(table.camera.global_position).z>bounds.end.z+.30,"walking eye is physically outside all panel geometry")
 await align_target(table.breaker_bank.to_global(bounds.get_center()))
 check(panel_in_frame(bounds),"full authored board in actual gameplay camera")
 await native_frame("breaker-panel-all-off")
 for i in Grid.CIRCUITS.size():
  var k:="breaker_%d"%i
  var lever:Node3D=table.breaker_bank.toggles[i]
  await align_target(table.breaker_bank.target_point(k))
  check(head.tool==k and head.primary.visible,"context target independently selects breaker %d got %s"%[i,head.tool])
  await button(head.primary);await wait(.22)
  check(table.power_grid.mask()==((1<<(i+1))-1) and circuit_lit(i) and lever.rotation.x<-.3,"physical switch enables only selected circuit %d"%i)
  for later in range(i+1,Grid.CIRCUITS.size()):check(not circuit_lit(later),"untouched later circuit remains off")
 check(table.checkin_waiting() and is_zero_approx(table.night.seconds),"precheck-in preparation does not consume shift time")
 check(table._guard_load_watts()==1160.,"all nine real loads measured without kettle")
 await align_target(table.breaker_bank.to_global(bounds.get_center()))
 check(panel_in_frame(bounds),"entire panel remains in frame after individual switch actions")
 await native_frame("breaker-panel-all-on")
 # Test-fixture enters the exact real paid shift without replaying check-in route.
 if not Context.checked_in(table):printerr("FAIL check in");quit(2);return
 table.set_process(false)
 table.night.seconds=420.;table.yard.observe(table.night,.1);table._refresh_environment()
 table.tea.heating=false
 # Capture the actual same camera and geometry with outdoor illumination only,
 # room circuit lit, and mains outage. No staged renders or overlays.
 var pose:=Transform3D(Basis.looking_at(Vector3(-.2,.82,1.05),Vector3.UP),Vector3(.1,1.55,-3.15))
 head.looking=false
 table.camera.transform=pose
 table.power_grid.toggle(7);table.power_grid.toggle(8);table._sync_breaker_bank(true)
 await native_frame("night-room-outside-only")
 table.power_grid.toggle(8);table._sync_breaker_bank(true)
 await native_frame("night-room-manual-ceiling")
 table.power_grid.toggle(7);table._sync_breaker_bank(true)
 table.power_grid.state.recovery=0.
 table.power_grid.state.hazard=maxf(0.,table.power_grid.threshold()-Grid.hazard_rate(table._guard_load_watts())*.1)
 table._advance_guard_power(.2)
 check(not table.power_available and not table.attention.state.power and table.power_grid.mask()==0 and dark_fixtures(),"real overload can trip midshift without kettle and opens every light breaker")
 table._refresh_environment();await native_frame("night-blackout")
 # Real repair controls; use fixture focus to enter diagnostic mode.
 check(Context.focus(table,"diagnostic"),"interior diagnostic remains selectable in blackout")
 await button(head.primary);await wait(.75)
 await button(table.diagnostic_button);await wait(.10)
 table.attention.update(8.);table._refresh_diagnostic()
 var masks:PackedInt32Array=table.attention.sequence.duplicate()
 check(masks.size()==5,"actual repair sequence unchanged")
 for mask in masks:
  for i in 3:
   if mask&(1<<i):await button(table.diagnostic_picks[i])
  await button(table.diagnostic_confirm)
 await wait(.8)
 check(table.power_available and table.tea.power_available and table.power_grid.mask()==0 and dark_fixtures(),"repair restores mains and kettle only: all nine lights stay off")
 table._lamp_action()
 check(table.power_grid.mask()==0 and dark_fixtures(),"inner switch cannot bypass outside panel")
 # Restored cabin keeps saved breaker mask and repair grace on reload.
 var saved:Dictionary=table.attention.state.duplicate(true)
 var restored:=Grid.new();restored.setup(table.night,saved)
 check(restored.mask()==0 and restored.state.recovery>0.,"repair and empty panel persisted")
 # Same real touch action after repair, deterministic walking setup for
 # focused fixture: full street approach is independently verified above.
 walker._reset_motion(Vector3(3.65,0.,-3.18))
 walker.active=true;walker.suspended=false;walker._set_outdoor(true)
 head.looking=true
 var eye:Vector3=walker.body.position+Vector3.UP*walker.EYE_HEIGHT
 var aim:=Transform3D(Basis.looking_at(table.breaker_bank.global_position-eye,Vector3.UP),eye)
 table.camera.transform=aim;head.wanted=aim;head._angles(aim.basis);head.refresh()
 for i in Grid.CIRCUITS.size():
  var k:="breaker_%d"%i
  check(Context.focus(table,k),"postrepair real breaker context %d"%i)
  await button(head.primary);await wait(.22)
  check(circuit_lit(i),"postrepair manual circuit %d"%i)
 check(table.power_grid.mask()==511 and table._guard_load_watts()==1160.,"all circuits restored manually even after outage")
 print("GUARD_POWER_RUNTIME_R15 ",checks-failure,"/",checks)
 quit(0 if failure==0 else 1)
