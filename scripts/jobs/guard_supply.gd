extends RefCounted
const Payroll=preload("res://scripts/jobs/guard_shift_ledger.gd")
const SHIFT_ORDER_LIMIT:=1680.0 # 24-minute watch plus maximum delivery lead and service tail
## Campaign stores survive shifts. Deliveries and in-progress chases belong to the saved watch.
const UNITS := ["water", "tea", "coffee", "food", "ammo", "battery"]
const TITLES := {"water":"Вода · 5 л","tea":"Чай","coffee":"Дрип-кофе","food":"Корм «Собачка»","ammo":"Патроны","battery":"Аккумулятор"}
const CAP := {"water_ml":5000,"tea":10,"coffee":5,"food":5,"ammo":20,"battery":3}
const PRICE := {"water":6,"tea":1,"coffee":4,"food":5,"ammo":2,"battery":3}
const DELIVERY_FEE := 4
const EXPRESS_FEE := 8
const EXPRESS_SECONDS := 15
const APPROACH_SECONDS := 8.0
const KNOCK_SECONDS := 32.0
const OPEN_SECONDS := 45.0
const AWAY_SECONDS := 10.0
const LEAVE_SECONDS := 7.0
const FALSE_FINE := 15
const CUP_ML := 250
const FEED_GAIN := 36.0
const CHASE_COST := 11.0
const HUNGER_PER_SECOND := 0.045
const SLOW_RESPONSE := 1.65

static func fresh() -> Dictionary:
 return {"schema":1,"water_ml":5000,"tea":4,"coffee":1,"food":1,"ammo":6,"battery":1,"battery_seconds":60.0,
  "satiety":70.0,"kettle":3,"discount":false,"debt":0,"pest_debt":0,"serial":0}

## The courier takes the same order, wallet, clock, shortage and receipt
## through either doorway. Only the product catalogue differs by depot.
const QUARRY_UNITS := ["diesel","food"]
const QUARRY_CAP := {"diesel":3,"food":5}
const QUARRY_PRICE := {"diesel":19,"food":5}

static func quarry_stock() -> Dictionary:
 return {"schema":1,"profile":"quarry","diesel":2,"food":1,
  "satiety":70.0,"discount":false,"debt":0,"serial":0}

static func order_units(stock:Dictionary) -> Array:
 return QUARRY_UNITS if stock.get("profile")=="quarry" else UNITS

static func order_title(id:String) -> String:
 return "Дизель · 5 л" if id=="diesel" else String(TITLES.get(id,""))

static func unit_price(stock:Dictionary,id:String) -> int:
 return int((QUARRY_PRICE if stock.get("profile")=="quarry" else PRICE).get(id,0))

static func _capacity(stock:Dictionary,id:String) -> int:
 return int((QUARRY_CAP if stock.get("profile")=="quarry" else CAP).get(id,0))

static func _integer(x:Variant, cap:int) -> bool:
 return x is int and x>=0 and x<=cap

static func _number(x:Variant, cap:float) -> bool:
 return (x is int or x is float) and is_finite(float(x)) and x>=0 and x<=cap

static func restore(raw:Variant) -> Dictionary:
 var result:=fresh()
 if not raw is Dictionary or raw.get("schema")!=1:return result
 for key:String in CAP:
  if _integer(raw.get(key),CAP[key]):result[key]=raw[key]
 if _number(raw.get("battery_seconds"),60.):result.battery_seconds=float(raw.battery_seconds)
 if _number(raw.get("satiety"),100.0):result.satiety=float(raw.satiety)
 for p:Array in [["kettle",3],["debt",1000000],["pest_debt",1000000],["serial",1000000000]]:
  if _integer(raw.get(p[0]),p[1]):result[p[0]]=raw[p[0]]
 if raw.get("discount") is bool:result.discount=raw.discount
 return result

static func make_counts(stock:Dictionary={}) -> Dictionary:
 var result:Dictionary={}
 for id:String in order_units(stock):result[id]=0
 return result

