extends RefCounted
## Pixel proof from the game viewport. No capture is produced with dummy drivers.
static func directory(fallback:String="")->String:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):return arg.trim_prefix("capture=")
 return fallback

static func frame(tree:SceneTree,name:String)->void:
 var folder:=directory()
 if folder.is_empty() or DisplayServer.get_name()=="headless":return
 if DirAccess.make_dir_recursive_absolute(folder)!=OK:push_error("Cannot make capture directory");return
 await tree.process_frame
 await RenderingServer.frame_post_draw
 var shot:=tree.root.get_texture().get_image()
 if shot==null or shot.is_empty() or shot.save_png(folder.path_join(name+".png"))!=OK:
  push_error("Could not save gameplay capture: "+name)
