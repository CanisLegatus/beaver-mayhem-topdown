extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Rules=preload("res://scripts/jobs/freecell.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
var errors:=0
var checks:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 checks+=1
 if not ok:errors+=1;printerr("FAIL ",label)
 else:print("PASS ",label)
func click(b:Button):
 for down in [true,false]:
  var e:=InputEventMouseButton.new()
  e.button_index=MOUSE_BUTTON_LEFT;e.position=b.get_global_rect().get_center();e.pressed=down
  root.push_input(e,true);await process_frame
func snap(name:String):
 var a:=OS.get_cmdline_user_args()
 if a.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(a[0].path_join(name+".png"))
func run():
 root.size=Vector2i(960,540)
 var s:=Rules.create(42)
 s["night"]=Watch.create(42)
 var t:=Table.new();t.setup(s,func(_a):pass,true);root.add_child(t)
 await process_frame
 check(t.salt.toggle.visible and not t.salt.model.visible and not t.salt.fire.visible and not t.salt.aimed,"desk offers the explicit global draw action without auto-drawing")
 check(Context.window(t),"actual upward lookout gesture")
 await create_timer(.8).timeout
 check(s.night.outside and t.salt.toggle.text=="Ружьё" and t.salt.toggle.visible,"window offers explicit weapon button")
 check(not t.salt.model.visible and not t.salt.fire.visible and not t.salt.aimed,"window never auto-draws")
 await snap("01-window-clear")
 await click(t.salt.toggle)
 await create_timer(.65).timeout
 check(t.salt.aimed and t.salt.model.visible and t.salt.fire.visible,"button is sole input that draws weapon")
 await snap("02-after-button")
 await click(t.salt.toggle)
 await create_timer(.65).timeout
 check(not t.salt.model.visible and not t.salt.fire.visible and absf(t.camera.fov-56.)<.1,"lowering hides model and restores lens")
 check(Context.focus(t,"desk"),"real desk context")
 await click(t.head_look.primary)
 await create_timer(.8).timeout
 check(t.is_at_table() and not t.salt.aimed and not t.salt.model.visible,"return to desk stays unarmed")
 var origin:Vector3=t.camera.position
 await click(t.salt.toggle)
 await create_timer(1.5).timeout
 check(not s.night.outside and t.salt.aimed and t.salt.model.visible and t.camera.position.distance_to(origin)<.02,"global draw action from desk does not translate to the window")
 await click(t.salt.toggle)
 await create_timer(.65).timeout
 check(Context.focus(t,"desk"),"real desk context after lowering")
 await click(t.head_look.primary)
 await create_timer(.8).timeout
 check(Context.window(t),"actual lookout gesture again")
 await create_timer(.8).timeout
 check(s.night.outside and not t.salt.aimed and not t.salt.model.visible,"leaving and looking out again never draws")
 print("MANUAL DRAW ",checks-errors,"/",checks)
 quit(errors)
