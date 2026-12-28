extends RefCounted
## Submit real draws in the scene's existing World3D before control is unlocked.
## Small staging views warm material/texture/render paths without changing the
## player's resolution. The optional final pass uses the actual player viewport.
const MAX_IDLE_MS:=25000
var view:SubViewport
var eye:Camera3D
var presentation:SubViewport
var active:SubViewport
var jobs:Array[Dictionary]=[]
var default_mask:=0xfffff
var on_restore:=Callable()
var on_draw:=Callable()
var pending:=false
var last_progress_ms:=0
var drawn:=0
var timed_out:=false
var unsupported:=false
var frames:Array[Dictionary]=[]

func setup(owner:Node,source:SubViewport,camera:Camera3D,views:Array[Dictionary])->void:
 jobs=views
 presentation=source
 unsupported=DisplayServer.get_name()=="headless" or not RenderingServer.render_loop_enabled
 if unsupported:return
 view=SubViewport.new();view.name="SceneWarmRenderTarget";view.size=Vector2i(128,72)
 view.gui_disable_input=true;view.world_3d=source.find_world_3d()
 view.msaa_3d=source.msaa_3d;view.use_hdr_2d=source.use_hdr_2d
 view.render_target_update_mode=SubViewport.UPDATE_DISABLED;owner.add_child(view)
 eye=Camera3D.new();eye.fov=camera.fov;eye.near=camera.near;eye.far=camera.far
 default_mask=camera.cull_mask;eye.cull_mask=default_mask;view.add_child(eye);eye.current=true
 last_progress_ms=Time.get_ticks_msec()

func step()->bool:
 if unsupported:return true
 if not is_instance_valid(view):return true
 if pending and Time.get_ticks_msec()-last_progress_ms>MAX_IDLE_MS:
  timed_out=true
  push_warning("3D render prewarm received no draw for %d ms after %d completed views" % [MAX_IDLE_MS,drawn])
  close()
  return true
 if pending:return false
 if jobs.is_empty():close();return true
 var job:Dictionary=jobs.pop_front()
 active=presentation if job.get("presentation",false) else view
 if active==view:
  eye.position=job.eye
  eye.look_at(job.toward)
  eye.cull_mask=int(job.get("mask",default_mask))
 var enter:Callable=job.get("enter",Callable())
 on_restore=job.get("restore",Callable())
 if enter.is_valid():enter.call()
 pending=true;last_progress_ms=Time.get_ticks_msec()
 on_draw=_drawn.bind(str(job.get("name","view")))
 RenderingServer.frame_post_draw.connect(on_draw,CONNECT_ONE_SHOT)
 active.render_target_update_mode=SubViewport.UPDATE_ONCE
 return false

func _drawn(label:String)->void:
 if not pending:return
 if is_instance_valid(active):
  frames.append({"name":label,"draw_calls":active.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)})
 if on_restore.is_valid():on_restore.call()
 on_restore=Callable()
 pending=false;drawn+=1
 active=null;on_draw=Callable()

func close()->void:
 if on_draw.is_valid() and RenderingServer.frame_post_draw.is_connected(on_draw):
  RenderingServer.frame_post_draw.disconnect(on_draw)
 on_draw=Callable()
 if on_restore.is_valid():on_restore.call()
 on_restore=Callable();pending=false
 if is_instance_valid(active):active.render_target_update_mode=SubViewport.UPDATE_DISABLED
 active=null
 if is_instance_valid(view):view.queue_free()
 view=null;eye=null;presentation=null;jobs.clear()
