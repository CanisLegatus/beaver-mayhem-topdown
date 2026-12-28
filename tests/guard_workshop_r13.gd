extends SceneTree
# Actual R13 guard workspace: replacement geometry, bounds, collisions and
# the unchanged public rear aisle. No fixture mesh substitute.
const Guard=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Supply=preload("res://scripts/jobs/guard_supply.gd")
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
const Walk=preload("res://scripts/jobs/guard_walk.gd")
var total:=0
var bad:=0
var t:Control
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->void:
 total+=1
 if not ok:bad+=1;printerr("FAIL R13 workshop ",label)
func ray(a:Vector3,b:Vector3)->Dictionary:
 var q:=PhysicsRayQueryParameters3D.create(a+Props.COURT_AT,b+Props.COURT_AT,Walk.MASK)
 return t.space.get_world_3d().direct_space_state.intersect_ray(q)
func _test()->void:
 root.size=Vector2i(1280,720)
 t=Guard.new();t.supply_stock=Supply.fresh();root.add_child(t)
 t.setup(Watch.create_shift(4,77),func(_action):pass,false)
 for i in 6:await physics_frame
 t.set_process(false)
 var props=t.supply.props
 var model:Node3D=props.workshop_model
 ck(is_instance_valid(model) and model.get_parent()==props.court_detail_model,"replacement attached to actual rear detail root")
 var obsolete:=0
 var ground:=0
 for n:MeshInstance3D in props.court_detail_model.find_children("*","MeshInstance3D",true,false):
  var title:=String(n.name).to_lower().replace("_"," ")
  if title.contains("west tool and bicycle hardstanding") and title.contains("concrete"):ground+=1
  if (title.contains("west tool and bicycle hardstanding") and not title.contains("concrete")) or title.contains("west sheltered maintenance rack") or title.contains("west wall side workbench"):obsolete+=1
 ck(obsolete==0,"old coarse shapes removed before collision build")
 ck(ground==1,"original concrete hardstand retained")
 var count:=0
 var tris:=0
 var low:=Vector3(INF,INF,INF)
 var high:=Vector3(-INF,-INF,-INF)
 var color_parts:=0
 for m:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  count+=1
  tris+=m.mesh.get_faces().size()/3
  ck(m.has_meta("guard_walk_collider"),"actual collision preloaded for "+String(m.name))
  var bounds:=model.global_transform.affine_inverse()*(m.global_transform*m.get_aabb())
  low=low.min(bounds.position);high=high.max(bounds.end)
  var title:=String(m.name).to_lower()
  if title.contains("bicycle lacquer"):color_parts+=1
 ck(count<=18 and count>=12,"material-batched detailed props")
 ck(color_parts==2,"two distinct lacquer bicycles")
 ck(tris>20000 and tris<60000,"bounded detailed authored triangles")
 ck(low.x>=-6.49 and high.x<=-4.67 and low.z>=-.49 and high.z<=3.79,"inside prior combined prop footprint")
 ck(low.y>=.055 and low.y<=.08 and high.y<=1.60,"grounded wheels and no tall new obstructions")
 var bench:=ray(Vector3(-5.96,2.0,-.05),Vector3(-5.96,.32,-.05))
 ck(not bench.is_empty() and bench.position.y>=.90 and bench.position.y<1.20,"real workbench tabletop collider")
 for x in [-4.47,-4.32]:
  for y in [.31,.72,1.30]:
   ck(ray(Vector3(x,y,-.55),Vector3(x,y,3.8)).is_empty(),"preserved west workshop approach "+str(x)+" y="+str(y))
 print("R13 workshop ",total-bad,"/",total," mesh batches ",count," triangles ",tris," local bounds ",low," -> ",high)
 quit(0 if bad==0 else 1)
