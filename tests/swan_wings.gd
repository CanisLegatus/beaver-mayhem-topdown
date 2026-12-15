extends SceneTree
const Lake=preload("res://scripts/jigota/lake.gd")
var checks:=0
var faults:=0
func _initialize()->void:_run.call_deferred()
func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:faults+=1;printerr("FAIL swan wings: ",what)
func _run()->void:
 var lake:=Lake.new()
 root.add_child(lake)
 await process_frame
 _check(lake._swans.size()==3 and lake._swan_wings.size()==3,"all three original swans retain bodies and independent paired joints")
 var phases:Array[float]=[]
 for i in lake._swans.size():
  var bird:Node3D=lake._swans[i]
  var wings:Array=lake._swan_wings[i]
  _check(wings.size()==2 and wings[0].get_parent()==bird and wings[1].get_parent()==bird,"articulated wings are children of swimming bird")
  _check(bird.find_children("*","CollisionObject3D",true,false).is_empty(),"decoration cannot stop the shot")
  var left:Node3D=wings[0];var right:Node3D=wings[1]
  var peak:=0.0;var quiet:=0
  var asymmetry:=0.0;var prior:=0.0;var falling:=false;var swings:=0;var first:=-1.0
  for n in 1800:
   var age:=float(n)/100.0
   lake._animate_swan(i,age)
   var roll:=left.rotation.x
   if roll>.65 and first<0.0:first=age
   peak=maxf(peak,roll)
   if roll<.09:quiet+=1
   asymmetry=maxf(asymmetry,absf(roll-right.rotation.x))
   if roll<prior and not falling and prior>.65:swings+=1
   falling=roll<prior;prior=roll
   bird.position.y=Lake.WATER_Y
  phases.append(first)
  _check(peak>.72 and quiet>1200,"readable dominant two-beat flap punctuated by long folded rests")
  _check(asymmetry>.25 and swings>=2,"timing and motion visibly differ between wings")
 _check(absf(phases[0]-phases[1])>.35 and absf(phases[1]-phases[2])>.35,"flock does not animate in lockstep")
 lake.queue_free();await process_frame
 print("Swan flaps: %d checks, %d failures."%[checks,faults])
 quit(1 if faults else 0)
