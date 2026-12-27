extends SceneTree
const Entry=preload("res://scenes/port_hub_preview.tscn")
var h
var out:=""
func _initialize()->void:_test.call_deferred()
func _pose(p:Vector3,target:Vector3,file:String)->void:
 var d:=(target-(p+Vector3.UP*1.6)).normalized()
 h.body.position=p;h.body.velocity=Vector3.ZERO
 h.yaw=atan2(-d.x,-d.z);h.pitch=asin(d.y)
 for i in 4:await RenderingServer.frame_post_draw
 var shot:=root.get_texture().get_image()
 if not shot.is_empty():shot.save_jpg(out.path_join(file+".jpg"),.95)
func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):out=a.trim_prefix("capture=")
 if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
 var p:=Entry.instantiate();root.add_child(p);await process_frame
 h=p.get_child(0)
 for i in 3:await RenderingServer.frame_post_draw
 await _pose(Vector3(0,h.HEIGHT+.02,-19.05),Vector3(-6.19,h.HEIGHT+.48,-28.04),"port-r3-dock-and-trawler")
 h.room_open_states[6]=true;h._build_floor(1)
 await _pose(Vector3(-3.48,h.HEIGHT+.02,-5.77),Vector3(-6.24,h.HEIGHT+1.00,-6.47),"port-r3-market")
 await _pose(Vector3(-4.689,h.HEIGHT+.02,-6.32),Vector3(-5.83,h.HEIGHT+1.0,-7.244),"port-r3-ice-catch")
 h.floor_no=0;h._build_floor(0);h.pier.visible=false
 h.room_open_states[0]=true;h._build_floor(0)
 await _pose(Vector3(-4.22,.025,-6.72),Vector3(-5.89,1.22,-5.85),"port-r3-vault")
 quit()
