extends SceneTree
const Farm=preload("res://scripts/jobs/farm_shift.gd")
const Fixture=preload("res://tests/jobs_farm_fixture.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func _check(test:bool,what:String)->void:
 checks+=1
 if not test:
  failures+=1
  if failures<24:printerr("FAIL farm: ",what)
func _test()->void:
 var distinct:={}
 var fallback_paid:=0
 var market_wins:=0
 var orders_win:=0
 var mulch_wins:=0
 var avg:=[0,0,0]
 for seed_id:int in range(200):
  var source:=Farm.create(seed_id)
  var signature:=str(source.weather)+str(source.orders)+str(source.prices)
  distinct[signature]=true
  _check(Farm.valid(source) and source==Farm.create(seed_id),"deterministic untouched save")
  var scores:=[]
  for strategy in 3:
   var s:=source.duplicate(true)
   for action:int in Fixture.actions(s,strategy):
    Farm.turn(s,action)
    _check(s.done or Farm.valid(s),"persistable after each legal action, seed %d op %d"%[seed_id,action])
   _check(s.done and s.harvested==s.sold and s.stock==[0,0,0,0,0],"all accumulated goods settle once, seed %d"%seed_id)
   _check(s.raw>=Farm.pay(s) and Farm.pay(s)<=45,"payout sourced from revenue and capped")
   _check(Farm.pay(s)>0,"ordinary strategy avoids permanently dead work")
   avg[strategy]+=Farm.pay(s)
   scores.append(s.raw)
  if scores[1]>scores[0]:market_wins+=1
  if scores[0]>scores[1]:orders_win+=1
  if scores[2]>maxi(scores[0],scores[1]):mulch_wins+=1
  if scores[1]>=15:fallback_paid+=1
 _check(distinct.size()==200,"all 200 seasons vary in real weather/orders/prices")
 _check(market_wins>=5 and orders_win>=5,"market and orders each outperform on some actual seeds")
 _check(fallback_paid>=155,"disregarding orders is consistently a genuine option, not bankruptcy")
 var s:=Farm.create(42)
 Farm.turn(s,11)
 for i in 2:Farm.turn(s,21)
 Farm.turn(s,23)
 _check(s.beds[0].crop==1 and s.beds[0].mulch,"individual protected crop")
 Farm.turn(s,25)
 _check(s.beds[0].crop==0 and s.beds[0].tilled and not s.beds[0].mulch,"replace an ill-chosen sowing without reset")
 var used:int=s.energy
 Farm.turn(s,14)
 _check(s.beds[0].crop==4 and s.energy==used-1,"deliberate replacement permits a different cultivar")
 while not s.done:Farm.turn(s,Farm.NEXT_DAY)
 _check(Farm.pay(s)==0,"a season left idle has no artificial minimum wage")
 var source:=Farm.create(42)
 var plan:=Fixture.actions(source,0,3)
 for action:int in plan:Farm.turn(source,action)
 var wire:Dictionary=bytes_to_var(var_to_bytes(source))
 _check(wire==source and Farm.valid(wire) and wire.day==4,"mid-season round-trip retains forecast, beds, funds and stock")
 var next:=Fixture.actions(wire)
 for action:int in next:Farm.turn(wire,action)
 var end:=wire.duplicate(true)
 for action:int in [40,41,22,Farm.NEXT_DAY,30]:Farm.turn(wire,action)
 _check(wire==end,"done blocks late or duplicate sales and payments")
 print("Farm: ",checks," checks, ",failures," failures. Distinct/tested ",distinct.size(),"/200. Order beat market ",orders_win,"; market beat order ",market_wins,"; mulching mix beat both ",mulch_wins,". Market ≥$15 in ",fallback_paid,"/200. Average pay ",avg.map(func(total):return float(total)/200.))
 print("QA seed variant 42 actions: ",plan+next,", yield ",wire.harvested," and $",Farm.pay(wire))
 quit(1 if failures>0 else 0)
