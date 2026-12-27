extends SceneTree
const Entry=preload("res://scenes/port_city_entry_preview.tscn")
var out:=""
func _initialize()->void:_test.call_deferred()
func _pose(a:Node3D,p:Vector3,target:Vector3,file:String)->void:
 a.view.position=p;a.view.look_at(target,Vector3.UP)
 for i in 3:await RenderingServer.frame_post_draw
 var shot:=root.get_texture().get_image()
 if not shot.is_empty():shot.save_jpg(out.path_join(file+".jpg"),.95)
func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):out=a.trim_prefix("capture=")
 if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
 var p:=Entry.instantiate();root.add_child(p);await process_frame
 var a:Node3D=p.get_child(0);a.capture_only=true
 await _pose(a,Vector3(19,17,50),Vector3(-1,15,0),"terminal-three-quarter")
 await _pose(a,Vector3(0,2.1,30),Vector3(0,13,9),"terminal-street-level")
 await _pose(a,Vector3(-5.,3.12,16.),Vector3(2.,5.42,11.72),"terminal-entrance")
 await _pose(a,Vector3(-34.,62.,55.),Vector3(0,10,-10),"terminal-aerial")
 await _pose(a,Vector3(28.,25.,-56.),Vector3(-1.,8.,-13.),"terminal-dockside")
 quit()
