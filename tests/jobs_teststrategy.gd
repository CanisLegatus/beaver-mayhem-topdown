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

func command(s,op,i=0):
 M.turn(s,op,i)
 check(L.valid(s.ledger),"cash/stock/orders "+op)

func supply(s,item,fast):
 command(s,"sku",item)
 var o=M.shipment(s.ledger,item)
 if o.is_empty():
  command(s,"express" if fast else "order",item)
  o=M.shipment(s.ledger,item)
  if fast and o.is_empty():
   command(s,"order",item)
   o=M.shipment(s.ledger,item)
 if o.is_empty():return false
 var id=o.id
 var money=s.ledger.budget
 command(s,"order",item)
 check(s.ledger.budget==money,"one debit")
 while o.eta>0 and s.phase=="stock":command(s,"wait")
 command(s,"receive",id)
 var after=s.reserve[item]
 command(s,"receive",id)
 check(s.reserve[item]==after,"one receipt")
 return true

func run_shop(seed_id,fast):
 var d=L.create(seed_id)
 var metrics=[0,0,0,0,0]
 for shift in 5:
  var s=M.create(seed_id*5+shift,shift>0,d)
  command(s,"equip")
  command(s,"upgrade",int(fast))
  var start=d.budget
  command(s,"upgrade",int(fast))
  check(start==d.budget,"no repurchase")
  command(s,"floor")
  for tick in 80:
   if s.phase=="done" or s.phase=="failed":break
   if s.phase=="stock":
    var first=s.active
    for j in s.queue.duplicate():
     if s.mood[j]<=3 and not j in s.held:
      command(s,"select",j)
      command(s,"hold")
    command(s,"select",first)
    var need=M.needs(s,s.active)
    if need>=0:
     if s.reserve[need]==0:
      check(supply(s,need,fast),"not bankrupt")
     else:
      command(s,"take",need)
      command(s,"shelf",need)
    else:command(s,"checkout")
   elif s.phase=="scan":
    for i in s.belt.size():
     command(s,"scan",i)
     metrics[3]+=1
     if s.phase=="cash":break
   elif s.phase=="cash":
    for coin in [3,2,1,0]:
     while s.cash-s.total-s.change>=M.COINS[coin]:command(s,"coin",coin)
    command(s,"pay")
    var income=d.turnover
    command(s,"pay")
    check(d.turnover==income,"one sale")
   if s.phase not in ["done","failed"]:check(M.valid(s),"persistable")
  metrics[0]+=int(s.phase=="done")
  metrics[1]+=s.served;metrics[2]+=s.turn
  L.advance(d,4)
 metrics[4]=d.budget
 return metrics

func _initialize():
 for fast in [true,false]:
  var results=[0,0,0,0,0]
  for seed_id in 100:
   var shop=run_shop(seed_id,fast)
   for i in results.size():results[i]+=shop[i]
  check(results[0]>=480,"viable strategy")
  print("scanner + express" if fast else "rack + regular",": done/500, customers/3000, turns, scans, ending store cash x100: ",results)
 print("Strategy: ",checks," checks, ",failures," failures.")
 quit(1 if failures>0 else 0)
