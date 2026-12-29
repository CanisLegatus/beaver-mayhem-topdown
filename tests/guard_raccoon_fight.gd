extends SceneTree
const Fight=preload("res://scripts/jobs/guard_raccoon_fight.gd")
var checks:=0
var bad:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL fight: ",msg)
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var f:=Fight.new();root.add_child(f);f.setup()
 var camera:=Camera3D.new();root.add_child(camera);camera.position=Vector3(0,2,3)
 var center:=Vector3(1.4,.04,-2.2);var dog:=center+Vector3(.34,0,0);var raccoon:=center+Vector3(-.25,0,0)
 f.begin(4,center,dog,raccoon,0.,0.)
 ck(f.active and f.target_id==4 and f.visible,"fight active and paired")
 ck(f.puffs.size()==10 and f.sparkles.size()==3,"bounded real 3D dust cast")
 var last:=dog;var total:=0.;var min_sep:=INF
 for i in range(120):
  var row:=f.step(1./60.,camera,.75)
  var here:Vector3=row.dog_position;var there:Vector3=row.raccoon_position
  total+=here.distance_to(last)
  ck(here.distance_to(last)<.12,"no discontinuous body motion")
  if i>20:min_sep=minf(min_sep,Vector2(here.x-there.x,here.z-there.z).length())
  last=here
 ck(total>4.5 and min_sep>.46,"genuine rapid orbital movement, separated roots")
 ck(f.last_pose.raccoon_lean.length()>.05,"raccoon tumbles")
 ck(f.stop()==4 and not f.active,"target lease released")
 f.step(.15,camera,.75);ck(f.visible,"dust tail fades")
 f.step(.20,camera,.75);ck(not f.visible,"effect cleans up")
 f.queue_free();camera.queue_free();await process_frame
 print("GUARD RACCOON FIGHT %d/%d"%[checks-bad,checks])
 quit(int(bad>0))
