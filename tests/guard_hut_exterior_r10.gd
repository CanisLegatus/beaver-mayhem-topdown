extends SceneTree
# Historical filename retained by CI; verifies R11 replacement architecture,
# not the obsolete R10 add-on. All rays use the actual imported triangle
# data (no opaque proxy box and no translucent window shader quads).
const Game=preload("res://scripts/game.gd")
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
var checks:=0
var failed:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failed+=1;printerr("FAIL HUT R11: ",msg)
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
func nearest(verts:PackedVector3Array,a:Vector3,b:Vector3)->float:
 var d:=INF
 for i in range(0,verts.size(),3):
  var hit:Variant=Geometry3D.segment_intersects_triangle(a,b,verts[i],verts[i+1],verts[i+2])
  if hit!=null:d=minf(d,a.distance_to(hit))
 return d
func mesh_verts(parent:Node3D)->PackedVector3Array:
 var world:=PackedVector3Array()
 if not is_instance_valid(parent):return world
 var nodes:Array=Array(parent.find_children("*","MeshInstance3D",true,false))
 if parent is MeshInstance3D:nodes.append(parent)
 for n:MeshInstance3D in nodes:
  if not n.mesh:continue
  # The real maintained OpenGlassSash nodes are transparent single panes
  # and never occlude gameplay. Structural leaves and mullions do count.
  if "glass" in String(n.name).to_lower() or String(n.name).begins_with("OpenGlassSash"):continue
  for v in n.mesh.get_faces():world.append(n.to_global(v))
 return world
func find_scene(parent:Node,path_tail:String)->Array[Node3D]:
 var found:Array[Node3D]=[]
 for n:Node3D in parent.find_children("*","Node3D",true,false):
  if n.scene_file_path.ends_with(path_tail):found.append(n)
 return found
func _test()->void:
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 var g:=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 var t=g.view.guard_lab.screen.content
 while t.has_meta("guard_warming"):await process_frame
 var shells:=find_scene(t.space,"keeper-shell-r11.glb")
 var roofs:=find_scene(t.space,"keeper-roof-r11.glb")
 var furnishings:=find_scene(t.space,"keeper-furnishings-r11.glb")
 check(shells.size()==1 and roofs.size()==1 and furnishings.size()==1,"one actual shell, one actual roof, one actual furnishings assembly")
 if shells.size()!=1 or roofs.size()!=1 or furnishings.size()!=1:quit(2);return
 var originals:=[find_scene(t.space,"keeper-window.glb").size(),find_scene(t.space,"keeper-roof.glb").size(),find_scene(t.space,"keeper-dressing.glb").size(),find_scene(t.space,"keeper-exterior-r10.glb").size()]
 check(originals==[0,0,0,0] and t.booth_roof.get_node_or_null("GuardHutExteriorR10")==null,"no hidden legacy geometry or duplicate roof")
 check(shells[0]==t.booth and roofs[0]==t.booth_roof,"actual game uses replacement shell/roof")
 var shell:=mesh_verts(shells[0])
 var world:=shell.duplicate();world.append_array(mesh_verts(roofs[0]));world.append_array(mesh_verts(furnishings[0]))
 var minp:=Vector3.INF;var maxp:=-Vector3.INF
 for v in world:minp=minp.min(v);maxp=maxp.max(v)
 print("HUT R11 BOUNDS ",minp," ",maxp," real triangles ",world.size()/3)
 check(world.size()/3>30000 and world.size()/3<95000 and maxp.y>3.9 and minp.x<-2.9 and maxp.x>2.9,"batched actual pitched roof, chimney, 3D furnishings and cladding")
 var width:=nearest(shell,Vector3(0,1.10,-2.70),Vector3(-4,1.10,-2.70))+nearest(shell,Vector3(0,1.10,-2.70),Vector3(4,1.10,-2.70))
 check(width>5.28 and width<5.35,"measured internal width 5.3 metres")
 var clear:=0
 for x in [-.24,0.,.24]:
  for y in [1.29,1.48,1.67]:
   if not blocked(world,Vector3(x,y,-4.04),Vector3(x,y,-5.7)):clear+=1
 check(clear==9,"9 exact central sightlines through actual window clear")
 var rear_clear:=0
 for x in [-.27,0.,.27]:
  for y in [.21,.81,1.52]:
   if not blocked(world,Vector3(x,y,-1.23),Vector3(x,y,-.55)):rear_clear+=1
 check(rear_clear==9,"9 clear physical doorway aperture rays, no cosmetic crossbars")
 var aisle:=0
 for x in [-.78,-.35,0.,.36,.60]:
  for y in [.20,.71,1.39]:
   if not blocked(world,Vector3(x,y,-2.92),Vector3(x,y,-1.10)):aisle+=1
 check(aisle==15,"15 real triangle checks of furniture aisle at body heights")
 # Behind the real rear threshold there are no planter obstructions at
 # eye/body heights along the rightward outer walking corridor.
 var path_clear:=0
 for z in [-.49,-.40,-.32]:
  for y in [.24,.76,1.5]:
   if not blocked(world,Vector3(.52,y,z),Vector3(3.2,y,z)):path_clear+=1
 check(path_clear==9,"rear hanging planter stays above 9 actual walking lines")
 var door:Node3D=t.supply.props.door
 var begin:Transform3D=door.transform
 var collision_count:int=t.head_look.walk.collider_count
 check(begin.origin.distance_to(Props.DOOR_AT)<.001 and is_equal_approx(door.scale.x,Props.DOOR_SCALE_X),"original rear door hinge/leaf dimensions are unchanged")
 var fixed:=roofs[0].global_transform
 t.supply.props.set_walk_door(true);await create_timer(.8).timeout
 check(door.rotation.y< -1.5 and roofs[0].global_transform==fixed,"actual rear door opens while new shell remains fixed")
 t.supply.props.set_walk_door(false);await create_timer(.8).timeout
 check(absf(door.rotation.y)<.03 and t.head_look.walk.collider_count==collision_count and door.position.distance_to(begin.origin)<.001,"real rear door closes preserving hinge and collision data")
 print("HUT R11 ",checks-failed,"/",checks," WIDTH ",width," WINDOW ",clear," REAR ",rear_clear," AISLE ",aisle," OUTSIDE ",path_clear)
 g.queue_free();await process_frame
 quit(0 if failed==0 else 1)
