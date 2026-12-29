extends SceneTree
const Cabinet=preload("res://scripts/intellectual/shared/cabinet.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
var checks:=0
var failures:=0
func ck(value:bool,what:String)->void:
 checks+=1
 if not value:failures+=1;push_error(what)
func _initialize()->void:
 call_deferred("_run")
func _run()->void:
 var store:=Store.fresh();Store.ensure_collection(store,"guard",23)
 var cabinet:=Cabinet.new();root.add_child(cabinet)
 cabinet.position=Vector3(2.60,.82,-3.75);cabinet.rotation.y=-PI/2
 cabinet.setup(store,"guard")
 var targets:=cabinet.targets()
 ck(targets.size()==21,"21 physical target nodes")
 ck(cabinet._cases.size()==21,"21 removable mesh assemblies")
 for row in Registry.rows():
  var id:String=row.id
  var key:="int_slot_"+id
  ck(not cabinet.instance_for(key).is_empty(),id+" resolves persistent record")
  ck(cabinet._cases[id].visible,id+" present model")
  var hit:Vector3=targets[key][0]
  ck(hit.x>=2.35 and hit.x<2.55 and hit.z>-4.23 and hit.z<-3.27 and hit.y>.82 and hit.y<1.93,"actual wall fit "+id)
 var taken:=cabinet.instance_for("int_slot_rubik")
 ck(Store.move(store,taken,"inventory",""),"take persistent ID")
 cabinet.refresh()
 ck(not cabinet._cases.rubik.visible and cabinet.instance_for("int_slot_rubik")=="" and cabinet.targets().has("int_slot_rubik"),"physical hole, target retained")
 Store.ensure_collection(store,"guard",23)
 cabinet.refresh()
 ck(not cabinet._cases.rubik.visible and store.instances.size()==21,"no magic replacement")
 ck(Store.move(store,taken,"guard","cabinet:rubik"),"return same instance")
 cabinet.refresh()
 ck(cabinet._cases.rubik.visible and cabinet.instance_for("int_slot_rubik")==taken,"same box returned")
 print("Cabinet checks: ",checks," errors: ",failures)
 quit(0 if failures==0 else 1)
