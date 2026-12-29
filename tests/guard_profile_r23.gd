extends SceneTree
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
class GameSoundState extends RefCounted:
 var muted:=false
class GameContext extends RefCounted:
 var mode:="jobs"
 var sound:=GameSoundState.new()
class JobBoardContext extends RefCounted:
 var game:=GameContext.new()
class JobPageContext extends Control:
 var page:="shift"
 var board:=JobBoardContext.new()
func _initialize()->void:_test.call_deferred()
func summary(samples:Array)->Dictionary:
 if samples.is_empty():return {}
 var sorted:=samples.duplicate();sorted.sort()
 var sum:=0.
 for s in sorted:sum+=s
 return {"mean":sum/sorted.size(),"p50":sorted[mini(sorted.size()-1,ceili(sorted.size()*.50)-1)],"p95":sorted[mini(sorted.size()-1,ceili(sorted.size()*.95)-1)],"p99":sorted[mini(sorted.size()-1,ceili(sorted.size()*.99)-1)],"max":sorted.back(),"n":sorted.size()}
func scene_stats(t:Control,label:String)->void:
 var groups:Array=[]
 for child:Node in t.space.get_children():
  var meshes:Array=child.find_children("*","MeshInstance3D",true,false)
  if child is MeshInstance3D:meshes.push_front(child)
  var count:=0;var surfaces:=0;var shadows:=0
  for mesh in meshes:
   if mesh.mesh==null or not mesh.is_visible_in_tree():continue
   count+=1;surfaces+=mesh.mesh.get_surface_count()
   if mesh.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:shadows+=1
  if count>0:groups.append({"root":str(child.name),"visible_meshes":count,"surfaces":surfaces,"shadow_casters":shadows})
 groups.sort_custom(func(a,b):return a.surfaces>b.surfaces)
 print("SCENE_BUDGET ",label," ",JSON.stringify(groups))
func rss_kib()->int:
 # OS-specific, optional: Godot static memory is not process RSS or VRAM.
 var f:=FileAccess.open("/proc/self/status",FileAccess.READ)
 if f==null:return -1
 while not f.eof_reached():
  var line:=f.get_line()
  if line.begins_with("VmRSS:"):return int(line.trim_prefix("VmRSS:").strip_edges().get_slice(" ",0))
 return -1
