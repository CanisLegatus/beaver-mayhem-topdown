extends RefCounted
const CheckIn=preload("res://scripts/jobs/shift_check_in.gd")
const Supply=preload("res://scripts/jobs/guard_supply.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const RENT:=36
const PRACTICE_CASH:=88
const RATE:=2
const TANK_CAP:=12.0
const CAN_SIZE:=5.0
var state:=CheckIn.make(Watch.DURATION,RENT)
var watch:Dictionary
var stock:=Supply.quarry_stock()
var balance:Callable
var change:Callable
var carried_ore:=0
var sold_ore:=0
var sales:=0
var expenses:=0
var stolen:=0
var tank:=2.40
var carried_can:=false
var practice_cash:=PRACTICE_CASH
var practice:=true
var dog_sent:=false
var dog_miss:=false
var dog_due:=-1.
var dog_charge:=0.
var raid_unit_taken:=false

func setup(seed_:int,balance_:Callable=Callable(),change_:Callable=Callable())->void:
 watch=Watch.create(seed_)
 if balance_.is_valid() and change_.is_valid():
  balance=balance_;change=change_;practice=false
 else:
  balance=func()->int:return practice_cash
  change=_change_practice

func _change_practice(delta:int)->bool:
 if practice_cash+delta<0:return false
 practice_cash+=delta
 return true

func active()->bool:return state.phase=="active" and not watch.finished
func checkout_pending()->bool:return state.phase=="active" and watch.finished
func checkout()->bool:
 # Work stops on the bell, but only the physical tabulator closes books.
 return checkout_pending() and CheckIn.finish(state)
func begin()->bool:
 if not CheckIn.begin(state,balance,change):return false
 expenses+=int(state.cost)
 return true

func advance(dt:float,present:bool)->Array:
 if not active():return []
 var before:=float(watch.seconds)
 var cues:=Watch.tick(watch,dt)
 Supply.hunger(stock,float(watch.seconds)-before)
 if "loss" in cues:
  if stock.diesel>0:
   stock.diesel-=1;stolen+=1;raid_unit_taken=true
  else:cues.erase("loss")
 if watch.finished:
  watch.delivery={}
  watch.dogs=0.;dog_sent=false;dog_due=-1.
 else:cues.append_array(Supply.step_delivery(watch,present))
 return cues

func _shopping(delta:int)->bool:
 if not active() or not bool(change.call(delta)):return false
 expenses-=delta
 return true

func order(items:Dictionary,express:bool)->int:
 if not active():return -1
 return Supply.place(stock,watch,items,express,balance,_shopping)

func accept_delivery()->bool:
 return active() and Supply.accept(stock,watch)

func report_shortage(items:Dictionary)->String:
 if not active():return "closed"
 return Supply.claim(stock,watch,items,balance,_shopping)

func take_can()->bool:
 if not active() or carried_can or stock.diesel<=0:return false
 stock.diesel-=1;carried_can=true
 return true

func refill()->bool:
 if not active() or not carried_can or tank>TANK_CAP-CAN_SIZE+.000001:return false
 tank+=CAN_SIZE;carried_can=false
 return true

func burn(litres:float)->bool:
 if not active() or not is_finite(litres) or litres<0. or tank<litres:return false
 tank=maxf(0.,tank-litres)
 return true

func collect(result:Dictionary)->void:
 if active():carried_ore+=maxi(0,int(result.get("ore",0)))

func sell()->int:
 if not active() or carried_ore<=0:return 0
 var pay:=carried_ore*RATE
 if not bool(change.call(pay)):return 0
 sales+=pay;sold_ore+=carried_ore;carried_ore=0
 return pay

func net()->int:return sales-expenses-int(stock.debt)

func feed()->bool:return active() and Supply.feed(stock)

func request_dog(automatic:=false)->String:
 if not active() or watch.dogs>0. or dog_sent or dog_due>=0. or not Watch.active(watch) or stock.diesel<=0:return ""
 var satiety:=float(stock.satiety)
 var mode:=Supply.dog_mode(satiety)
 if mode=="refuse" or (automatic and mode!="auto"):return mode
 dog_charge=Supply.dog_cooldown(satiety)
 dog_miss=mode=="slow" and Supply.slow_miss(watch)
 stock.satiety=maxf(0.,satiety-Supply.CHASE_COST)
 if mode=="slow":dog_due=float(watch.seconds)+Supply.SLOW_RESPONSE
 else:dog_sent=true
 return mode

func dog_tick(thief_distance:float)->bool:
 if not Watch.active(watch):
  if dog_due>=0. or dog_sent:watch.dogs=maxf(watch.dogs,dog_charge)
  dog_sent=false;dog_due=-1.;return false
 if dog_due>=0. and float(watch.seconds)>=dog_due:
  dog_due=-1.;dog_sent=true
 if dog_sent and not dog_miss and thief_distance<1.38:
  dog_sent=false
  return Watch.intercept(watch,"dogs",true,dog_charge)
 return false
