extends SceneTree
const B=preload("res://scripts/jobs/bakery_shift.gd")
var checks:=0
var bad:=0

func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL bakery: ",what)

func duration(s:Dictionary,dt:int)->void:
 for tick in dt:
  for _future in 5:B.tick(s,.05)

func sequential(s:Dictionary,delay:=0)->void:
 for i in 4:
  var order:Dictionary=s.orders[i]
  var recipe:Array=B.RECIPES[order.sku]
  duration(s,maxi(0,order.arrive-s.q))
  B.turn(s,i);B.turn(s,5 if order.qty==2 else 4)
  B.turn(s,19+recipe[5])
  duration(s,int(recipe[1])+int(recipe[2])+1+delay)
  check(B.tray_state(s.racks[0],s.q)==2,"proof is real and has a planning window")
  B.turn(s,24)
  while s.ovens[0].tray.get("energy",99999)<recipe[4]:
   duration(s,1)
  B.turn(s,25);B.turn(s,9)
  check(s.delivered==i+1,"shelf supplies serving "+str(i))
 B.turn(s,12)

func pipeline(s:Dictionary)->int:
 var baked_at:=[]
 var started:=[false,false,false,false]
 var picked:=[-1,-1]
 var occupied:=[-1,-1]
 var max_overlap:=0
 for tick in 560:
  for i in 2:
   if occupied[i]>=0:
    var oi:int=occupied[i]
    var sku:int=s.orders[oi].sku
    if s.ovens[i].tray.energy>=B.RECIPES[sku][4]:
     B.turn(s,25+8*i);B.turn(s,oi);B.turn(s,9)
     occupied[i]=-1
   if picked[i]>=0 and B.tray_state(s.racks[i],s.q)==2 and occupied[i]<0:
    B.turn(s,6+i);B.turn(s,24+8*i)
    occupied[i]=picked[i];picked[i]=-1
  for i in 2:
   if picked[i]>=0 or s.q<s.mixed_until:continue
   for j in 4:
    var order:Dictionary=s.orders[j]
    if started[j] or s.q<order.arrive:continue
    B.turn(s,j);B.turn(s,6+i);B.turn(s,3+order.qty)
    if occupied[i]<0:B.turn(s,19+int(B.RECIPES[order.sku][5])+i*8)
    else:B.turn(s,19+int(B.RECIPES[s.orders[occupied[i]].sku][5])+i*8)
    picked[i]=j;started[j]=true
    break
  for i in 2:
   if occupied[i]<0 and picked[i]>=0:B.turn(s,19+int(B.RECIPES[s.orders[picked[i]].sku][5])+i*8)
  max_overlap=maxi(max_overlap,int(occupied[0]>=0)+int(occupied[1]>=0))
  if s.delivered==4:break
  duration(s,1)
 B.turn(s,12)
 return max_overlap

func _initialize()->void:
 var variants:={}
 var two_ovens:=0
 var earned:=[]
 var best_gain:=0
 var worst_overlap:=0
 for n in 180:
  var seed_value:=(n*7919)%10000
  var s:=B.create(seed_value)
  check(B.valid(s),"fresh save schema")
  variants[s.orders.map(func(row):return [row.sku,row.qty])]=true
  var optimized:=s.duplicate(true)
  sequential(s)
  check(s.done and s.errors==0 and B.pay(s)==55,"ordinary player can meet real deadlines "+str(seed_value))
  if n<40:
   if pipeline(optimized)>=2:two_ovens+=1
   check(optimized.done and B.pay(optimized)==55,"different strategy: independent simultaneous ovens")
   best_gain=maxi(best_gain,s.q-optimized.q)
   worst_overlap=maxi(worst_overlap,optimized.q)
   earned.append(s.q)
 check(variants.size()>55 and two_ovens>30 and best_gain>=25,"meaningful varied menu, two ovens, throughput bonus")
 print("Menus ",variants.size()," / 180; two ovens simultaneously ",two_ovens," / 40; most time saved ",best_gain*.25," sec")
 var flawed:=B.create(17)
 var first:Dictionary=flawed.orders[0]
 var r:Array=B.RECIPES[first.sku]
 B.turn(flawed,5);B.turn(flawed,19+r[5]);B.turn(flawed,24)
 check(flawed.ovens[0].tray.is_empty(),"no loading raw proof")
 duration(flawed,r[1]+r[2]+2)
 B.turn(flawed,24);B.turn(flawed,25)
 check(not flawed.ovens[0].tray.is_empty() and flawed.errors==0,"undercooked retry is penalty-free")
 while flawed.ovens[0].tray.energy<r[4]+B.WARM_WINDOW+4:duration(flawed,1)
 B.turn(flawed,25)
 check(flawed.stock[first.sku]==[0,2],"overdone is salvaged as second grade")
 B.turn(flawed,9)
 check(flawed.delivered==0,"normal sale does not quietly deliver overdone bread")
 B.turn(flawed,10)
 check(flawed.delivered==1 and flawed.orders[0].closed==2 and B.pay(flawed)==11,"explicit reduced-price recovery")
 B.turn(flawed,1);B.turn(flawed,4)
 check(B.valid(flawed) and not flawed.racks[0].is_empty(),"mixed and served orders can save")
 var file="user://bakery-model.bin"
 var buf:=FileAccess.open(file,FileAccess.WRITE)
 buf.store_var(flawed);buf.close()
 buf=FileAccess.open(file,FileAccess.READ)
 var restored:Dictionary=buf.get_var();buf.close()
 check(B.valid(restored) and restored==flawed,"Variant disc save round trip")
 duration(restored,45);duration(flawed,45)
 check(restored==flawed,"identical clock, second batch and order history after restore")
 restored.ovens[0].temp=INF
 check(not B.valid(restored),"nonfinite oven temperature rejected")
 var burned:=B.create(18)
 B.turn(burned,5);B.turn(burned,22)
 duration(burned,61);B.turn(burned,24)
 duration(burned,100)
 check(burned.ovens[0].tray.burnt and B.valid(burned),"a neglected oven burns physically and remains restorable")
 B.turn(burned,25)
 check(burned.ovens[0].tray.is_empty() and burned.waste==2,"clear burnt tray and retain wastage")
 for i in 4:B.turn(burned,i);B.turn(burned,11)
 B.turn(burned,12)
 check(burned.done and burned.delivered==0 and B.pay(burned)==0,"all refused is not paid")
 print("Bakery mechanics: ",checks," checks, ",bad," failures.")
 quit(1 if bad>0 else 0)
