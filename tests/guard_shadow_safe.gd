extends SceneTree
const PowerFixture=preload("res://tests/guard_power_fixture.gd")
## Native A/B of the exact gameplay scene. No A/B pair alters the clock, lens,
## actor transforms, shadow quality, or render resolution between frames.
const Game=preload("res://scripts/game.gd")
const FULL:={"water":1,"tea":10,"coffee":5,"food":5,"ammo":20}
var g
var table
var flow
var proof:=""
var checks:=0
var failed:=0
var comparisons:=0
var reductions:=0
var original:Dictionary={}
var framesize:=Vector2i(2048,921)
var late_only:=false

func _initialize()->void:_test.call_deferred()

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failed+=1;printerr("FAIL guard shadows: ",label)

func wait_frames(n:=3)->void:
 for _frame:int in n:
  await process_frame
  await RenderingServer.frame_post_draw

func tap(button:Control)->void:
 if not is_instance_valid(button) or not button.is_visible_in_tree() or button.get("disabled")==true:
  check(false,"usable touch "+str(button));return
 for press:bool in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=button.get_global_rect().get_center();event.pressed=press;event.index=4
  root.push_input(event,true);await process_frame

func wait_motion()->void:
 var deadline:=Time.get_ticks_msec()+18000
 while table.view_in_motion and Time.get_ticks_msec()<deadline:await process_frame
 check(not table.view_in_motion,"camera completes its actual tween")
 await wait_frames(2)

func capture()->Dictionary:
 await wait_frames(1)
 var v:SubViewport=table.viewport
 var image:=v.get_texture().get_image()
 image.convert(Image.FORMAT_RGBA8)
 return {
  "draws":v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
  "visible":v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
  "shadow":v.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
  "image":image
 }

func preserved()->bool:
 for mesh:GeometryInstance3D in original:
  if mesh.cast_shadow!=original[mesh]:return false
 return true

func native_contract(label:String)->void:
 var rect:Rect2=table.table_hit.get_global_rect()
 var expected:=Vector2i((rect.size*Vector2(root.size)/root.get_visible_rect().size).round())
 check(g.graphics.resolution=="native" and table.viewport.size==expected and table.viewport.msaa_3d==Viewport.MSAA_2X,
  label+" physical "+str(table.viewport.size)+" == "+str(expected)+"; native 2x MSAA")
 check(table.salt.get_global_rect().is_equal_approx(rect),label+" aim overlay retains its exact viewport rect")

func _view(name:String,look:=0)->void:
 flow.mode=name
 flow.bag_look=look
 table._switch_guard_view("desk" if name.is_empty() else "supply",false)
 # _switch_guard_view restores the ordinary desk mode automatically.
 flow._sync_camera_visibility()

func ab(label:String,eligible:bool)->void:
 flow.rear_shadow_culling=false
 flow._sync_camera_visibility()
 check(preserved(),label+" original shadow mode")
 var baseline:=await capture()
 var size_before:Vector2i=table.viewport.size
 var aa_before:int=table.viewport.msaa_3d
 flow.rear_shadow_culling=true
 flow._sync_camera_visibility()
 check((not flow._interior_caster_modes.is_empty())==eligible,label+" caster scope")
 var optimized:=await capture()
 check(table.viewport.size==size_before and table.viewport.msaa_3d==aa_before,label+" physical size and AA invariant")
 var a:Image=baseline.image
 var b:Image=optimized.image
 var same:=a.get_size()==b.get_size() and a.get_data()==b.get_data()
 comparisons+=1
 check(same,label+" decoded RGBA pixel equality")
 check(int(baseline.draws)>0 and baseline.visible==optimized.visible,label+" actual visible triangles unchanged")
 check(baseline.draws>=optimized.draws and baseline.shadow>=optimized.shadow,label+" shadow work never increases")
 if int(baseline.draws)>int(optimized.draws):reductions+=1
 print("SHADOW A/B ",label," view=",size_before," draws=",baseline.draws,"→",optimized.draws,
  " shadow=",baseline.shadow,"→",optimized.shadow," identical=",same)
 if not proof.is_empty() and (not same or label in ["dusk_approach","dusk_door","dawn_bag_right"]):
  check(a.save_png(proof.path_join(label+"_base.png"))==OK and b.save_png(proof.path_join(label+"_safe.png"))==OK,label+" real proof frames saved")

