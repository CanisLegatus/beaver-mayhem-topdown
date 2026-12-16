extends SceneTree
## Geometry and true touch proof over the actual rendered 3D guard stage.
## Optional -- --capture=/absolute/dir writes live renderer frames only.
const Rules=preload("res://scripts/jobs/freecell.gd")
const Guard=preload("res://scripts/jobs/freecell_table.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
var checks:=0
var failures:=0
var capture_dir:=""
func _initialize()->void:_run.call_deferred()
func check(v:bool,msg:String)->void:
 checks+=1
 if not v:failures+=1;printerr("FAIL 3D cutaways: ",msg)
func _frames(n:int=5)->void:
 for _i in n:await process_frame
func _capture(name:String)->void:
 if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 if image!=null and not image.is_empty():
  check(image.save_png(capture_dir.path_join(name+".png"))==OK,"saved actual framebuffer "+name)

func _world_window(t,at:Vector3)->bool:
 var eye:Vector3=t.camera.global_position
 var cross:=eye.lerp(at,(-4.28-eye.z)/(at.z-eye.z))
 return absf(cross.x)<4.5 and cross.y>1.06 and cross.y<3.13 and absf(absf(cross.x)-3.08)>.06

func _guard_check()->void:
 var s:=Rules.create(42);s.night=Night.create(42)
 var t:=Guard.new()
 t.setup(s,func(_a):pass,false)
 root.add_child(t);await _frames()
 var camera:Camera3D=t.camera
 var world:World3D=t.viewport.world_3d
 var first_rect:Rect2=t.view_button.get_global_rect()
 check(first_rect.size.y>=48 and t.reset_button.get_global_rect().size.y>=48,"48 logical pixel guarded table controls")
 check(t.glass.visible and t.glass.material_override.albedo_color.a<=.08,"real low-opacity pane spans the window rather than an opaque image")
 check(t.camera.projection==Camera3D.PROJECTION_ORTHOGONAL and t.cards.get_child_count()==52,"playable desk keeps the original card lens")
 await _capture("guard-at-table")
 Input.emulate_mouse_from_touch=false
 for pressed:bool in [true,false]:
  var e:=InputEventScreenTouch.new();e.position=t.view_button.get_global_rect().get_center();e.index=5;e.pressed=pressed
  root.push_input(e,true);await process_frame
 check(s.night.outside,"real touch enters window view")
 await create_timer(.55).timeout
 check(t.viewport.world_3d==world and t.camera==camera and t.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"one live perspective camera and real yard during transition")
 var frame:=Rect2(Vector2.ZERO,Vector2(t.viewport.size)).grow(-10.)
 for bag:Node3D in t.yard.bags:
  var focus:=bag.global_position+Vector3.UP*.29
  check(frame.has_point(camera.unproject_position(focus)) and _world_window(t,focus),"physical sack safe inside the lens and not occluded by sill or mullion")
 for index in 6:
  for at:Vector3 in [t.yard.visitor_entrance(index)+Vector3.UP*.65,t.yard.visitor_exit(index)+Vector3.UP*.65]:
   check(frame.has_point(camera.unproject_position(at)) and _world_window(t,at),"approach and exit remain visible through the real window")
 await _capture("guard-window-2000")
 t._process(.05)
 var counter:int=t.yard.visual_updates
 for _i in 35:t._process(.05)
 check(t.yard.visual_updates==counter,"static bags are not rewritten throughout a quiet interval")
 for phase:Array in [[.50,"guard-window-blue-hour"],[.98,"guard-window-dawn"]]:
  var target_time:float=Night.DURATION*float(phase[0])
  while s.night.seconds<target_time:
   if Night.active(s.night):
    Night.intercept(s.night,"dogs" if s.night.dogs<=0.0 else "bang")
   t._process(.05)
  await _capture(phase[1])
 t.queue_free();await _frames()

func _run()->void:
 var args:=OS.get_cmdline_user_args()
 root.size=Vector2i(1200 if "wide" in args else 960,540)
 for arg:String in args:
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 await _guard_check()
 print("Guard 3D topology: ",checks," checks, ",failures," failures. Display ",DisplayServer.get_name())
 quit(1 if failures>0 else 0)
