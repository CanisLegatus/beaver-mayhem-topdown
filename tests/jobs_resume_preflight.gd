extends SceneTree
const P=preload("res://scripts/jobs/resume_policy.gd")
const C=preload("res://scripts/jobs/courier.gd")
const M=preload("res://scripts/jobs/market.gd")
const F=preload("res://scripts/jobs/freecell.gd")
const D=preload("res://scripts/jobs/warehouse.gd")
const N=preload("res://scripts/jobs/guard_night.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String):
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL ",what)
func _valid_courier():
 var orders=[]
 for i in 4:
  var priority=mini(i,2)
  orders.append({"site":"test"+str(i),"address":["house","",Vector2(12.,17.+i),Vector2i.ZERO],
   "person":i,"cargo":i,"deadline":50.0+i,"priority":priority,"bonus":[10,5,3][priority],"late_fee":[14,8,4][priority],"delivered":false})
 return {"orders":orders,"target":0,"version":2,"intro":false,"on_time":0,"bonus":0}
func _check_clerk(s:Dictionary):
 check(P.preflight("clerk",s) and M.valid(s),"saved active retail")
func _initialize():
 var s=_valid_courier()
 check(P.preflight("courier",s),"four stops")
 var legacy=_valid_courier()
 legacy.orders.resize(2);legacy.erase("version");legacy.erase("intro")
 for o in legacy.orders:
  o.erase("priority");o.erase("bonus");o.erase("late_fee")
 check(P.preflight("courier",legacy),"two old stops")
 C.receive(s,0,49.)
 check(P.preflight("courier",s) and s.bonus==10,"on time")
 C.receive(s,s.target,88.)
 check(P.preflight("courier",s) and s.bonus==10 and s.on_time==1,"one late")
 var bad=s.duplicate(true);bad.bonus=7
 check(not P.preflight("courier",bad),"impossible earned bonus")
 bad=s.duplicate(true);bad.orders[2].bonus=20000
 check(not P.preflight("courier",bad),"inflated per delivery bonus")
 bad=s.duplicate(true);bad.orders[2].late_fee=-50
 check(not P.preflight("courier",bad),"negative fee")
 bad=s.duplicate(true);bad.orders[2].address=bad.orders[3].address
 check(not P.preflight("courier",bad),"address repeated")
 bad=s.duplicate(true);bad.target=0.0
 check(not P.preflight("courier",bad),"fractional target")
 var scan_cases:=0
 for seed_id in 100:
  var shop=M.create(seed_id,seed_id%2==0)
  for attempt in 30:
   if shop.phase=="failed" or shop.phase=="done":break
   _check_clerk(shop)
   if shop.phase=="stock":
    var need=M.needs(shop,shop.active)
    if shop.area=="dock":
     var o=M.shipment(shop.ledger,shop.sku)
     if o.is_empty():M.turn(shop,"express",shop.sku)
     elif o.eta>0:M.turn(shop,"wait",0)
     else:M.turn(shop,"receive",o.id)
    elif need>=0:
     M.turn(shop,"take",need)
     if shop.hand>=0:M.turn(shop,"shelf",need)
    else:M.turn(shop,"checkout",0)
   elif shop.phase=="scan":
    scan_cases+=1
    for i in shop.belt.size():M.turn(shop,"scan",i)
   else:
    # Span both success and two-strike loss.
    var due:int=shop.cash-shop.total
    if attempt%4<2:
     for i in [3,2,1,0]:
      while shop.change+M.COINS[i]<=due:M.turn(shop,"coin",i)
    M.turn(shop,"pay",0)
  if shop.phase=="failed":_check_clerk(shop)
 check(scan_cases>200,"active cash covered")
 var spoof=M.create(2)
 spoof.active=1.0;check(not P.preflight("clerk",spoof),"float index")
 spoof=M.create(2);spoof.mood="too short";check(not P.preflight("clerk",spoof),"bad mood")
 spoof=M.create(2);spoof.lost=[0];check(not P.preflight("clerk",spoof),"overlapping queue")
 for i in D.COUNT:
  var depot=D.build(i,i)
  for step in D.solution(depot):
   check(P.preflight("loader",depot) and D.valid_saved(depot,i),"normal physical save")
   D.step(depot,step)
  depot=D.build(i,i);depot.steps=5;depot.undo=[[Vector2i.ZERO,[-1,-1],0]]
  check(not P.preflight("loader",depot),"malformed crate undo")
 var guard=F.create(17)
 guard.night=N.create(17)
 check(P.preflight("guard",guard) and F.valid(guard) and N.valid(guard.night),"watch with cards")
 guard.moves=1_000_000_001
 check(not P.preflight("guard",guard),"oversized history counter")
 guard=F.create(18);guard.night=N.create(18);guard.night.schema={}
 check(not P.preflight("guard",guard),"invalid night schema type")
 print("Job preflight ",checks," checks, ",failures," failures.")
 quit(1 if failures>0 else 0)
