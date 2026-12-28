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
 var counts:=[0,0,0,0,0,0,0]
 var routes:={};var approaches:={};var first_min:=int(N.DURATION);var first_max:=0;var close_pairs:=0
 var fixture_seed:=-1
 for seed_id in 1000:
  var n:=N.create(seed_id)
  var plan:Array=n.raids
  check(plan==N.build_plan(seed_id),"same shift seed, same plan")
  counts[plan.size()]+=1
  if plan.size()>0:first_min=mini(first_min,plan[0][0]);first_max=maxi(first_max,plan[0][0])
  for i in plan.size():
   var row:Array=plan[i];routes[Vector2i(row[3],row[4])]=true;approaches[row[1]]=true
   if i>0:
    check(row[0]-plan[i-1][0]>=N.MIN_SPACING,"no overlap")
    if row[0]-plan[i-1][0]<N.COOLDOWN:close_pairs+=1
  if fixture_seed<0 and plan.size()>=4 and plan[0][0]<=N.FIRST_RAID_MAX and plan[0][0]>=N.FIRST_RAID_MIN and plan[1][0]-plan[0][0]<63 and plan[2][0]-plan[1][0]<180 and plan[3][0]-plan[2][0]<60:fixture_seed=seed_id
  var fast=n.duplicate(true);var fast_events:=N.tick(fast,9999.)
  check(fast.finished and fast.lost==plan.size() and fast_events.count("loss")==plan.size() and fast_events.count("morning")==1 and N.valid(fast,true),"single hitch, all and only actual raids paid")
  N.tick(n,N.DURATION*.5);check(N.clock(n)=="02:30","midpoint")
  var copy=bytes_to_var(var_to_bytes(n))
  check(N.valid(copy),"save in midshift")
  N.tick(n,N.DURATION*.5);N.tick(copy,N.DURATION*.5-1.)
  check(not copy.finished and N.clock(copy)=="08:59","before dawn")
  N.tick(copy,1.)
  check(copy==n and copy==fast and N.tick(n,1.).is_empty(),"reload unchanged future, one morning")
  if seed_id<64:
   n=N.create(seed_id);var events:=[]
   while not n.finished:
    events.append_array(N.tick(n,.3))
    if n.stage=="approach":
     check(not N.intercept(n,"dogs"),"must see outside")
     n.outside=true
     var command:="bang" if n.dogs>0. else "dogs"
     check(N.intercept(n,command),"legal deterrent")
     n.outside=false
    check(N.valid(n,true),"valid at frame and saved phase")
   check(n.lost==0 and events.count("warning")==0,"all attacks preventable")
   var state:=Cards.create(seed_id);state.night=n
   for amount in [0,13,26,39,52]:
    state.home=[amount,0,0,0]
    check(N.pay(state)==roundi(amount*100./52.),"card wages unchanged")
 var legacy=N.create(42);legacy.erase("raids");legacy.schema=1
 check(N.valid(legacy) and N._arrival(legacy)>=50 and N._arrival(legacy)<=60,"legacy shift resumes its original six visits")
 check(N.tick(legacy,9999.).count("loss")==6 and N.valid(legacy,true),"legacy saves settle normally")
 var bad=N.create(0);bad.raids=[[31,12,10,0,0,0,0]];check(not N.valid(bad),"invalid saved plan rejected")
 check(counts[0]==0 and counts[1]==0 and counts[2]>100 and counts[5]+counts[6]>90 and first_min>=N.FIRST_RAID_MIN and first_max<=N.FIRST_RAID_MAX and first_max-first_min>=100 and close_pairs>0,"two to six visits, first after 2–4 minutes, variable timing")
 var old_quiet=N.create(0);old_quiet.raids=[]
 check(N.valid(old_quiet) and N.tick(old_quiet,9999.).count("loss")==0,"old saved quiet shift remains authoritative")
 var camping=N.create(11);camping.front_guard=true
 check(N.tick(camping,9999.).count("loss")==0 and camping.finished,"guard physically standing in front yard prevents theft")
 check(routes.size()==36 and approaches.size()==13,"all directions/speeds observed")
 print("Raids per shift [0..6] over 1000 seeds: ",counts,"; first range ",first_min,"..",first_max,"; short pairs ",close_pairs,"; fixture seed ",fixture_seed)
 print("Guard night ",checks," checks, ",failures," failures.")
 quit(int(failures>0))
