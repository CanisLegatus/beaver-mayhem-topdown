extends RefCounted
## Local retail model: patience spends *decisions*, never real seconds.
## 1) A case must actually reach the right shelf before checkout.
## 2) Reserving a missing item takes a freight slot, not a menu purchase.
const C=preload("res://scripts/jobs/catalog.gd")
const L=preload("res://scripts/jobs/retail_ledger.gd")
const GOODS=C.GOODS
const PRICE=C.PRICE
const COINS=C.COINS
const NAMES=C.NAMES
const COUNT=6
const TARGET=4

static func create(n:int,experienced:bool=false,d:Dictionary={})->Dictionary:
 if d.is_empty():d=L.create(n)
 var rng=RandomNumberGenerator.new()
 rng.seed=n*1471+51
 var orders=[]
 var mood=[]
 var card=[]
 var promotion=n%3
 for i in COUNT:
  var items=[]
  var count=2 if i==0 else rng.randi_range(2,3)
  for j in count:
   var item=rng.randi_range(0,2)
   if i==0:item=(n+j)%3
   elif j==0 and i%2==0:item=promotion
   items.append(item)
  orders.append(items)
  mood.append(10+rng.randi_range(0,3)+i%3+(0 if experienced else 3))
  card.append(i==2 or i==4 or (i>0 and rng.randi_range(0,3)==1))
 var s={"schema":3,"orders":orders,"served":0,"phase":"stock","hand":-1,
  "stock":d.stock,"reserve":d.reserve,"ledger":d,"area":"floor","sku":promotion,"queue":[0,1,2],"active":0,"waiting":3,
  "mood":mood,"card":card,"promotion":promotion,"turn":0,"held":[],"lost":[],"coached":not experienced,
  "till":0,"mistakes":0,"belt":[],"total":0,"cash":0,"change":0,"scanned":[],
  "errors":0,"reason":"","notice":"","n":n}
 return s

static func valid(s:Dictionary)->bool:
 if s.get("schema")!=3 or not s.has_all(create(1).keys()):return false
 if not L.valid(s.ledger) or s.stock!=s.ledger.stock or s.reserve!=s.ledger.reserve:return false
 if not s.sku in range(3) or s.area not in ["floor","dock","equip"]:return false
 if not s.orders is Array or not s.queue is Array or not s.n is int:return false
 if s.orders!=create(s.n).orders or s.card!=create(s.n).card:return false
 if not s.belt is Array or not s.scanned is Array:return false
 var guest=s.get("walkin",-1)
 if not guest is int or guest not in [-1,0,1,2]:return false
 if guest>=0 and s.phase not in ["cash","scan"]:return false
 if s.phase in ["cash","scan"]:
  if s.active not in range(COUNT) or (s.belt!=[s.walkin] or s.stock[s.walkin]<=0 if visitor(s) else (s.belt!=s.orders[s.active] or needs(s,s.active)>=0)):return false
  var total=0
  var seen=[]
  for k in s.scanned:
   if k not in range(s.belt.size()) or k in seen:return false
   total+=PRICE[s.belt[k]];seen.append(k)
  if total!=s.total or (s.phase=="cash")!=(seen.size()==s.belt.size()):return false
  if s.phase=="cash" and s.cash!=(s.total if payment_card(s) else (int(s.total/10)+1)*10+10*(s.active%2)):return false
 if s.phase not in ["stock","scan","cash","failed"] or s.served<0 or s.served>COUNT:return false
 if s.phase=="failed":return s.lost.size()>COUNT-TARGET
 if s.queue.is_empty() or s.active not in s.queue:return false
 if s.stock.size()!=3 or s.reserve.size()!=3 or s.orders.size()!=COUNT or s.mood.size()!=COUNT:return false
 if s.waiting!=s.queue.size()+s.served+s.lost.size():return false
 if s.hand not in [-1,0,1,2]:return false
 for j in s.queue:
  if j not in range(COUNT) or s.mood[j]<=0:return false
  for i in s.orders[j]:
   if i not in range(3):return false
 return true

static func who(s:Dictionary,i:int)->String:return NAMES[posmod(s.n+i,COUNT)]

static func visitor(s:Dictionary)->bool:return s.get("walkin",-1)>=0
static func payment_card(s:Dictionary)->bool:return visitor(s) or s.card[s.active]
static func cashier_name(s:Dictionary)->String:return "Сосед" if visitor(s) else who(s,s.active)

