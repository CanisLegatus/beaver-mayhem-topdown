extends SceneTree
const G=preload("res://scripts/jobs/guard_power_grid.gd")
var failures:=0
var checks:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL ",message)
func _sample(seed_value:int,watts:float,step:float)->float:
 var a={"power":true,"faults":0,"attempt":7,"heats":0}
 var g=G.new();g.setup({"seed":seed_value},a)
 var elapsed:=0.
 while elapsed<960.:
  var dt:=minf(step,960.-elapsed)
  elapsed+=dt
  if g.advance(dt,watts):
   check(not a.power and a.faults==1 and a.attempt==0 and g.mask()==0,"trip opens all exterior circuits and begins repair ordinal")
   return elapsed
 return INF
func _test()->void:
 var base:=G.load_watts(false,0)
 var lighting:=G.load_watts(false,G.ALL_MASK)
 var kettle:=G.load_watts(true,G.ALL_MASK)
 check(base==35. and lighting>1000. and kettle>G.CAPACITY_W,"actual watts for each branch")
 check(G.hazard_rate(base)>0. and G.hazard_rate(base)<G.hazard_rate(lighting) and G.hazard_rate(lighting)<G.hazard_rate(kettle),"load-dependent nonzero hazard")
 var distributions:=[0,0,0]
 for seed_value in range(128):
  var low:=_sample(seed_value,base,1.)
  var normal:=_sample(seed_value,lighting,1.)
  var high:=_sample(seed_value,kettle,1.)
  check(low>=normal and normal>=high,"same seed monotonic trip distributions")
  distributions[0]+=int(is_finite(low));distributions[1]+=int(is_finite(normal));distributions[2]+=int(is_finite(high))
  if seed_value<20:
   var fast:=_sample(seed_value,lighting,.125)
   check((not is_finite(fast) and not is_finite(normal)) or absf(fast-normal)<=1.,"step size independent trip")
 var a={"power":true,"faults":0,"attempt":4,"heats":0}
 var g=G.new();g.setup({"seed":55},a)
 check(g.mask()==0,"initial breakers all off")
 check(g.toggle(2) and g.mask()==1<<2,"one breaker only")
 g.note_heat();check(a.heats==1 and a.power,"heat starts no longer unconditionally trip")
 a.power=false;g.power_changed(false)
 check(not g.toggle(1) and g.mask()==0,"cannot switch live loads before mains repair")
 var save:Dictionary=a.duplicate(true)
 var restored=G.new();restored.setup({"seed":55},save)
 check(restored.mask()==0 and restored.state.recovery==G.RECOVERY_S,"off-state survives save restore")
 save.power=true;restored.power_changed(true)
 check(restored.mask()==0 and restored.toggle(4) and restored.mask()==1<<4,"repair restores mains, not outdoors")
 check(not restored.advance(G.RECOVERY_S,kettle),"repair grace suppresses immediate repeat fault")
 var mid:Dictionary=save.duplicate(true);var new_grid=G.new();new_grid.setup({"seed":55},mid)
 check(new_grid.mask()==1<<4 and new_grid.threshold()==restored.threshold(),"individual breaker and deterministic threshold survive save")
 print("GRID_LOAD watts=",base,",",lighting,",",kettle," trip count 128 seeds=",distributions)
 print("GUARD_POWER_GRID_R15 ",checks-failures,"/",checks)
 quit(int(failures>0))
