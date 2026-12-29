extends SceneTree
const Night=preload("res://scripts/jobs/guard_night.gd")
const Policy=preload("res://scripts/jobs/resume_policy.gd")
func _initialize()->void:
 var ok:=0
 for count in [6,7,20,24,25]:
  var shift:=Night.create_shift(0,1953)
  var rows:Array=[]
  for i in count:rows.append([67+i*Night.MIN_SPACING,3,5,4,3,-28,-55])
  shift.night.raids=rows
  var allowed:bool=count<=Night.MAX_VISITS
  if Policy.preflight("guard",shift)==allowed and Night.valid(shift.night,true)==allowed:ok+=1
 var bad:=Night.create_shift(0,1953)
 bad.night.raids[0][1]=1000
 if not Night.valid(bad.night,true):ok+=1
 print("GUARD_RESUME_BOUNDARIES ",ok,"/6")
 quit(int(ok!=6))