static func demand_left(s:Dictionary,i:int)->int:
 var count=demand(s,i)
 for j in range(s.waiting,COUNT):count+=s.orders[j].count(i)
 return count

static func spending(d:Dictionary)->Array:
 var equip=L.RACK_PRICE*int(d.rack)+L.SCANNER_PRICE*int(d.scanner)
 var fees=L.EXPRESS*d.priority
 var supplies=0
 for i in 3:supplies+=d.acquired[i]*L.COST[i]
 for order in d.orders:supplies+=L.COST[order.sku]
 return [equip,supplies,fees]

static func recovery_item(s:Dictionary)->int:
 if s.phase!="stock" or not s.ledger.orders.is_empty():return -1
 var d:Dictionary=s.ledger
 # Only open this extra sale when every actual customer has an item they
 # cannot buy from the shelves, the stockroom or an ordinary restock.
 var stockroom=[0,0,0]
 var affordable=[false,false,false]
 for i in 3:
  stockroom[i]=d.stock[i]+d.reserve[i]
  affordable[i]=L.order_error(d,i,false)==""
 for j in s.queue:
  var reachable=true
  for i in 3:
   if s.orders[j].count(i)>stockroom[i] and not affordable[i]:
    reachable=false;break
  if reachable:return -1
 var best=-1
 var gain=-1
 for i in 3:
  if stockroom[i]<=0:continue
  # Price alone can be misleading: selling a scarce category may increase
  # its own safety reserve. Prefer dollars the manager can actually use.
  var existing:=maxi(0,L.COST[i]-maxi(0,stockroom[i]-2)*PRICE[i])
  var after:=maxi(0,L.COST[i]-maxi(0,stockroom[i]-3)*PRICE[i])
  var score:int=PRICE[i]-(after-existing)
  if score>gain or (score==gain and best>=0 and d.stock[i]>0 and d.stock[best]==0):
   best=i;gain=score
 return best

static func needs(s:Dictionary,j:int)->int:
 for i in 3:
  if s.orders[j].count(i)>s.stock[i]:return i
 return -1

static func paused(s:Dictionary)->bool:
 return s.coached and s.served==0 and s.lost.is_empty()

static func _refill_queue(s:Dictionary)->void:
 while s.queue.size()<3 and s.waiting<COUNT:
  s.queue.append(s.waiting);s.waiting+=1
 if s.lost.size()>COUNT-TARGET:
  s.phase="failed";return
 if s.queue.is_empty():
  s.phase="done";return
 if s.active not in s.queue:s.active=s.queue[0]

static func _leave(s:Dictionary,j:int,why:String)->void:
 s.lost.append(j);s.queue.erase(j)
 s.reason=who(s,j)+" ушёл: "+why+"."
 if j==s.active:s.hand=-1

static func _time(s:Dictionary,exclude:int=-1)->void:
 s.turn+=1
 L.advance(s.ledger,1)
 for o in s.ledger.orders:
  if o.eta==0 and o.placed+(1 if o.express else 3)==s.ledger.now:
   s.notice="Приёмка: "+GOODS[o.sku]+" доставлено. Нажми на ящик у фургона."
 if not paused(s):
  for j in s.queue.duplicate():
   if j==exclude:continue
   s.mood[j]-=1
   if s.mood[j]<=0:
    var missing=needs(s,j)
    _leave(s,j,"нет товара «"+GOODS[missing]+"»" if missing>=0 else "долго ждал")
 _refill_queue(s)

static func _reset_belt(s:Dictionary)->void:
 s.phase="stock";s.mistakes=0;s.scanned=[];s.belt=[]
 s.cash=0;s.total=0;s.change=0;s.hand=-1
 s.erase("walkin")

static func shipment(d:Dictionary,i:int)->Dictionary:
 for o in d.orders:
  if o.sku==i:return o
 return {}

static func demand(s:Dictionary,i:int)->int:
 var count=0
 for j in s.queue:count+=s.orders[j].count(i)
 return count

