extends SceneTree
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
var checks:=0
var failures:=0
func ck(value:bool,what:String)->void:
 checks+=1
 if not value:
  failures+=1
  if failures<12:printerr("FAIL: ",what)
func _initialize()->void:
 var counts:Dictionary={};var first_min:=999;var first_max:=0;var radio_count:=0;var open_slots:=0
 for seed_value in 1000:
  var n:Dictionary=Watch.create_shift(seed_value,seed_value).night
  var plan:Array=n.raids
  ck(Watch.valid(n),"new paid save valid")
  ck(plan.size()>=6 and plan.size()<=20,"6-20 paid opportunities")
  ck(plan==Watch.build_plan(seed_value,true),"seeded plan stable")
  counts[plan.size()]=int(counts.get(plan.size(),0))+1
  first_min=mini(first_min,plan[0][0]);first_max=maxi(first_max,plan[0][0])
  for i in range(1,plan.size()):
   ck(plan[i][0]-plan[i-1][0]>=Watch.MIN_SPACING,"no overlap")
  if not Radio.plan(seed_value,plan).is_empty():radio_count+=1
  if not Radio.plan(seed_value,plan,true).is_empty():open_slots+=1
  n.checkin.phase="active"
  var missed:=n.duplicate(true)
  Watch.tick(missed,Watch.DURATION)
  ck(missed.finished and missed.lost==Watch.LOT and Watch.valid(missed,true),"empty yard stops after six lost bags")
  var guarded:=n.duplicate(true)
  guarded.front_guard=true
  Watch.tick(guarded,Watch.DURATION)
  ck(guarded.finished and guarded.lost==0 and Watch.valid(guarded,true),"presence deters all scheduled visitors")
 print("R15 high frequency ",checks-failures,"/",checks," counts=",counts," first=",first_min,"..",first_max," radio=",radio_count," forced eligible=",open_slots)
 ck(radio_count>=150 and open_slots==1000,"radio still has a legitimate separate window")
 quit(int(failures>0))