static func limit(stock:Dictionary,id:String) -> int:
 if id not in order_units(stock):return 0
 if stock.get("profile")=="quarry":
  return mini(1,_capacity(stock,id)-int(stock.get(id,0))) if id=="diesel" else _capacity(stock,id)-int(stock.get(id,0))
 if id=="water":
  # A sealed 5 L replacement fits only when the old jug is empty.
  return int(stock.water_ml==0)
 return _capacity(stock,id)-int(stock.get(id,0))

static func counts_valid(items:Variant,stock:Dictionary={}) -> bool:
 var ids:=order_units(stock)
 if not items is Dictionary:return false
 var legacy:bool=stock.get("profile")!="quarry" and not items.has("battery")
 if items.size()!=ids.size()-int(legacy):return false
 for id:String in ids:
  var count_cap:=1 if id in ["water","diesel"] else _capacity(stock,id)
  if not _integer(items.get(id,0 if legacy and id=="battery" else null),count_cap):return false
 return true

static func is_empty(items:Dictionary) -> bool:
 for id:String in items:
  if items.get(id,0)>0:return false
 return true

static func quote(stock:Dictionary,items:Dictionary,express:bool) -> int:
 if not counts_valid(items,stock) or is_empty(items):return -1
 var total:=DELIVERY_FEE+(EXPRESS_FEE if express else 0)
 for id:String in order_units(stock):
  if int(items.get(id,0))>limit(stock,id):return -1
  total+=unit_price(stock,id)*int(items.get(id,0))
 return roundi(float(total)*.8) if stock.discount else total

static func restore_order(raw:Variant, stock:Dictionary, clock:float) -> Dictionary:
 if not raw is Dictionary or raw.is_empty():return {}
 if raw.get("phase") not in ["transit","approach","knock","open","leave"]:return {}
 if not counts_valid(raw.get("asked"),stock) or not counts_valid(raw.get("packed"),stock) or is_empty(raw.asked):return {}
 if not _integer(raw.get("serial"),stock.serial) or raw.serial!=stock.serial:return {}
 for key:String in ["due","phase_at","until"]:
  if not _number(raw.get(key),SHIFT_ORDER_LIMIT):return {}
 if raw.phase_at>clock or raw.until<raw.phase_at:return {}
 if not _number(raw.get("away",0.),SHIFT_ORDER_LIMIT):return {}
 for id:String in order_units(stock):
  if int(raw.packed.get(id,0))>int(raw.asked.get(id,0)):return {}
  if raw.phase!="leave" and int(raw.asked.get(id,0))>limit(stock,id):return {}
 return raw.duplicate(true)

static func place(stock:Dictionary, watch:Dictionary, items:Dictionary, express:bool, balance:Callable, change:Callable) -> int:
 if watch.get("finished",true) or not watch.get("delivery",{}).is_empty():return -1
 var charge:=quote(stock,items,express)
 if charge<0 or int(balance.call())<charge+stock.debt:return -1
 var held_debt:=int(stock.debt)
 if not bool(change.call(-charge-held_debt)):return -1
 var fee:=DELIVERY_FEE+(EXPRESS_FEE if express else 0)
 if stock.discount:fee=roundi(float(fee)*.8)
 Payroll.note_order(watch,charge-fee,fee,held_debt)
 stock.debt=0
 stock.discount=false
 stock.serial+=1
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard/supply/v1",watch.seed,stock.serial])
 var delay:=EXPRESS_SECONDS if express else rng.randi_range(90,180)
 var packed:=items.duplicate()
 var missing_roll:=rng.randi_range(0,99)
 var missing_share:=0. if missing_roll>=23 else .26 if missing_roll>=7 else .64
 if missing_share>0.:
  var total:=0
  for id:String in order_units(stock):total+=int(packed.get(id,0))
  for _i:int in maxi(1,roundi(total*missing_share)):
   var possible:Array[String]=[]
   for id:String in order_units(stock):
    if int(packed.get(id,0))>0:possible.append(id)
   if possible.is_empty():break
   packed[possible[rng.randi_range(0,possible.size()-1)]]-=1
 var now:=float(watch.seconds)
 watch.delivery={"phase":"transit","serial":stock.serial,"asked":items.duplicate(),"packed":packed,
  "due":now+delay,"phase_at":now,"until":now+delay-APPROACH_SECONDS,"away":0.0}
 return delay