static func _dock(s:Dictionary,cmd:String,i:int)->String:
 var d=s.ledger
 match cmd:
  "floor":s.area="floor";return ""
  "dock":
   s.area="dock";s.hand=-1
   var missing=needs(s,s.active)
   if missing>=0:s.sku=missing
   if not d.orders.is_empty():
    s.sku=d.orders[0].sku
    for o in d.orders:
     if o.eta==0:s.sku=o.sku;break
   return ""
  "equip":s.area="equip";return ""
  "sku":
   if i<3:s.sku=i;s.area="dock"
  "wait":
   if d.orders.any(func(o):return o.eta>0):_time(s)
  "order","express":
   if s.area!="dock" or i!=s.sku:return ""
   var express=cmd=="express"
   if not L.order(d,i,express):return L.order_error(d,i,express)
   _time(s)
   return "Ящик заказан. Во время доставки можно обслужить другого."
  "receive":
   if s.area!="dock" or not L.receive(d,i):return "Этот груз ещё не прибыл или уже принят."
   s.area="floor";s.hand=-1
   return "Поставка на складе. Возьми ящик и пополни полку."
  "upgrade":
   if s.area!="equip" or i>1:return ""
   var key=["rack","scanner"][i]
   if not L.upgrade(d,key):return L.upgrade_error(d,key)
   return "Новые полки: 5 мест для каждого товара." if i==0 else "Пробивай весь чек одним касанием товара."
 return ""

static func turn(s:Dictionary,cmd:String,i:int)->String:
 if s.phase in ["done","failed"] or i<0:return ""
 s.reason="";s.notice=""
 var j=s.active
 match s.phase:
  "stock":
   if cmd=="select" and i in s.queue:
    s.active=i;s.hand=-1;return ""
   if cmd in ["floor","dock","equip","sku","wait","order","express","receive","upgrade"]:
    return _dock(s,cmd,i)
   if s.area!="floor":return ""
   if cmd=="walkin" and i<3 and i==recovery_item(s) and s.stock[i]>0:
    s.walkin=i;s.phase="scan";s.belt=[i];s.hand=-1
    return "Разовая продажа. Выручка останется в магазине, смена не зачтётся."
   if cmd=="take" and i<3:
    if s.stock[i]>=s.ledger.capacity:return "Полка полна. Выбери покупателя."
    if s.reserve[i]==0:
     s.sku=i;s.area="dock";s.hand=-1
     return "На складе пусто. Выбери способ доставки или прими заказ."
    s.hand=i
    return "В руках: "+GOODS[i]+". Перенеси на полку с тем же ценником."
   if cmd=="shelf" and i<3:
    if s.hand<0:return "Выбери коробку у прилавка."
    if s.hand!=i:return "Сверь товар с ценником."
    var units=mini(3,mini(s.reserve[i],s.ledger.capacity-s.stock[i]))
    if units<=0:return ""
    s.stock[i]+=units;s.reserve[i]-=units;s.hand=-1
    _time(s);return ""
   if cmd=="hold" and j not in s.held:
    s.held.append(j);s.mood[j]+=4;return "Купон за задержку. +4 хода, из премии −$1."
   if cmd=="checkout":
    var i_need=needs(s,j)
    if i_need>=0:return "Не хватает товара: "+GOODS[i_need]+"."
    s.hand=-1;s.phase="scan";s.belt=s.orders[j].duplicate()
    return "Пробей покупки на ленте."
  "scan":
   if cmd!="scan" or i>=s.belt.size() or i in s.scanned:return ""
   for k in s.belt.size():
    if k in s.scanned or (k!=i and not s.ledger.scanner):continue
    s.scanned.append(k)
    s.total+=PRICE[s.belt[k]]
   if s.scanned.size()==s.belt.size():
    s.cash=s.total if payment_card(s) else (int(s.total/10)+1)*10+10*(j%2)
    s.phase="cash"
  "cash":
   if cmd=="coin" and i<4 and not payment_card(s):s.change=mini(99,s.change+COINS[i])
   elif cmd=="clear":s.change=0
   elif cmd=="pay":
    if s.change!=s.cash-s.total:
     s.errors+=1;s.change=0;s.mistakes+=1
     if s.mistakes==1:return "Не та сдача! Ещё ошибка — покупатель уйдёт."
     _leave(s,j,"два неверных расчёта")
     _reset_belt(s);_time(s);return ""
    if not L.sell(s.ledger,s.belt):return "Остатки изменились. Возобнови смену."
    if visitor(s):
     s.walkin_sales=int(s.get("walkin_sales",0))+1
     s.till+=s.total
     _reset_belt(s)
     return "Разовая продажа прошла. Проверь обычную закупку в приёмке."
    s.served+=1;s.till+=s.total;s.queue.erase(j)
    _reset_belt(s);_time(s)
    return ""
 return ""

static func deduction(s:Dictionary)->int:return mini(48,2*s.errors+12*s.lost.size()+s.held.size())
