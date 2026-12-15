extends SceneTree
const N=preload("res://scripts/jobs/guard_night.gd")
const Cards=preload("res://scripts/jobs/freecell.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:
  if failures<5:printerr("FAIL: ",what)
  failures+=1
func _initialize():
 var pairs=0;var quiet_shortest=999.0;var quiet_longest=0.0
 for i in 1000:
  var probe=N.create(i)
  N.tick(probe,360.)
  check(N.clock(probe)=="02:30","midpoint of a twelve-minute shift")
  var half=bytes_to_var(var_to_bytes(probe))
  N.tick(half,359.)
  check(not half.finished and N.clock(half)=="08:58","one real second before the end")
  N.tick(half,1.)
  check(half.finished and N.clock(half)=="09:00","morning only at twelve real minutes")
  var last:=0.0
  for index in 6:
   probe.index=index
   var first=N._arrival(probe)
   if index==0:check(first>=50 and first<=60,"opening grace")
   else:
    var gap=first-last
    if gap<N.COOLDOWN:pairs+=1
    quiet_shortest=minf(quiet_shortest,gap-N.APPROACH-N.RETURN)
    quiet_longest=maxf(quiet_longest,gap-N.APPROACH-N.RETURN)
    check(gap>=41 and gap<=188,"arrival jitter stays within 5 seconds each way")
    if index in [1,4]:check(gap<N.COOLDOWN and gap-N.APPROACH-N.RETURN>=19.0,"short pair leaves 19+ quiet seconds and dogs still resting")
    else:check(gap-N.APPROACH-N.RETURN>=110.0,"long interval for uninterrupted card play")
   last=first
 check(pairs==2000,"each seed offers two cooldown choices")
 print("Pacing on 1000 seeds: paired arrivals ",pairs,", quiet interval ",quiet_shortest,"...",quiet_longest," s")
 var refreshed=0
 var still_on_break=0
 for seed_id in range(32):
  var state=Cards.create(seed_id)
  var n=N.create(seed_id);state.night=n
  check(N.clock(n)=="20:00" and N.pay(state)==0,"evening")
  var dt=1.0/float([30,60,120][seed_id%3])
  var signals=[]
  var previous:=""
  while not n.finished:
   var sounds=N.tick(n,dt)
   signals.append_array(sounds)
   if previous!=n.stage:
    check(N.valid(bytes_to_var(var_to_bytes(n)),true),"save at "+str(n.stage))
    previous=n.stage
   if n.stage=="approach" and n.index==0:
    check(not N.intercept(n,"dogs"),"must see outside")
    n.outside=true
    check(not N.intercept(n,"bang"),"dogs first")
    check(N.intercept(n,"dogs") and not N.intercept(n,"dogs"),"first thief")
   elif n.stage=="approach" and n.index==1:
    var delayed=n.duplicate(true)
    check(not N.intercept(n,"dogs") and N.intercept(n,"bang"),"warning possible at second arrival")
    # Waiting to hear the bag rustle is a real choice, not a mandatory second button.
    N.tick(delayed,N.APPROACH)
    if delayed.dogs>0:
     still_on_break+=1
     check(not N.intercept(delayed,"dogs") and N.intercept(delayed,"bang"),"still on break at bag")
    else:
     refreshed+=1
     check(not N.intercept(delayed,"bang") and N.intercept(delayed,"dogs"),"dogs available again at bag")
   elif n.stage=="carry" and n.index>=3:
    check(N.intercept(n,"dogs") or N.intercept(n,"bang"),"recover a bag")
  check(N.valid(n,true) and not N.valid(n),"morning cannot restore")
  check(n.lost==1 and signals.count("warning")==6 and signals.count("grab")==4 and signals.count("loss")==1,"actual losses")
  check(signals.count("morning")==1 and N.clock(n)=="09:00" and N.tick(n,10.0).is_empty(),"one bell")
  for amount in [0,13,26,39,52]:
   state.home=[amount,0,0,0]
   check(N.pay(state)==maxi(0,roundi(amount*100.0/52.0)-20),"earn with penalty")
  var missed=N.create(seed_id);var events=N.tick(missed,999.)
  check(missed.lost==6 and events.count("loss")==6 and N.valid(missed,true),"slow frame")
  var bad=N.create(seed_id);bad.index=10
  check(not N.valid(bad),"bad index")
 print("Waiting on second approach: ",refreshed," refreshed / ",still_on_break," still on break")
 check(refreshed>0 and still_on_break>0,"timing affects availability")
 print("Guard night ",checks," checks, ",failures," failures.")
 quit(int(failures>0))
