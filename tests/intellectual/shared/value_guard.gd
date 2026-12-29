extends SceneTree
const Old=preload("res://scripts/cards/shared/value_guard.gd")
const New=preload("res://scripts/intellectual/shared/value_guard.gd")
var checks:=0;var fails:=0
func ck(v:Variant)->void:
 checks+=1
 if Old.valid(v)!=New.valid(v):fails+=1;printerr("FAIL value contract at check ",checks)
func _initialize():run.call_deferred()
func random_value(r:RandomNumberGenerator,depth:int)->Variant:
 match r.randi_range(0,8 if depth<5 else 6):
  0:return null
  1:return r.randi()
  2:return r.randf()
  3:return "текст "+str(r.randi())
  4:return StringName("id")
  5:return bool(r.randi()%2)
  6:return [INF,Vector2.ONE,Color.WHITE][r.randi_range(0,2)]
  7:
   var a=[]
   for i in r.randi_range(0,7):a.append(random_value(r,depth+1))
   return a
  _:
   var d={}
   for i in r.randi_range(0,7):d[["x"+str(i),i,float(i)][r.randi_range(0,2)]]=random_value(r,depth+1)
   return d
func run()->void:
 var rng=RandomNumberGenerator.new();rng.seed=997
 for i in 2000:ck(random_value(rng,0))
 var depth:Variant=1
 for i in 51:depth=[depth];ck(depth)
 var budget=[];budget.resize(200000);ck(budget);budget.pop_back();ck(budget)
 var huge="x".repeat(65537);ck(huge);ck({huge:1})
 var cyclic=[];cyclic.append(cyclic);ck(cyclic);cyclic.clear()
 var object=Node.new();ck(object);object.free()
 var tape={}
 for i in 16384:tape[str(i)]=str(i%2)
 var payload={"tape":tape,"step":1,"history":[{"symbol":"1","head":0}]}
 ck(payload)
 var old_times:Array[float]=[];var new_times:Array[float]=[]
 for i in 40:
  var begin:=Time.get_ticks_usec();Old.valid(payload);old_times.append((Time.get_ticks_usec()-begin)/1000.)
  begin=Time.get_ticks_usec();New.valid(payload);new_times.append((Time.get_ticks_usec()-begin)/1000.)
 old_times.sort();new_times.sort()
 print("VALUE GUARD ",checks-fails,"/",checks," tape validation P50 ",old_times[20]," -> ",new_times[20],"ms P95 ",old_times[38]," -> ",new_times[38],"ms")
 quit(int(fails>0))