static func _stage(order:Dictionary,next:String,at:float,duration:float) -> void:
 order.phase=next;order.phase_at=at;order.until=at+duration
 order.away=0.0

static func step_delivery(watch:Dictionary, present:bool) -> Array[String]:
 var cues:Array[String]=[]
 var order:Dictionary=watch.get("delivery",{})
 if order.is_empty():return cues
 var now:=float(watch.seconds)
 if order.phase=="open":
  if present:order.away=0.0
  elif order.away<=0.:order.away=now+AWAY_SECONDS
  if order.away>0. and now>=order.away:
   _stage(order,"leave",order.away,LEAVE_SECONDS);cues.append("missed")
 while now>=float(order.until):
  var boundary:=float(order.until)
  match String(order.phase):
   "transit":_stage(order,"approach",boundary,APPROACH_SECONDS if float(order.due)<=boundary else float(order.due)-boundary);cues.append("arrival")
   "approach":_stage(order,"knock",boundary,KNOCK_SECONDS);cues.append("knock")
   "knock","open":_stage(order,"leave",boundary,LEAVE_SECONDS);cues.append("missed")
   "leave":watch.delivery={};cues.append("gone");break
   _:break
 return cues

static func open_door(watch:Dictionary) -> bool:
 var order:Dictionary=watch.get("delivery",{})
 if order.get("phase")!="knock" or float(watch.seconds)>=float(order.until) or watch.finished:return false
 _stage(order,"open",watch.seconds,OPEN_SECONDS)
 return true

static func _take(stock:Dictionary, items:Dictionary) -> void:
 for id:String in order_units(stock):
  if id=="water":
   if items.water>0 and stock.water_ml==0:stock.water_ml=CAP.water_ml
  else:
   var old:=int(stock.get(id,0))
   stock[id]=mini(_capacity(stock,id),old+int(items.get(id,0)))

static func accept(stock:Dictionary,watch:Dictionary) -> bool:
 var order:Dictionary=watch.get("delivery",{})
 if order.get("phase")!="open" or watch.finished or float(watch.seconds)>=float(order.until):return false
 _take(stock,order.packed)
 _stage(order,"leave",watch.seconds,LEAVE_SECONDS)
 return true

static func claim(stock:Dictionary,watch:Dictionary,report:Dictionary,balance:Callable,change:Callable) -> String:
 var order:Dictionary=watch.get("delivery",{})
 if order.get("phase")!="open" or watch.finished or float(watch.seconds)>=float(order.until):return "closed"
 if not counts_valid(report,stock) or is_empty(report):return "incomplete"
 var incomplete:=false
 for id:String in order_units(stock):
  var actual:=int(order.asked.get(id,0))-int(order.packed.get(id,0))
  var said:=int(report.get(id,0))
  if said>0 and said!=actual:
   var debit:=mini(FALSE_FINE,maxi(0,int(balance.call())))
   if debit>0 and not bool(change.call(-debit)):return "closed"
   Payroll.note_wallet(watch,"claims",debit)
   stock.debt+=FALSE_FINE-debit
   _take(stock,order.packed)
   _stage(order,"leave",watch.seconds,LEAVE_SECONDS)
   return "false"
  if said!=actual:incomplete=true
 if incomplete:return "incomplete"
 _take(stock,order.asked)
 stock.discount=true
 _stage(order,"leave",watch.seconds,LEAVE_SECONDS)
 return "correct"

static func fill_count(stock:Dictionary) -> int:
 return mini(3-int(stock.kettle),floori(float(stock.water_ml)/CUP_ML))

