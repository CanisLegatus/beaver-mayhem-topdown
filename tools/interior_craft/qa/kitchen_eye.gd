extends SceneTree
func _initialize()->void:_run.call_deferred()
func _run()->void:
 var args:=OS.get_cmdline_user_args()
 var st=load("res://scripts/kitchen/stage.gd").new();root.add_child(st)
 root.size=Vector2i(1280,720)
 var cam:Camera3D=st.camera
 for view in [["kitchen-wide",Vector3(.0,1.58,2.1),Vector3(-.25,1.10,-2.5),61.],["pantry",Vector3(-.50,2.13,-1.05),Vector3(-1.6,2.15,-2.76),51.],["sink",Vector3(.82,1.62,-1.65),Vector3(.45,1.04,-2.58),51.],["supper",Vector3(.14,1.46,2.27),Vector3(1.75,.71,.64),56.]]:
  cam.global_position=view[1];cam.look_at(view[2]);cam.fov=view[3]
  for i in 4:await process_frame
  await RenderingServer.frame_post_draw
  print("FRAME ",view[0],": ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," draws / ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," primitives")
  root.get_texture().get_image().save_png(args[0]+"/"+view[0]+".png")
 st.queue_free();await process_frame;quit()
