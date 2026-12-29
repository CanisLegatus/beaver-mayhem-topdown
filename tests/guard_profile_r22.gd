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
 return {"mean_us":roundi(sum/sorted.size()),"p95_us":sorted[mini(sorted.size()-1,floori(sorted.size()*.95))],"max_us":sorted.back(),"n":sorted.size()}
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
func sample(t:Control,label:String,frames:int)->void:
 t.guard_profile_reset();var real_frames:Array=[];var previous:=Time.get_ticks_usec()
 if DisplayServer.get_name()!="headless":frames=mini(frames,30)
 for i in frames:
  await process_frame
  var now:=Time.get_ticks_usec();real_frames.append(now-previous);previous=now
 t.guard_profile_enabled=false
 var result:Dictionary={}
 for key in t.guard_profile_parts:result[key]=summary(t.guard_profile_parts[key])
 print("PROFILE ",label," ",JSON.stringify(result)," wall=",JSON.stringify(summary(real_frames))," memory_mb=",Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.," render_calls=",t.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," physics_pairs=",Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
func _test()->void:
 root.size=Vector2i(640,360)
 var count:=25 if "mass" in OS.get_cmdline_user_args() else 0
 var hand:=Watch.create_shift(0,13);var n:Dictionary=hand.night
 n.raids=[];n.radio={};n.chatter=[];n.raccoons=R.seed_state(int(n.seed),count,250.)
 var host:=JobPageContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var t:=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false);await process_frame
 if not Context.checked_in(t):printerr("FAIL check-in fixture");quit(2);return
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
