extends SceneTree
const Lab=preload("res://scripts/jobs/guard_shift_lab.gd")
class Owner extends Node:
 var mode:="jobs"
 var low_quality:=false
 var lab_front:=false
 var separated:Node
const Hut=preload("res://scripts/jobs/guard_hut_exterior_r10.gd")
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
var checks:=0
var failed:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failed+=1;printerr("FAIL HUT: ",msg)
func button(b:Button)->void:
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=b.get_global_rect().get_center();event.index=4;event.pressed=pressed
  root.push_input(event,true);await process_frame
func blocked(verts:PackedVector3Array,a:Vector3,b:Vector3)->bool:
 for i in range(0,verts.size(),3):
  var hit:Variant=Geometry3D.segment_intersects_triangle(a,b,verts[i],verts[i+1],verts[i+2])
  if hit!=null:return true
 return false
func _test()->void:
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 var g:=Owner.new();root.add_child(g)
 var host:=Control.new();host.size=Vector2(960,540);g.add_child(host)
 var lab:=Lab.new();g.add_child(lab);lab.begin(g,host)
 var t=lab.screen.content
 while t.has_meta("guard_warming"):await process_frame
 var original_roof:Node3D=t.booth_roof
 var door_transform:Transform3D=t.supply.props.door.transform
 var collision_count:int=t.head_look.walk.collider_count
 var h:=t.booth_roof.get_node_or_null("GuardHutExteriorR10") as Node3D;check(is_instance_valid(h),"real guard lab already contains actual additive exterior")
 if not is_instance_valid(h):quit(2);return
 check(h.get_parent()==original_roof and h.transform==Transform3D.IDENTITY,"old ceiling retained and new exterior aligned with it")
 var world:=PackedVector3Array()
 var bounds:=AABB();var first:=true
 var count:=0
 for n:MeshInstance3D in h.find_children("*","MeshInstance3D",true,false):
  if not n.mesh:continue
  count+=1
  var box:AABB=n.global_transform*n.get_aabb()
  bounds=box if first else bounds.merge(box);first=false
  for v in n.mesh.get_faces():world.append(n.to_global(v))
 print("HUT bounds=",bounds," meshes=",count," tris=",world.size()/3)
 check(count>=12 and count<=20 and world.size()/3>3500,"batched model architecture, not simple rectangle")
 check(bounds.position.x<-1.78 and bounds.end.x>1.78 and bounds.end.y>3.1,"recognizable pitched roof and eaves")
 # Real center window aperture remains unobscured. Test several direct
 # valid firing/view lines through center and across the actual opening.
 var clear:=0
 for x in [-.24,0.,.24]:
  for y in [1.29,1.48,1.67]:
   if not blocked(world,Vector3(x,y,-4.04),Vector3(x,y,-5.7)):clear+=1
 check(clear==9,"all 9 real opening sightlines are physically clear")
 # Door leaf opening 0.744 m, existing operating threshold. The newly
 # added frame, toe and baseboard should not cross the walk aperture.
 var rear_clear:=0
 for x in [-.27,0.,.27]:
  for y in [.21,.81,1.52]:
   if not blocked(world,Vector3(x,y,-1.23),Vector3(x,y,-.55)):rear_clear+=1
 check(rear_clear==9,"rear passage entirely open")
 check(t.supply.props.door.transform==door_transform and t.head_look.walk.collider_count==collision_count,"door pivot and all existing collision data preserved")
 check(Hut.mount(t)==h,"no duplicate shell")
 # Operate actual door API used by user/courier/dog; verify the new shell
 # is not parented to leaf and stays fixed throughout the rotation.
 var pos:=h.global_transform
 t.supply.props.set_walk_door(true);await create_timer(.8).timeout
 check(t.supply.props.door.rotation.y< -1.5 and h.global_transform==pos,"rear door opens while exterior is fixed")
 t.supply.props.set_walk_door(false);await create_timer(.8).timeout
 check(absf(t.supply.props.door.rotation.y)<.03,"rear door closes on original trajectory")
 print("HUT R10 ",checks-failed,"/",checks)
 g.queue_free();await process_frame
 quit(0 if failed==0 else 1)
