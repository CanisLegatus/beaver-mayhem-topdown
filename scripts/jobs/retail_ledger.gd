extends RefCounted
## One local supplier per shop. Pure Variant state: no scene, player wallet,
## campaign treasury, RNG or wall clock here. The board owns the site identity.
const C=preload("res://scripts/jobs/catalog.gd")
const COST=[21,12,27] # one case, not a single unit
const EXPRESS:=5
const RACK_PRICE:=46
const SCANNER_PRICE:=53
const START_BUDGET:=90
const CASE_SIZE:=3
const MAX_UNITS:=9
const SKUS:=3

static func create(n:int)->Dictionary:
 var promo:=posmod(n,SKUS)
 var reserve:=[3,3,3]
 reserve[promo]+=CASE_SIZE
 return {"schema":1,"promo":promo,"budget":START_BUDGET,"stock":[0,0,0],"reserve":reserve,
  "capacity":3,"rack":false,"scanner":false,"serial":0,"now":0,"orders":[],
  "acquired":[0,0,0],"sold":[0,0,0],"priority":0,"turnover":0}

static func _has_order(d:Dictionary,sku:int)->bool:
 for o in d.orders:
  if o.sku==sku:return true
 return false

## Solvency invariant: preserve one restock for each short SKU. Even a sale
## reducing 3 units to 2 cannot bankrupt the shop: the last unit above 2
## counts only for what the next customer will pay for it, never more.
static func protected_cash(d:Dictionary,ordered_sku:int=-1)->int:
 var reserve:=0
 for i in SKUS:
  var total:int=d.stock[i]+d.reserve[i]
  if i==ordered_sku or _has_order(d,i):total+=CASE_SIZE
  reserve+=maxi(0,COST[i]-maxi(0,total-2)*C.PRICE[i])
 return reserve

static func order_error(d:Dictionary,sku:int,express:bool=false)->String:
 if sku<0 or sku>=SKUS:return "Выбери товар."
 if _has_order(d,sku):return "Этот товар уже заказан. Проверь приёмку."
 if d.stock[sku]+d.reserve[sku]+CASE_SIZE>MAX_UNITS:return "Нет места для ящика. Продай часть запаса."
 var left:int=d.budget-COST[sku]-(EXPRESS if express else 0)
 if left<0:return "Не хватает денег магазина."
 if left<protected_cash(d,sku):return "Нужен резерв на другие товары. Выбери обычную доставку или продай запас."
 return ""

static func order(d:Dictionary,sku:int,express:bool=false)->bool:
 if order_error(d,sku,express)!="":return false
 var lead:=1 if express else 3
 d.budget-=COST[sku]+(EXPRESS if express else 0)
 d.serial+=1
 if express:d.priority+=1
 d.orders.append({"id":d.serial,"sku":sku,"qty":CASE_SIZE,"placed":d.now,
  "eta":lead,"express":express})
 return true

static func advance(d:Dictionary,ticks:int)->void:
 if ticks<=0:return
 d.now=mini(d.now+mini(ticks,1000000000),2000000000)
 for o in d.orders:o.eta=maxi(0,o.eta-ticks)
 # No warehouse credit until the player accepts the right delivery.

static func receive(d:Dictionary,order_id:int)->bool:
 for i in d.orders.size():
  var o:Dictionary=d.orders[i]
  if o.id!=order_id:continue
  if o.eta>0 or d.reserve[o.sku]+d.stock[o.sku]+o.qty>MAX_UNITS:return false
  d.reserve[o.sku]+=o.qty
  d.acquired[o.sku]+=1
  d.orders.remove_at(i)
  return true
 return false

static func upgrade_error(d:Dictionary,key:String)->String:
 if key not in ["scanner","rack"]:return "Выбери оборудование."
 if d[key]:return "Уже установлено."
 var left:int=d.budget-(SCANNER_PRICE if key=="scanner" else RACK_PRICE)
 if left<0:return "Не хватает денег магазина."
 if left<protected_cash(d):return "Не трогай резерв поставщика. Сначала обслужи покупателей."
 return ""

static func upgrade(d:Dictionary,key:String)->bool:
 if upgrade_error(d,key)!="":return false
 d.budget-=SCANNER_PRICE if key=="scanner" else RACK_PRICE
 d[key]=true
 if key=="rack":d.capacity=5
 return true

static func sell(d:Dictionary,basket:Array)->bool:
 if basket.is_empty():return false
 var taken:=[0,0,0]
 var cash:=0
 for i in basket:
  if not i is int or i<0 or i>=SKUS:return false
  taken[i]+=1
  if taken[i]>d.stock[i]:return false
  cash+=C.PRICE[i]
 for i in SKUS:
  d.stock[i]-=taken[i]
  d.sold[i]+=taken[i]
 d.budget+=cash
 d.turnover+=cash
 return true

## Inventory + cash conservation disallows duplicate IDs, phantom deliveries
## and negative balances even after serialization. Unknown board metadata is OK.
static func valid(data:Variant)->bool:
 if not data is Dictionary or data.get("schema")!=1:return false
 var d:Dictionary=data
 for key in ["promo","serial","priority","turnover","now","budget","capacity"]:
  if not d.get(key) is int or d[key]<0 or d[key]>2000000000:return false
 if d.promo>=SKUS or d.priority>d.serial:return false
 if not d.get("scanner") is bool or not d.get("rack") is bool:return false
 if d.capacity!=(5 if d.rack else 3):return false
 var serial:=0
 var cash:=START_BUDGET-EXPRESS*int(d.priority)-(RACK_PRICE if d.rack else 0)-(SCANNER_PRICE if d.scanner else 0)
 var revenue:=0
 for key in ["stock","reserve","acquired","sold"]:
  if not d.get(key) is Array or d[key].size()!=SKUS:return false
  for n in d[key]:
   if not n is int or n<0 or n>100000000:return false
 if not d.get("orders") is Array or d.orders.size()>SKUS:return false
 var prev:=0
 var pending:=[0,0,0]
 for o in d.orders:
  if not o is Dictionary or not o.get("express") is bool:return false
  for key in ["id","sku","qty","eta","placed"]:
   if not o.get(key) is int or o[key]<0:return false
  if o.id<=prev or o.id>d.serial or o.sku>=SKUS or o.qty!=CASE_SIZE:return false
  if o.placed>d.now or o.eta!=maxi(0,(1 if o.express else 3)-(d.now-o.placed)):return false
  if pending[o.sku]>0:return false
  prev=o.id
  pending[o.sku]=o.qty
  serial+=1
  cash-=COST[o.sku]
 for i in SKUS:
  var total:int=d.stock[i]+d.reserve[i]
  if d.stock[i]>d.capacity or total+pending[i]>MAX_UNITS:return false
  var opening:=CASE_SIZE*(2 if i==d.promo else 1)
  if total+d.sold[i]!=opening+CASE_SIZE*d.acquired[i]:return false
  serial+=d.acquired[i]
  revenue+=C.PRICE[i]*d.sold[i]
  cash-=COST[i]*d.acquired[i]
 return serial==d.serial and revenue==d.turnover and cash+revenue==d.budget and d.budget>=protected_cash(d)
