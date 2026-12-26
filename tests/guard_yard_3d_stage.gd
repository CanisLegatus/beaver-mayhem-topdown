extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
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
 var cross:=eye.lerp(at,(-4.40-eye.z)/(at.z-eye.z))
 return absf(cross.x)<.36 and cross.y>1.202 and cross.y<1.789

func _guard_check()->void:
 var s:=Rules.create(42);s.night=Night.create(42)
 var t:=Guard.new()
 t.setup(s,func(_a):pass,"low" in OS.get_cmdline_user_args())
 root.add_child(t);await _frames()
 var camera:Camera3D=t.camera
 var world:World3D=t.viewport.world_3d
 var stock:Mesh=t.keeper_card_stock
 check(stock!=null and stock.get_aabb().size.is_equal_approx(Vector3(1.,.024,1.42)),"Sculta card stock keeps legacy picking footprint")
 check(stock!=null and t.cards.get_child(0).mesh==stock and t.cards.get_child(51).mesh==stock,"all 52 cards share one Sculta stock mesh")
 var first_rect:Rect2=t.dogs_button.get_global_rect()
 check(first_rect.size.y>=48 and t.reset_button.get_global_rect().size.y>=48,"48 logical pixel guarded table controls")
 check(t.booth_roof.visible and t.board_space.scale.is_equal_approx(Vector3.ONE*.117),"the roof stays put over the compact physical card table")
 check(t.camera.projection==Camera3D.PROJECTION_PERSPECTIVE and t.cards.get_child_count()==52,"physical desk has all cards and same perspective as the yard")
 var row:Array[Button]=[t.undo_button,t.stack_button,t.reset_button,t.new_button]
 for i in range(row.size()):
  check(row[i].size.y>=48. and row[i].get_rect().end.x<=960.,"48px action fits compact guard screen: "+row[i].text)
  if i>0:check(not row[i-1].get_rect().intersects(row[i].get_rect()),"bottom strip has space between "+row[i-1].text+" and "+row[i].text)
 check(Context.focus(t,"kettle") and t.head_look.primary.visible and t.head_look.secondary.visible and t.head_look.secondary.size.x>=48 and t.head_look.secondary.size.y>=48,"context drink picker remains a full touch target")
 Input.emulate_mouse_from_touch=false
 for choice:String in ["coffee","tea"]:
  for pressed:bool in [true,false]:
   var touch:=InputEventScreenTouch.new()
   touch.position=t.head_look.secondary.get_global_rect().get_center()
   touch.index=4;touch.pressed=pressed
   root.push_input(touch,true);await process_frame
  check(t.tea.chosen==choice,"native touch selects "+choice+" at current geometry quality")
 t._set_view(false,false) # restore the physical solitaire lens for projection checks
 var kettle_hit:Vector2=t.camera.unproject_position(t.tea.KETTLE+Vector3(0,.11,0))*t.table_hit.size/Vector2(t.viewport.size)
 check(Rect2(Vector2.ZERO,t.table_hit.size).has_point(kettle_hit) and t._pick(kettle_hit).x<0,"kettle projects separately from solitaire targets")
 var time:float=s.night.seconds
 t._tea_action()
 for _i in range(171):t._process(.1)
 check(t.tea.heat>.91 and t.tea.steam_nodes.any(func(puff):return puff.visible),"switch heats electric kettle and creates visible steam")
 check(s.night.seconds>time+11.,"tea does not pause the shift")
 t._process(1.1);t._tea_action();t._process(.60)
 check(t.tea.phase=="pour" and t.tea.stream.visible and t.tea.fill.visible,"hot kettle pours visible amber tea and fills a real cup")
 t._process(.8);t._tea_action();t._process(.9)
 check(t.tea.amount>.55 and t.tea.amount<.75,"drinking a sip drains only some of the cup")
 await _capture("guard-at-table")
 Input.emulate_mouse_from_touch=false
 check(Context.window(t),"actual quick window touch gesture")
 check(s.night.outside,"real touch enters window view")
 await create_timer(.67).timeout
 check(t.viewport.world_3d==world and t.camera==camera and t.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"one live perspective camera and real yard during transition")
 var frame:=Rect2(Vector2.ZERO,Vector2(t.viewport.size)).grow(-10.)
 for bag:Node3D in t.yard.bags:
  var focus:=bag.global_position+Vector3.UP*.29
  check(frame.has_point(camera.unproject_position(focus)) and _world_window(t,focus),"physical sack safe inside the lens and not occluded by sill or mullion")
 for index in 6:
  var from:Vector3=t.yard.visitor_entrance(index)
  var exit:Vector3=t.yard.visitor_exit(index)
  check(not _world_window(t,from+Vector3.UP*.65) and not _world_window(t,exit+Vector3.UP*.65),"cast appears and disappears behind side jambs, not in the window")
  var toward:Vector3=t.yard.sack_spots[index]
  var at:Vector3=t.yard.visitor_route(from,toward,.78,0.)+Vector3.UP*.65
  check(frame.has_point(camera.unproject_position(at)) and _world_window(t,at),"thief becomes visible before contact near the sacks")
 check(t.booth_roof.visible and not t.tea_button.visible and not t.drink_button.visible,"physical window retains ceiling and conceals desk controls")
 t.sky.apply_cloud_cover(0.)
 t.sky.update_sky(0.)
 check(t.sky.sun.visible and not t.sky.moon.visible,"evening initially shows sun")
 t.sky.update_sky(350.)
 check(t.sky.moon.visible and not t.sky.sun.visible,"moon takes over the dark sky")
 t.sky.update_sky(700.)
 check(t.sky.sun.visible and not t.sky.moon.visible,"sun returns in the morning")
 t.yard.update_traffic(0.)
 check(not t.yard.traffic.visible,"road clear outside an occasional pass")
 t.yard.update_traffic(320.)
 # Timer is deterministic but irregular; find a genuinely dark short pass.
 var pass_seconds:=0.0
 for second in range(230,460):
  t.yard.update_traffic(float(second))
  if t.yard.traffic.visible:pass_seconds=second;break
 var first_car_at:Vector3=t.yard.traffic.position
 t.yard.update_traffic(pass_seconds+.24)
 check(pass_seconds>0. and t.yard.traffic.visible and t.yard.traffic.position.distance_to(first_car_at)>1. and t.yard.beams[0].visible,"moving car and real local headlights follow the road")
 check(t.yard.road_spill.visible and t.yard.beams.all(func(beam):return not beam.shadow_enabled),"road spill is live without shadow maps")
 t.yard.update_traffic(20.0)
 check(t.yard.traffic.visible and not t.yard.road_spill.visible and not t.yard.beams[0].visible,"daylight pass has no headlight pools")
 t.yard.update_traffic(pass_seconds+8.)
 check(not t.yard.traffic.visible,"scenic vehicle is reused and dark after the pass")
 await _capture("guard-window-2000")
 t._process(.05)
 var counter:int=t.yard.visual_updates
 for _i in 35:t._process(.05)
 check(t.yard.visual_updates==counter,"static bags are not rewritten throughout a quiet interval")
 for phase:Array in [[.50,"guard-window-blue-hour"],[.98,"guard-window-dawn"]]:
  var target_time:float=Night.DURATION*float(phase[0])
  while s.night.seconds<target_time:
   t.attention.state.energy=1.0 # isolate scenery and sky time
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
