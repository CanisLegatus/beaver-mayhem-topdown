extends SceneTree
const M=preload("res://scripts/jobs/market.gd")
var checks=0
var failures=0
func check(ok:bool,what:String):
 checks+=1
 if not ok:
  failures+=1
  if failures<12:printerr("FAIL ",what)

func stock(s):
 var need=M.needs(s,s.active)
 if need<0:M.turn(s,"checkout",0);return
 if s.area=="dock":
  var o=M.shipment(s.ledger,need)
  if o.is_empty():M.turn(s,"order",need)
  elif o.eta>0:M.turn(s,"wait",0)
  else:M.turn(s,"receive",o.id)
  return
 M.turn(s,"take",need)
 if s.hand>=0:M.turn(s,"shelf",need)

func sell(s,miss=false):
 for j in s.belt.size():M.turn(s,"scan",j)
 if miss:
  M.turn(s,"pay",0)
  M.turn(s,"pay",0)
  return
 for coin in [3,2,1,0]:
  while s.cash-s.total-s.change>=M.COINS[coin]:M.turn(s,"coin",coin)
 M.turn(s,"pay",0)

func _initialize():
 var perfect=0
 for n in 500:
  var s=M.create(n,n%2==1)
  check(M.valid(s),"fresh state")
  var original=s.mood.duplicate()
  for k in 100:
   if s.phase in ["failed","done"]:break
   if s.phase=="stock":
    var chosen=s.active
    for j in s.queue.duplicate():
     if s.mood[j]<=3 and not j in s.held:
      M.turn(s,"select",j)
      M.turn(s,"hold",0)
    M.turn(s,"select",chosen)
    stock(s)
    if s.served==0 and s.coached:check(s.mood==original,"first sale no hurry")
   elif s.phase=="scan":sell(s)
   for i in 3:
    check(s.stock[i]>=0 and s.stock[i]<=3 and s.reserve[i]>=0,"valid counts")
   if not s.phase in ["done","failed"]:check(M.valid(s),"can resume")
  check(s.phase=="done","each schedule solvable "+str(n))
  if s.served==6:perfect+=1
  var x=M.create(n)
  while x.phase=="stock":stock(x)
  var before=x.stock.duplicate()
  sell(x,true)
  check(x.lost.size()==1 and x.served==0 and x.till==0 and x.errors==2,"cash failure")
  check(x.stock==before,"no lost items")
  var old=x.active
  M.turn(x,"select",x.queue[1])
  check(x.active!=old,"reorder the queue")
  M.turn(x,"hold",0)
  var saved=x.mood.duplicate()
  M.turn(x,"hold",0)
  check(saved==x.mood,"patience not farmable")
  # Use an all-cash fixture to force three double-change mistakes.
  # Some natural seeds produce more than three card customers.
  x.card.fill(false)
  for k in 50:
   if x.phase in ["done","failed"]:break
   if x.phase=="stock":stock(x)
   elif x.phase=="scan":sell(x,not x.card[x.active])
  check(x.phase=="failed" and x.lost.size()>=3,"three lost = no salary")
 print("Retail ",checks," checks, ",failures," failures. Automatic FIFO served six in ",perfect,"/500 shifts.")
 quit(1 if failures>0 else 0)
