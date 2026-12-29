extends SceneTree
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
const Host=preload("res://scripts/intellectual/shared/host.gd")
var checks:=0
var failures:=0
func ck(value:bool,message:String)->void:
 checks+=1
 if not value:failures+=1;printerr("FAIL INTELLECTUAL CORE ",message)
func _initialize()->void:_test.call_deferred()
func wait_for_ready(h:Node)->bool:
 var deadline:=Time.get_ticks_msec()+10000
 while not h._ready_session and Time.get_ticks_msec()<deadline:await process_frame
 return h._ready_session
func wait_idle(h:Node)->bool:
 var deadline:=Time.get_ticks_msec()+10000
 while h.busy() and Time.get_ticks_msec()<deadline:await process_frame
 return not h.busy()
func _test()->void:
 root.size=Vector2i(960,540)
 var data:=Store.fresh();ck(Registry.rows().size()==21,"21 stable game IDs")
 Store.ensure_collection(data,"guard",42);ck(data.instances.size()==21,"shelf creates one unique physical copy per title")
 Store.ensure_collection(data,"guard",42);ck(data.instances.size()==21,"reopening shelf never duplicates")
 var cube:=Store.at(data,"guard","cabinet:rubik");ck(not cube.is_empty(),"physical Rubik copy located")
 var id:String=cube.id
 var room:=Node3D.new();root.add_child(room)
 var camera:=Camera3D.new();room.add_child(camera);camera.position=Vector3(0,.35,.24);camera.look_at(Vector3.ZERO);camera.current=true
 var anchor:=Node3D.new();room.add_child(anchor)
 var h:=Host.new();h.setup(data,id,anchor,camera,Vector2(.23,.23));root.add_child(h)
 ck(await wait_for_ready(h),"real module loaded/seeded in worker")
 if not h._ready_session:quit(1);return
 ck(is_instance_valid(h.surface) and h.surface.get_parent()==anchor,"real physical object mounted to explicit world anchor")
 var s:Dictionary=cube.state.duplicate(true)
 var actions:Array=h.provider.legal_actions(cube.state,0)
 ck(not actions.is_empty(),"provider legal moves")
 var move:Dictionary={}
 for a:Dictionary in actions:
  if a.get("type")=="turn":move=a;break
 ck(not move.is_empty() and h.action_requested(move),"turn dispatched to shared worker")
 ck(await wait_idle(h),"turn completes")
 ck(cube.state!=s and cube.revision>0,"physical instance state changed")
 var saved:Dictionary=cube.state.duplicate(true)
 h.set_focus(false);ck(not h.action_requested(move),"look away does not dispatch move")
 h.set_focus(true);ck(h.take_into_inventory(),"take same cube into canonical inventory")
 h.queue_free();await process_frame;await process_frame
 ck(Store.held(data).size()==1 and Store.held(data)[0].state==saved,"same partially solved cube stays in inventory")
 Store.ensure_collection(data,"guard",42);ck(data.instances.size()==21,"taken cube does not respawn")
 ck(Store.move(data,id,"home","desk"),"place same cube in other room")
 ck(not Store.move(data,id,"guard","cabinet:ghost_cube"),"cannot overwrite another physical item")
 data=Store.restore(bytes_to_var(var_to_bytes(data)))
 var restored:=Store.at(data,"home","desk");ck(restored.id==id and restored.state==saved,"save/restore preserves precise cross-location state")
 var other:=Node3D.new();room.add_child(other);other.position=Vector3(1,0,1);other.rotation.y=.6
 h=Host.new();h.setup(data,id,other,camera,Vector2(.23,.23));root.add_child(h)
 ck(await wait_for_ready(h),"same physical object reloads in second venue")
 ck(h.observation.status==saved.status and h.record.state==saved,"never rerolls unsolved puzzle")
 h.suspend();h.queue_free();room.queue_free();await process_frame
 print("INTELLECTUAL CORE ",checks-failures,"/",checks)
 quit(int(failures>0))