func sample(t:Control,label:String,frames:int)->void:
 var native:=DisplayServer.get_name()!="headless"
 if native:frames=mini(frames,30)
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--frames="):frames=clampi(int(arg.get_slice("=",1)),8,900)
 t.guard_profile_reset()
 var stats:Dictionary={"wall_us":[],"draw_calls":[],"primitives":[],"objects":[],"physics_pairs":[]}
 var previous:=Time.get_ticks_usec()
 for i in frames:
  await process_frame
  var now:=Time.get_ticks_usec()
  stats.wall_us.append(now-previous);previous=now
  if native:
   stats.draw_calls.append(t.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
   stats.primitives.append(t.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
   stats.objects.append(t.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_OBJECTS_IN_FRAME))
  stats.physics_pairs.append(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
 t.guard_profile_enabled=false
 var cpu:Dictionary={}
 for key in t.guard_profile_parts:cpu[key]=summary(t.guard_profile_parts[key])
 var result:Dictionary={"phase":label,"mode":"rendered" if native else "headless","cpu_sections_us":cpu,"memory":{"godot_static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),"rss_kib":rss_kib(),"video_reported_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)}}
 for key in stats:result[key]=summary(stats[key])
 print("R23_PROFILE ",JSON.stringify(result))
func _test()->void:
 var started:=Time.get_ticks_usec()
 root.size=Vector2i(640,360)
 for arg in OS.get_cmdline_user_args():
  if arg=="--native-reference-size":root.size=Vector2i(2712,1220)
 var count:=25 if "mass" in OS.get_cmdline_user_args() else 0
 var hand:=Watch.create_shift(0,13);var n:Dictionary=hand.night
 n.raids=[];n.radio={};n.chatter=[];n.raccoons=R.seed_state(int(n.seed),count,250.)
 var host:=JobPageContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var t:=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false);await process_frame
 # Match the actual game Interface.fit_full_frame path.
 t.fit_full_frame(t.get_global_transform_with_canvas().affine_inverse()*root.get_visible_rect())
 await process_frame
 if not Context.checked_in(t):printerr("FAIL check-in fixture");quit(2);return
 print("R23_STARTUP ",JSON.stringify({"entry_to_checkin_us":Time.get_ticks_usec()-started,"rss_kib":rss_kib(),"godot_static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),"viewport_pixels":str(t.viewport.size),"msaa_3d":int(t.viewport.msaa_3d),"renderer":RenderingServer.get_current_rendering_method(),"engine":Engine.get_version_info().string}))
 if "--native-reference-size" in OS.get_cmdline_user_args() and (t.viewport.size!=Vector2i(2712,1220) or t.viewport.msaa_3d!=Viewport.MSAA_2X):
  printerr("FAIL native reference viewport / MSAA");quit(2);return
 if DisplayServer.get_name()!="headless":t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 t.sound.set_focused(true)
 var walk=t.head_look.walk
 walk.active=true;walk.suspended=false;walk.body.position=Vector3(.1,0.,-2.4);walk.current_position=walk.body.position;walk.previous_position=walk.body.position;t.head_look.looking=true
 for i in 12:await process_frame
 scene_stats(t,"interior")
 await sample(t,"idle_"+str(count),150)
 # Actual rendered first-person pivot sweep; not teleporting the player.
 t.head_look.yaw+=PI*.45
 await sample(t,"new_heading_"+str(count),150)
 # Fixture sets an actual forecast time and the existing yard camera; we
 # measure the renderer/work loop under weather, not artificially lowered
 # quality or an invented post-process.
 n.seconds=float(t.weather.plan.start)+22.;t.attention.state.energy=1.;t.weather.observe(n.seconds)
 walk._reset_motion(Vector3(2.42,.04,-8.2));walk._set_outdoor(true);t.head_look.yaw=0.
 t.power_grid.state.mask=511;t._sync_breaker_bank(true)
 for i in 12:await process_frame
 scene_stats(t,"storm_yard")
 await sample(t,"yard_storm_all_lights",150)
 # Real paid stock order, expedited to the actual arrival event fixture.
 var order:=Stock.make_counts(t.supply_stock);order.ammo=1;order.tea=1
 var delay:=Stock.place(t.supply_stock,n,order,true,func():return 100,func(_delta):return true)
 if delay>0:
  n.seconds=float(n.delivery.until)+.12
  await sample(t,"courier_arrival",150)
 if count>0:
  var c=t.raccoons;c.state.phase="active";c.state.last=float(n.seconds)
  for a:Dictionary in c.state.actors:
   a.phase="yard";a.pos=Vector3(float(a.side)*(1.8+float(a.id%6)*.6),.04,-6.8-float(a.id%5)*1.1);a.next=0.
  scene_stats(t,"mass_25")
  await sample(t,"mass_25",200)
  c.state.service_due=float(n.seconds)-14.;c.state.service_at=c.state.service_due;c.state.service_end=float(n.seconds)+52.;c.state.phase="service";c.state.service_started=true;c.state.service_failure_selected=false
  for a:Dictionary in c.state.actors:a.panic_at=float(n.seconds)
  await sample(t,"mass_service_crew",200)
 t.sound.set_focused(false)
 if is_instance_valid(t.raccoons):
  for v in t.raccoons.voices:v.stop()
  for v in t.raccoons.fight_voices:v.stop()
  for v in t.raccoons.pressure_voices:v.stop()
  if is_instance_valid(t.raccoons.team):t.raccoons.team.hide_all()
 host.queue_free()
 for i in 4:OS.delay_msec(30);await process_frame
 quit(0)
