extends SceneTree
# Real public menu → local guard contract; no alternate geometry.
const Game=preload("res://scripts/game.gd")
const Isolation=preload("res://scripts/jobs/guard_room_isolation.gd")
var checks:=0
var failures:=0
func ck(ok:bool,what:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL R31 wall: ",what)
func _initialize()->void:_test.call_deferred()
func click(b:Button)->void:
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.button_index=MOUSE_BUTTON_LEFT;event.position=b.get_global_rect().get_center();event.pressed=pressed
  root.push_input(event,true);await process_frame
 await process_frame
func _test()->void:
 root.size=Vector2i(960,540)
 var g:=Game.new();root.add_child(g);await process_frame
 await click(g.view.panel.get_node("FrontMenu").actions.Districts)
 await click(g.view.panel.get_node("OpenTestJobs"))
 await click(g.view.panel.get_node("GuardShiftLab"))
 var t=g.view.guard_lab.screen.content
 var began:=Time.get_ticks_msec()
 while t.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 ck(not t.has_meta("guard_warming"),"public guard loading completed")
 var backing=t.booth.find_child("GuardTimberCore",true,false) as MeshInstance3D
 ck(is_instance_valid(backing),"new timber core in actual live guard")
 if not is_instance_valid(backing):g.queue_free();await process_frame;quit(1);return
 var inside=backing.find_child("RoomFaceOnly",true,false) as MeshInstance3D
 ck(is_instance_valid(inside),"inside/outside split in real booth")
 if not is_instance_valid(inside):g.queue_free();await process_frame;quit(1);return
 ck(backing.layers==1 and inside.layers==Isolation.ROOM_LAYER,"core draw layers")
 ck(backing.has_meta("guard_walk_collider") and inside.has_meta("guard_walk_collider") and backing.find_children("*","CollisionShape3D",true,false).is_empty(),"optical backing adds no duplicate collision")
 ck(t.head_look.walk.collider_count>0,"real player walking colliders built")
 var inward:=0
 var outward:=0
 for node:MeshInstance3D in t.booth.find_children("*","MeshInstance3D",true,false):
  var parent_name=String(node.get_parent().name)
  if "Cabin pine" not in String(node.name) and not (node.name=="RoomFaceOnly" and "Cabin pine" in parent_name):continue
  for i in node.mesh.get_surface_count():
   var arr=node.mesh.surface_get_arrays(i)
   var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
   var ids:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
   for k in range(0,ids.size(),3):
    var at=(v[ids[k]]+v[ids[k+1]]+v[ids[k+2]])/3.
    if at.y<.024 or at.y>2.445:continue
    var inner_surface=absf(absf(at.x)-2.652)<.00001 or absf(at.z+4.402)<.00001 or absf(at.z+.938)<.00001
    var outer_surface=absf(absf(at.x)-2.74)<.00001 or absf(at.z+4.49)<.00001 or absf(at.z+.85)<.00001
    if inner_surface:
     inward+=1;ck(node.layers==Isolation.ROOM_LAYER,"actual inner wall triangle lighting")
    if outer_surface:
     outward+=1;ck(node.layers==1,"actual outer wall triangle lighting")
 ck(inward==354 and outward==354,"correct original wall face counts")
 var portals=t.cozy.portals
 ck(is_instance_valid(portals.front_door) and portals.windows.size()==2 and portals.moving_meshes.size()>2,"actual portal leaves remain")
 ck(is_instance_valid(t.supply.props.door),"rear door remains")
 ck(portals.toggle("front_door",Vector3(-1.97,1.10,-3.65)),"door interacts through real portal")
 await create_timer(.65).timeout
 ck(absf(portals.front_door.rotation.y)>1.0,"door actual opening rotation")
 ck(portals.toggle("front_door",Vector3(-1.97,1.10,-3.65)),"door closes")
 await create_timer(.65).timeout
 ck(absf(portals.front_door.rotation.y)<.01,"door actual closed")
 print("R31 GUARD WALL menu inward=",inward," outward=",outward," checks=",checks-failures,"/",checks)
 g.queue_free();await process_frame
 quit(int(failures>0))
