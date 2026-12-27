extends SceneTree
const Entry=preload("res://scenes/port_hub_preview.tscn")
var h
var out:=""
func _initialize()->void:_test.call_deferred()
func _shot(f:String,position:Vector3,target:Vector3)->void:
 h.body.position=position;h.body.velocity=Vector3.ZERO
 var d:=(target-(position+Vector3.UP*1.6)).normalized();h.yaw=atan2(-d.x,-d.z);h.pitch=asin(d.y)
 for i in 5:await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_jpg(out.path_join(f+".jpg"),.95)
func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):out=a.trim_prefix("capture=")
 if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
 var p:=Entry.instantiate();root.add_child(p);await process_frame
 h=p.get_child(0)
 h.floor_no=0;h._build_floor(0);h.pier.visible=false
 for i in [0,2,3,4]:h.room_open_states[i]=true
 h._build_floor(0)
 await _shot("tidefolk-r4-lower-corridor",Vector3(0,.023,-8.),Vector3(0,1.30,8.))
 await _shot("tidefolk-r4-shell-archive",Vector3(-3.41,.023,-5.61),Vector3(-7.20,1.25,-5.45))
 await _shot("tidefolk-r4-council",Vector3(4.09,.023,.34),Vector3(7.31,1.20,.68))
 await _shot("tidefolk-r4-hatchery",Vector3(-3.69,.023,6.1),Vector3(-7.31,1.02,6.68))
 h.stop_audio()
 quit()
