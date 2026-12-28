extends "res://tests/guard_walk_runtime.gd"
var r14_checks:=0
var r14_fail:=0
func ck(ok:bool,msg:String)->void:
 r14_checks+=1
 if not ok:r14_fail+=1;printerr("FAIL R14 interior: ",msg)
func find_mat(parent:Node,needle:String)->MeshInstance3D:
 for m:MeshInstance3D in parent.find_children("*","MeshInstance3D",true,false):
  if not m.mesh:continue
  for i in m.mesh.get_surface_count():
   var mat:=m.get_active_material(i)
   if mat and mat.resource_name.contains(needle):return m
 return null
func _test()->void:
 root.size=Vector2i(960,540);Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 while table.has_meta("guard_warming"):await process_frame
 ck(preload("res://tests/guard_context_fixture.gd").checked_in(table),"actual guard shift check-in")
 head=table.head_look;flow=table.supply;walker=head.walk
 var cozy:Node3D=table.cozy
 var details:Node3D=cozy.keeper_details
 var body:=find_mat(cozy,"Ceramic cream")
 ck(is_instance_valid(body),"original physical four ceramic jar bodies present")
 if body:
  var jar_material:=body.get_active_material(0) as StandardMaterial3D
  ck(is_instance_valid(jar_material.albedo_texture),"hardware labels are albedo UV of actual jar-body geometry")
  if jar_material.albedo_texture:
   ck(jar_material.albedo_texture.get_size()==Vector2(1024,1024),"four individually printed texture rows imported")
  var arrays:Array=body.mesh.surface_get_arrays(0)
  var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
  var individual:=[0,0,0,0];var bad_uv:=0
  for i in verts.size():
   var p:=body.to_global(verts[i]);var jar:=roundi((p.z+2.50)/.125)
   if jar<0 or jar>3:bad_uv+=1;continue
   if floori(clampf(uv[i].y,0.,.9999)*4.)!=jar:bad_uv+=1
   individual[jar]+=1
  ck(individual.min()>280 and bad_uv==0,"all actual jar vertices use distinct correct label UV rows")
  print("R14 JARS ",individual," bad UV=",bad_uv)
 # Old floating label plaques were the R12 printed atlas's little quads at
 # x=-2.3035, y=.827..869, z=-2.528..-2.097. No printed overlay remains there.
 var old_print:=find_mat(details,"R12 print atlas")
 ck(is_instance_valid(old_print),"existing original duty texts preserved")
 if old_print:
  var old_count:=0
  for v in old_print.mesh.get_faces():
   var p:=old_print.to_global(v)
   if absf(p.x+2.3035)<.004 and p.y>.82 and p.y<.89 and p.z>-2.54 and p.z<-2.06:old_count+=1
  ck(old_count==0,"no flat planes floating at old jar-label positions")
 var wall:=find_mat(details,"R14 faded keeper wall print")
 ck(is_instance_valid(wall),"rear wall actual calendar and safety plaque both installed")
 if wall:
  var wall_mat:=wall.get_active_material(0) as StandardMaterial3D
  ck(wall_mat.albedo_texture!=null,"real wall print texture")
  var left:=0;var right:=0;var bad:=0
  for v in wall.mesh.get_faces():
   var p:=wall.to_global(v)
   if p.x<-.6:left+=1
   elif p.x>.6:right+=1
   else:bad+=1
   if p.z< -1.02 or p.z>-.94:bad+=1
  ck(left==6 and right==6 and bad==0,"prints mounted on rear frame planes, clear of doorway")
 var coat:=find_mat(details,"R14 washed slate twill")
 ck(is_instance_valid(coat),"real folded coat with sleeves")
 if coat:
  var fabric:=coat.get_active_material(0) as StandardMaterial3D
  ck(fabric.albedo_texture!=null and fabric.normal_enabled and fabric.normal_texture!=null,"real faded slate textile with weave normal")
 var plate:=find_mat(details,"R14 brown old electrical Bakelite")
 var housing:=find_mat(details,"R14 cream Bakelite")
 ck(is_instance_valid(plate) and is_instance_valid(housing),"fixed plate and separate ceramic switch body")
 if plate and housing:
  var plate_bounds:=plate.global_transform*plate.get_aabb()
  var body_bounds:=housing.global_transform*housing.get_aabb()
  ck(plate_bounds.position.x<=-2.65 and plate_bounds.end.x>=-2.636,"mount plate physically contacts left wall")
  ck(body_bounds.end.x>=-2.578 and body_bounds.end.x<=-2.57,"body reaches the lever pivot, not free air")
 var lever:Node3D=cozy.off_marker
 var shaft:=find_mat(lever,"R14 switch toggle satin nickel")
 ck(is_instance_valid(shaft),"moving actual metal lever shaft plus separate fixed housing")
 if shaft:
  ck(absf(lever.global_position.x+2.576)<.005,"lever axis inside switch socket")
  var start_basis:Basis=lever.basis
  var original:bool=table.lamp_on
  # Real context interaction after physically walking to the switch.
  await button(walker.button);await wait(1.11)
  ck(walker.active,"stand from normal UI")
  ck(await walk_to(Vector3(.05,0.,-2.45)),"central aisle unobstructed")
  ck(await walk_to(Vector3(-1.65,0.,-2.46)),"walked to switch near utility shelves")
  await align_target(lever.global_position)
  ck(head.tool=="lever","normal contextual action detects physical switch")
  await button(head.primary);await wait(.18)
  ck(table.lamp_on!=original and not lever.basis.is_equal_approx(start_basis),"contextual switch changes lamp and actual lever rotation")
  ck(cozy.ceiling_fill.visible==table.lamp_on and cozy.console_tip!=null,"real lamp and indicator state follow")
  await button(head.primary);await wait(.18)
  ck(table.lamp_on==original and lever.basis.is_equal_approx(start_basis),"toggle back restores state")
  ck(await walk_to(Vector3(.05,0.,-2.45)),"left utility area and return to aisle")
  ck(await walk_to(Vector3(.05,0.,-1.42)),"rear door approach remains physically clear")
 print("R14 INTERIOR ",r14_checks-r14_fail,"/",r14_checks)
 g.queue_free();await process_frame;quit(int(r14_fail>0))