static func fill_kettle(stock:Dictionary) -> int:
 var cups:=fill_count(stock)
 stock.water_ml-=cups*CUP_ML
 stock.kettle+=cups
 return cups

static func use_drink(stock:Dictionary,id:String) -> bool:
 if id not in ["tea","coffee"] or stock[id]<=0 or stock.kettle<=0:return false
 stock[id]-=1
 stock.kettle-=1
 return true

static func feed(stock:Dictionary) -> bool:
 if stock.food<=0 or stock.satiety>=100.:return false
 stock.food-=1
 stock.satiety=minf(100.,stock.satiety+FEED_GAIN)
 return true

static func hunger(stock:Dictionary, seconds:float) -> void:
 stock.satiety=maxf(0.,float(stock.satiety)-maxf(0.,seconds)*HUNGER_PER_SECOND)

static func dog_mode(satiety:float) -> String:
 # Automatic interception starts at exactly 90%; recovery keeps the existing hunger curve.
 if satiety>=90.:return "auto"
 if satiety>=50.:return "command"
 if satiety>=20.:return "slow"
 return "refuse"

static func dog_cooldown(satiety:float) -> float:
 if satiety>=90.:return 12.0
 return lerpf(56.,18.,clampf((satiety-20.)/70.,0.,1.))

static func slow_miss(watch:Dictionary) -> bool:
 return posmod(hash(["guard/hungry-chase",watch.seed,watch.index]),2)==0


const PEST_PER_ANIMAL:=2

# A successful service bill is collected once, even after save/resume. Wallet
# cash is debited immediately; all stored consumables are seized on default.
static func settle_pest(watch:Dictionary,stock:Dictionary,balance:Callable,change:Callable)->Dictionary:
 var v:Dictionary=watch.get("raccoons",{})
 var count:=int(v.get("bill_count",0))
 if count<=0 or v.get("bill_settled",false):return {}
 var fee:=count*PEST_PER_ANIMAL
 var cash:=mini(fee,maxi(0,int(balance.call())))
 if cash>0 and not bool(change.call(-cash)):return {}
 var seized:={};var credit:=0
 if cash<fee:
  for key in ["tea","coffee","food","ammo"]:
   seized[key]=int(stock.get(key,0));credit+=int(seized[key])*PRICE[key];stock[key]=0
  if int(stock.get("battery",0))>0:
   seized.battery=int(stock.battery);credit+=int(seized.battery)*PRICE.battery
   stock.battery=0
  seized.water_ml=int(stock.get("water_ml",0))+int(stock.get("kettle",0))*CUP_ML
  credit+=floori(float(seized.water_ml)*PRICE.water/5000.)
  stock.water_ml=0;stock.kettle=0
  credit=mini(fee-cash,credit)
 var remainder:=maxi(0,fee-cash-credit)
 stock.pest_debt=int(stock.get("pest_debt",0))+remainder
 v.bill_settled=true
 v.bill_result={"fee":fee,"cash":cash,"credit":credit,"debt":remainder,"seized":seized}
 var ledger:Dictionary=watch.get(Payroll.KEY,{})
 if not ledger.is_empty():
  ledger.pest_cash=int(ledger.get("pest_cash",0))+cash
  ledger.pest_credit=int(ledger.get("pest_credit",0))+credit
 return v.bill_result

# Stored cells and the installed cell are independent. Changing a battery
# discards any charge still in the old cell; nothing is charged from mains.
static func draw_flashlight(stock:Dictionary,dt:float)->bool:
 stock.battery_seconds=maxf(0.,float(stock.get("battery_seconds",60.))-maxf(0.,dt))
 if stock.battery_seconds<.000001:stock.battery_seconds=0.
 return stock.battery_seconds>0.

static func replace_battery(stock:Dictionary)->bool:
 if int(stock.get("battery",0))<=0:return false
 stock.battery-=1;stock.battery_seconds=60.
 return true
