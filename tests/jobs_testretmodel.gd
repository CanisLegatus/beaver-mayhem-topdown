extends SceneTree
const M=preload("res://scripts/jobs/market.gd")
const L=preload("res://scripts/jobs/retail_ledger.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String):
 checks+=1
 if not ok:
  failures+=1
  if failures<12:printerr("FAIL ",what)
func sell_fixture(d:Dictionary,basket:Array):
 for i in 3:
  var moved=mini(d.capacity-d.stock[i],d.reserve[i])
  d.stock[i]+=moved;d.reserve[i]-=moved
 check(L.sell(d,basket),"real sell")
func _initialize():
 var low=L.create(1)
 check(L.upgrade(low,"rack"),"rack")
 sell_fixture(low,[2,2])
 check(not L.upgrade(low,"scanner"),"prevent a dangerous investment")
 check(low.budget==78 and low.stock[2]+low.reserve[2]==1 and L.valid(low),"one unit left")
 var normal=M.create(2521,false,low)
 check(normal.orders[1].count(2)==3 and L.order_error(low,2)=="" and M.recovery_item(normal)==-1,"one unit: normal order remains feasible")
 M.turn(normal,"sku",2);M.turn(normal,"order",2)
 check(M.recovery_item(normal)==-1 and low.orders[0].eta==2,"no relief when some already coming")
 M.turn(normal,"wait",0);M.turn(normal,"wait",0)
 check(low.orders[0].eta==0 and M.recovery_item(normal)==-1,"unloading takes precedence")
 M.turn(normal,"receive",low.orders[0].id)
 check(low.stock[2]+low.reserve[2]==4 and L.valid(low),"receive even with a remaining unit")
 # Reconstruct the genuine live deadlock and show the visitor cannot
 # take money directly. Legal paid checkout is the only way out.
 low=L.create(1)
 L.upgrade(low,"rack")
 sell_fixture(low,[2,2,2]);L.upgrade(low,"scanner")
 var s=M.create(2521,false,low)
 check(s.orders.all(func(o):return 2 in o) and M.recovery_item(s)>=0,"recovery visitor on appropriate jam")
 var item=M.recovery_item(s)
 M.turn(s,"pay",0)
 check(low.budget==42,"cannot skip checkout")
 M.turn(s,"walkin",item);M.turn(s,"scan",0)
 check(s.phase=="cash" and M.valid(s),"persist visitor sale")
 M.turn(s,"pay",0)
 var cash=low.budget
 M.turn(s,"pay",0)
 check(low.budget==cash and s.served==0 and L.valid(low),"atomic receipt and no KPI")
 var opening=L.create(1)
 check(M.recovery_item(M.create(2521,false,opening))==-1,"can't manufacture an opening customer")
 # A cleared store necessarily collected more than its starting inventory
 # costs. Test the lowest opening revenue as well as the other assortments.
 for seed_id in 3:
  var empty=L.create(seed_id)
  L.upgrade(empty,"rack")
  for i in 3:
   var has=empty.reserve[i]+empty.stock[i]
   while has>0:
    sell_fixture(empty,[i,i,i]);has-=3
  check(L.upgrade(empty,"scanner") and empty.budget>=129 and L.valid(empty),"empty store still solvent")
  check(range(3).all(func(i):return L.order_error(empty,i)==""),"any missing category reorderable")
 print("Retail recovery ",checks," checks, ",failures," failures.")
 quit(1 if failures>0 else 0)
