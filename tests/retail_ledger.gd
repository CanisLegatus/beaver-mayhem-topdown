extends SceneTree
# Does not touch game saves. Exercise the exact Variant round trip used on disk.
const L=preload("res://scripts/jobs/retail_ledger.gd")
var checks:=0
var failed:=0
func expect(flag:bool,what:String)->void:
 checks+=1
 if not flag:
  failed+=1
  if failed<10:printerr("FAIL: ",what)

func saved(d:Dictionary)->Dictionary:
 var state:Dictionary=bytes_to_var(var_to_bytes(d))
 expect(L.valid(state),"serialized: "+str(d.serial)+" at "+str(d.now))
 return state

func shelf(d:Dictionary,i:int)->void:
 var units:=mini(d.capacity-d.stock[i],d.reserve[i])
 d.stock[i]+=units
 d.reserve[i]-=units

func simulate(n:int,plan:int)->void:
 var d=L.create(n)
 if plan==0:
  expect(L.order(d,2,false),"order before rush")
 elif plan==1:
  expect(L.upgrade(d,"rack"),"equip rack")
 else:
  expect(L.upgrade(d,"scanner"),"equip scanner")
 for i in 3:shelf(d,i)
 for j in 35:
  var basket=[(n+2*j)%3,(j+n)%3,(j+1)%3]
  # Guarantee one or more full shifts' worth of business across restores.
  for i in 3:
   if d.stock[i]+d.reserve[i]<basket.count(i) and not L._has_order(d,i):
    expect(L.order(d,i,false),"cannot restock at "+str([n,j,i,d.budget]))
  d=saved(d)
  L.advance(d,3)
  for o in d.orders.duplicate():
   expect(L.receive(d,o.id),"receive")
   expect(not L.receive(d,o.id),"duplicate credit")
  for i in 3:shelf(d,i)
  expect(L.sell(d,basket),"sale with sufficient stock")
  expect(L.valid(d),"cash and items conserved")
 if n==0:print("Plan ",plan," budget ",d.budget," revenue ",d.turnover," stock ",d.stock," reserve ",d.reserve," orders ",d.serial)

func _initialize()->void:
 var d=L.create(1)
 expect(L.valid(d),"opening")
 var before=d.duplicate(true)
 expect(not L.sell(d,[0]) and before==d,"cannot sell from warehouse")
 expect(L.order(d,2,false) and d.budget==63 and d.reserve[2]==3,"cash reserved, no free stock")
 before=d.duplicate(true)
 expect(not L.order(d,2,false) and not L.receive(d,1) and before==d,"block duplicate and early delivery")
 expect(L.order(d,0,true) and d.budget==37,"express")
 L.advance(d,1)
 d=saved(d)
 expect(not L.receive(d,1) and L.receive(d,2) and d.reserve[0]==6,"arrives out of order")
 expect(not L.upgrade(d,"scanner"),"limited cash")
 L.advance(d,1)
 d=saved(d)
 expect(not L.receive(d,1),"delivery still due")
 L.advance(d,1)
 d=saved(d)
 expect(L.receive(d,1) and d.reserve[2]==6,"manual receipt")
 d=saved(d)
 expect(not L.receive(d,1) and not L.receive(d,2),"no duplicate after save")
 shelf(d,2)
 before=d.duplicate(true)
 expect(not L.sell(d,[2,2,2,2]) and not L.sell(d,[2,-1]) and before==d,"atomic checkout")
 expect(L.sell(d,[2,2,2]) and d.budget==88,"actual basket credit")
 expect(L.upgrade(d,"rack") and not L.upgrade(d,"rack") and d.capacity==5,"equipment once")
 d=saved(d)
 shelf(d,1)
 expect(d.stock[1]==5 and d.reserve[1]==1,"shelf capacity")
 var invalid=d.duplicate(true)
 invalid.stock[0]+=1
 expect(not L.valid(invalid),"phantom goods")
 invalid=d.duplicate(true);invalid.budget+=1
 expect(not L.valid(invalid),"phantom cash")
 invalid=d.duplicate(true);invalid.orders=[{}]
 expect(not L.valid(invalid) and not L.valid(null),"bad order")
 var low=L.create(0)
 expect(L.upgrade(low,"scanner"),"new scanner")
 expect(not L.upgrade(low,"rack") and not L.order(low,0,true),"protect turnover reserve")
 for n in 12:
  for plan in 3:simulate(n,plan)
 print("Retail ledger: ",checks," checks, ",failed," failures")
 quit(0 if failed==0 else 1)