func light_at(seconds:float,blackout:bool)->void:
 table.night.seconds=seconds
 table.quiet_paint=0.
 table.set_guard_power_available(not blackout)
 if not blackout:PowerFixture.all_on(table)
 table._process(.01)
 flow.props.set_process(false)

func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):proof=a.trim_prefix("capture=")
  elif a=="small":framesize=Vector2i(960,432)
  elif a=="late":late_only=true
 if DisplayServer.get_name()=="headless":
  printerr("guard shadow A/B requires graphical Godot");quit(2);return
 Input.emulate_mouse_from_touch=false
 root.content_scale_size=Vector2i(960,540)
 root.size=framesize
 g=Game.new()
 g.low_quality=false
 root.add_child(g);await wait_frames()
 g.graphics.resolution="native"
 print("SHADOW START: physical window ",root.size)
 await tap(g.view.panel.get_node("FrontMenu").actions.Districts)
 await tap(g.view.panel.get_node("OpenTestJobs"))
 await tap(g.view.panel.get_node("GuardShiftLab"))
 var lab=g.view.guard_lab
 print("SHADOW START: mounted guard scene from real controls")
 table=lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(1);return
 check(not table.has_meta("guard_warming") and is_instance_valid(table.supply),"real touch-driven shift warmed")
 if not is_instance_valid(table.supply):quit(2);return
 flow=table.supply
 check(root.size==framesize,"actual physical window reaches "+str(framesize))
 native_contract("desk")
 for p:GeometryInstance3D in table.cozy.find_children("*","GeometryInstance3D",true,false):original[p]=p.cast_shadow
 check(not original.is_empty() and table.sunlight.shadow_enabled,"no quality shortcut: full original sun shadows")
 # Test both sides of a true live camera tween entered via touch.
 await tap(flow.rear)
 check(table.view_in_motion and preserved() and table.yard.visible,"entry tween retains original casters/front yard")
 await wait_motion()
 check(flow.mode=="door" and not flow._interior_caster_modes.is_empty() and not table.yard.visible,"settled rear culling")
 await tap(flow.return_button)
 check(table.view_in_motion and preserved() and table.yard.visible,"back tween restores original casters immediately")
 await wait_motion()
 await tap(table.view_button)
 await wait_motion()
 check(table.night.outside and preserved() and table.yard.visible,"front yard restored")
 await tap(table.view_button)
 await wait_motion()
 await tap(table.dog_button)
 await wait_motion()
 check(table.dog_view and preserved() and table.yard.visible,"Zhuchka view restored")
 await tap(table.dog_button)
 await wait_motion()
 check(table.is_at_table(),"control returns to real desk")
 native_contract("returned to desk")
 # Freeze the visible simulation only for A/B capture, with ordinary scene
 # light/camera logic used to produce every fixture.
 table.set_process(false)
 table.space.process_mode=Node.PROCESS_MODE_DISABLED
 var settings:int=table.sunlight.directional_shadow_mode
 var distance:float=table.sunlight.directional_shadow_max_distance
 var moments:=[["dusk",33.2,false],["night",345.,false],["blackout",345.,true],["dawn",695.,false]]
 for moment:Array in moments:
  var label:String=moment[0]
  if late_only and label in ["dusk","night"]:continue
  light_at(moment[1],moment[2])
  _view("delivery_approach")
  flow.props.show_delivery("approach",{},.30)
  await ab(label+"_approach",true)
  _view("door")
  flow.props.show_delivery("knock",{},.30)
  await ab(label+"_door",true)
  flow.props.show_delivery("open",FULL,.30)
  for angle:int in [-1,0,1]:
   _view("bag",angle)
   await ab(label+"_"+["bag_left","bag","bag_right"][angle+1],true)
  if label=="dusk":
   _view("claim",0)
   await ab("dusk_claim",true)
 _view("")
 await ab("return_desk",false)
 check(table.sunlight.directional_shadow_mode==settings and is_equal_approx(table.sunlight.directional_shadow_max_distance,distance),
  "directional cascade mode and range never changed")
 native_contract("final")
 check(reductions>0,"submits less shadow work on at least one real rear camera")
 print("GUARD SHADOW SAFE ",checks-failed,"/",checks,"; PIXEL PAIRS ",comparisons,"; DRAW REDUCTIONS ",reductions)
 g.queue_free();await wait_frames(2);quit(int(failed>0))
