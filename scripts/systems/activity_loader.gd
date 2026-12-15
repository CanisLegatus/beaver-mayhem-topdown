extends RefCounted

## Keep the current frame interactive long enough for the modal to be presented
## before asking the resource loader to parse or fetch an activity script.
static func load_script(owner:Node,path:String,still_current:Callable)->GDScript:
 if not is_instance_valid(owner) or not owner.is_inside_tree() or not bool(still_current.call()):return null
 var tree:=owner.get_tree()
 await tree.process_frame
 await tree.process_frame
 if not is_instance_valid(owner) or not owner.is_inside_tree() or not bool(still_current.call()):return null
 var err:=ResourceLoader.load_threaded_request(path,"GDScript")
 var state:=ResourceLoader.load_threaded_get_status(path)
 if err!=OK and state not in [ResourceLoader.THREAD_LOAD_IN_PROGRESS,ResourceLoader.THREAD_LOAD_LOADED]:return null
 while state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
  await tree.process_frame
  if not is_instance_valid(owner) or not owner.is_inside_tree() or not bool(still_current.call()):return null
  state=ResourceLoader.load_threaded_get_status(path)
 if state!=ResourceLoader.THREAD_LOAD_LOADED:return null
 return ResourceLoader.load_threaded_get(path) as GDScript
