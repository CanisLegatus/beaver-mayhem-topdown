extends "res://tests/guard_walk_runtime.gd"
var r13_checks:=0
var r13_fail:=0
func ck(ok:bool,msg:String)->void:
 r13_checks+=1
 if not ok:r13_fail+=1;printerr("FAIL R13: ",msg)
func ray(a:Vector3,b:Vector3)->Dictionary:
 return table.space.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,walker.MASK))
func mesh_hits(m:MeshInstance3D,a:Vector3,b:Vector3)->Array[Vector3]:
 var faces:=m.mesh.get_faces();var out:Array[Vector3]=[]
 for i in range(0,faces.size(),3):
  var hit:Variant=Geometry3D.segment_intersects_triangle(a,b,m.to_global(faces[i]),m.to_global(faces[i+1]),m.to_global(faces[i+2]))
  if hit!=null:out.append(hit)
 return out
func _test()->void:
 root.size=Vector2i(960,540);Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 while table.has_meta("guard_warming"):await process_frame
 ck(preload("res://tests/guard_context_fixture.gd").checked_in(table),"actual check-in")
 head=table.head_look;flow=table.supply;walker=head.walk
 for i in 4:await physics_frame
 var concrete:MeshInstance3D=table.supply.props.court.find_child("Rear continuous hardstand · concrete",true,false)
 ck(is_instance_valid(concrete),"exact original rear hardstand with physically cropped inner edge")
 if concrete:
  var cross_count:=0;var preserved:=0
  for x in [-2.57,-1.85,-.83,0.,.83,1.85,2.57]:
   for z in [-1.40,-1.30,-1.20,-1.10,-1.01]:
    if mesh_hits(concrete,Vector3(x,.13,z),Vector3(x,-.1,z)).size()==0:cross_count+=1
   for z in [-.81,-.60,-.32]:
    if mesh_hits(concrete,Vector3(x,.13,z),Vector3(x,-.1,z)).size()>0:preserved+=1
  ck(cross_count==35,"35 physical inward hardstand rays clear")
  ck(preserved==21,"21 genuine exterior support rays preserved")
  print("R13 COURT inward_clear ",cross_count,"/35 rear_support ",preserved,"/21")
 var floor_ok:=0;var floor_total:=0
 # Only actual shell surfaces (not dog bed or furniture). Floor remains original
 # Y=.018 everywhere, including rear corner board area. Narrow plank seam excluded.
 for z in [-4.26,-3.93,-3.31,-2.72,-2.07,-1.44,-1.13,-1.01]:
  for x in [-2.55,-2.38,-1.72,-.45,.35,1.57,2.38,2.55]:
   floor_total+=1;var y:=-1.
   for m:MeshInstance3D in table.booth.find_children("*","MeshInstance3D",true,false):
    if not String(m.name).contains("Cabin pine"):continue
    for h in mesh_hits(m,Vector3(x,.028,z),Vector3(x,-.085,z)):y=maxf(y,h.y)
   if absf(y-.018)<.0002:floor_ok+=1
 ck(floor_ok==floor_total,"continuous wood surface original unchanged height")
 print("R13 FLOOR ",floor_ok,"/",floor_total)
 # Nine actual hatch rays point upward at closed lid; attic glazing itself
 # remains separate recessed material in the real roof GLB.
 var hatch:=0
 for x in [-2.38,-2.13,-1.92]:
  for z in [-3.32,-3.12,-2.91]:
   var hit:=false
   for m:MeshInstance3D in table.booth_roof.find_children("*","MeshInstance3D",true,false):
    for p in mesh_hits(m,Vector3(x,2.40,z),Vector3(x,2.52,z)):
     if p.y>2.42 and p.y<2.51:hit=true
   if hit:hatch+=1
 ck(hatch==9,"closed physical hatch lid remains occluding opening")
 print("R13 HATCH ",hatch,"/9")
 var ladder:=0
 for i in 9:
  var y:=.245+float(i)*.235
  var hit:=ray(Vector3(-1.72,y,-3.10),Vector3(-2.51,y,-3.10))
  if not hit.is_empty() and hit.position.x>-2.50:ladder+=1
 ck(ladder==9,"every mortised rung has actual physical collider")
 print("R13 LADDER ",ladder,"/9")
 await button(walker.button);await wait(1.11)
 ck(walker.active,"stood from actual UI")
 ck(await walk_to(Vector3(.58,0.,-2.91)),"walked to user capture location")
 ck(await walk_to(Vector3(.05,0.,-2.45)),"walked behind physical desk chair via central aisle")
 ck(await walk_to(Vector3(-1.27,0.,-2.45)),"entered left approach from aisle")
 ck(await walk_to(Vector3(-1.32,0.,-3.10)),"walked up to ladder approach without obstruction")
 await align_target(Vector3(-2.24,1.22,-3.10))
 var stopped:bool=not await walk_to(Vector3(-2.51,0.,-3.10),1.2)
 ck(stopped and walker.body.position.x>-2.0 and walker.body.position.x< -1.60,"ladder cannot be walked through")
 ck(await walk_to(Vector3(-1.27,0.,-2.45)),"walked back past ladder to central aisle")
 ck(await walk_to(Vector3(.05,0.,-2.45)),"central passage preserved")
 print("R13 FLOOR/LADDER physical route ",r13_checks-r13_fail,"/",r13_checks)
 g.queue_free();await process_frame;quit(int(r13_fail>0))
