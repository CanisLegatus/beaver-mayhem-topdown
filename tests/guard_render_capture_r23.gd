extends SceneTree
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const Batches=preload("res://scripts/jobs/guard_rigid_batches.gd")
var comparisons:=0
var failures:=0
var capture_dir:=""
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
func wait_frames(n:int)->void:
 for i in n:
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw

func capture(t:Control,label:String)->Dictionary:
 await wait_frames(2)
 if DisplayServer.get_name()=="headless":return {}
 var v:SubViewport=t.viewport
 var im:=v.get_texture().get_image();im.convert(Image.FORMAT_RGBA8)
 if not capture_dir.is_empty():im.save_png(capture_dir.path_join(label+".png"))
 var draws:=v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
 var primitives:=v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
 var shadow:=v.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
 print("CAPTURE ",label," view=",v.size," draws=",draws," primitives=",primitives," shadow=",shadow)
 return {"image":im,"draws":draws,"primitives":primitives,"shadow":shadow}

func set_batches(t:Control,enabled:bool)->void:
 for node:Node in t.space.find_children("*","Node3D",true,false):
  if node.has_meta("guard_rigid_batch_records"):Batches.set_enabled(node,enabled)

func ab(t:Control,label:String)->void:
 set_batches(t,false)
 var a:=await capture(t,"r23_a_"+label)
 set_batches(t,true)
 var b:=await capture(t,"r23_b_"+label)
 if a.is_empty() or b.is_empty():return
 comparisons+=1
 var bytes_a:PackedByteArray=a.image.get_data()
 var bytes_b:PackedByteArray=b.image.get_data()
 var unequal:=0;var max_delta:=0;var squared:=0.
 for i in range(0,bytes_a.size(),4):
  var different:=false
  for c in 3:
   var delta:=absi(int(bytes_a[i+c])-int(bytes_b[i+c]))
   different=different or delta>0;max_delta=maxi(max_delta,delta);squared+=float(delta*delta)
  if different:unequal+=1
 var pixels:=float(bytes_a.size())/4.
 var rms:=sqrt(squared/(pixels*3.))
 print("RENDER AB ",label," calls=",a.draws,"→",b.draws," triangles=",a.primitives,"→",b.primitives," shadow=",a.shadow,"→",b.shadow," differing pixels=",unequal,"/",int(pixels)," rms=",rms," max=",max_delta)
 if b.draws>a.draws or b.primitives>a.primitives or b.shadow!=a.shadow or unequal!=0:failures+=1;printerr("FAIL AB ",label)

func verify_geometry(t:Control)->void:
 var batches:=0;var originals:=0;var indices:=0
 for node:Node in t.space.find_children("*","Node3D",true,false):
  if not node.has_meta("guard_rigid_batch_records"):continue
  for row:Dictionary in node.get_meta("guard_rigid_batch_records"):
   batches+=1;originals+=row.sources.size()
   var count:=0
   var first:MeshInstance3D=row.sources[0]
   var arrays:Array=first.mesh.surface_get_arrays(0)
   var one:int=arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX]!=null else arrays[Mesh.ARRAY_VERTEX].size()
   for i in row.sources.size():
    var m:MeshInstance3D=row.sources[i]
    count+=one
    if m.get_parent()!=row.batch.get_parent() or m.mesh.surface_get_arrays(0)!=arrays or m.transform!=row.transforms[i] or (row.casts[i]==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and m.visible) or (row.casts[i]!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and m.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY):
     failures+=1;printerr("FAIL rigid source geometry/parent/caster")
   if row.batch.multimesh.mesh!=first.mesh or row.batch.multimesh.instance_count!=row.sources.size():failures+=1;printerr("FAIL instance mesh/count")
   indices+=count
 if not "--guard-skip-rigid-install" in OS.get_cmdline_user_args() and (batches<1 or originals<=batches):failures+=1;printerr("FAIL no real instancing")
 print("BATCH_GEOMETRY groups=",batches," original_draws=",originals," merged_draws=",batches," included_triangles=",indices/3)

