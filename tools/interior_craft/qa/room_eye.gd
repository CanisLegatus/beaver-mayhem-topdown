extends SceneTree
# Grab real gameplay scene geometry; second camera only, no added lights/materials.
func _initialize()->void:_run.call_deferred()
func _run()->void:
 var args:=OS.get_cmdline_user_args()
 var items=[
 ["chess","chess-shelf",Vector3(1.40,1.58,-1.34),Vector3(2.27,1.21,-2.61),52.],
 ["go","go-wood",Vector3(2.41,1.73,1.49),Vector3(1.08,1.26,.48),52.],
 ["billiards","cue-cabinet",Vector3(1.19,1.45,1.98),Vector3(2.78,1.07,1.18),55.],
 ["billiards","club-walls",Vector3(.32,1.67,-1.92),Vector3(-.21,1.49,3.55),69.],
 ["twenty_one","salon-seat",Vector3(-1.72,1.34,-.03),Vector3(.34,1.14,-1.95),58.]]
 root.size=Vector2i(1280,720)
 for it in items:
  var stage:Node3D=load("res://scripts/"+it[0]+"/stage.gd").new();root.add_child(stage)
  if stage.has_method("setup"):stage.setup()
  stage.set_process(false);stage.set_physics_process(false)
  var eye:=Camera3D.new();root.add_child(eye);eye.current=true;eye.position=it[2];eye.look_at(it[3]);eye.fov=it[4];eye.near=.04
  for i in 4:await process_frame
  await RenderingServer.frame_post_draw
  print("FRAME ",it[1],": ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," draws / ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," primitives")
  root.get_texture().get_image().save_png(args[0]+"/"+it[1]+".png")
  eye.queue_free();stage.queue_free();await process_frame
 quit()