func pose(t:Control,eye:Vector3,target:Vector3)->void:
 t.camera.global_position=eye
 t.camera.look_at(target,Vector3.UP)
 t.camera.projection=Camera3D.PROJECTION_PERSPECTIVE
 t.camera.fov=75.
 t._refresh_environment()

func _test()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 root.size=Vector2i(640,360)
 var hand:=Watch.create_shift(0,13);var n:Dictionary=hand.night
 n.raids=[];n.radio={};n.chatter=[];n.raccoons=R.seed_state(int(n.seed),25,250.)
 var host:=JobPageContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var t:=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false);await process_frame
 if not Context.checked_in(t):printerr("FAIL check-in fixture");quit(2);return
 if DisplayServer.get_name()!="headless":t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 t.set_process(false);t.space.process_mode=Node.PROCESS_MODE_DISABLED
 n.seconds=345.
 t.attention.state.energy=1.;t.weather.observe(n.seconds)
 t.power_grid.state.mask=511;t._sync_breaker_bank(true)
 verify_geometry(t)
 if DisplayServer.get_name()=="headless":
  host.queue_free()
  for i in 4:OS.delay_msec(30);await wait_frames(1)
  quit(failures);return
 Engine.time_scale=0.00001
 pose(t,Vector3(.1,1.62,-2.4),Vector3(.2,.8,-4.2))
 if "full" in OS.get_cmdline_user_args():await ab(t,"interior_desk")
 pose(t,Vector3(0,1.447,-3.420),Vector3(0,.808,-3.808))
 await ab(t,"seated_desk")
 t.power_grid.state.mask=0;t._sync_breaker_bank(true);t._refresh_environment()
 if "full" in OS.get_cmdline_user_args():await ab(t,"seated_blackout")
 t.power_grid.state.mask=511;t._sync_breaker_bank(true);t._refresh_environment()
 pose(t,Vector3(.1,1.62,-2.4),Vector3(-1.9,1.1,-1.2))
 if "full" in OS.get_cmdline_user_args():await ab(t,"interior_rear")
 t.supply.props.cabinet_door.rotation.y=-1.60
 pose(t,Vector3(.65,1.40,-3.1),Vector3(2.42,1.45,-3.83))
 await ab(t,"cabinet_open")
 t.supply.props.cabinet_door.rotation.y=0.
 n.seconds=35.;t.weather.observe(n.seconds)
 pose(t,Vector3(2.42,1.62,-8.2),Vector3(0.,1.4,-12.))
 await ab(t,"yard_day")
 n.seconds=345.;t.weather.observe(n.seconds)
 pose(t,Vector3(2.42,1.62,-8.2),Vector3(0.,1.4,-12.))
 if "full" in OS.get_cmdline_user_args():await ab(t,"yard_night")
 pose(t,Vector3(1.7,1.62,2.4),Vector3(0.,1.4,-1.0))
 if "full" in OS.get_cmdline_user_args():await ab(t,"rear_yard")
 pose(t,Vector3(2.42,1.62,-8.2),Vector3(0.,1.4,-12.))
 if is_instance_valid(t.raccoons):
  var c=t.raccoons;c.state.phase="active";c.state.last=float(n.seconds)
  for a:Dictionary in c.state.actors:
   a.phase="yard";a.pos=Vector3(float(a.side)*(1.8+float(a.id%6)*.6),.04,-6.8-float(a.id%5)*1.1);a.next=0.
  c.advance(.02)
  c.state.service_due=float(n.seconds)-14.;c.state.service_at=c.state.service_due;c.state.service_end=float(n.seconds)+52.;c.state.phase="service";c.state.service_started=true;c.state.service_failure_selected=false
  for a:Dictionary in c.state.actors:a.panic_at=float(n.seconds)
  c.advance(.02)
  await ab(t,"yard_service")
 print("R23_VISUAL_AB ",comparisons-failures,"/",comparisons," failed=",failures)
 Engine.time_scale=1.
 host.queue_free();await wait_frames(1);quit(failures)
