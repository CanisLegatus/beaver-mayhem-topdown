extends RefCounted
## Scripted ordinary actions only. This is a QA player, never used by the game.
const Farm=preload("res://scripts/jobs/farm_shift.gd")

static func _use(s:Dictionary,out:Array[int],index:int)->void:
 if (index==Farm.MARKET_TAB and s.market) or (index==Farm.FIELD_TAB and not s.market):return
 out.append(index);Farm.turn(s,index)

static func _crop(s:Dictionary,b:Dictionary,i:int,plan:int)->int:
 var best:=0
 var best_value:=-100
 var days:=Farm.DAYS-int(s.day)
 for crop in range(1,5):
  if Farm.GROW[crop]>days:continue
  var wet:=Farm._moisture_after(b,s.weather[int(s.day)-1])
  var condition:=-maxi(0,maxi(int(Farm.MIN_WET[crop])-wet,wet-int(Farm.MAX_WET[crop])))
  var value:=condition*3+int(Farm.YIELD[crop])*2+Farm.unit_price(s,crop)*2-int(Farm.GROW[crop])
  if plan==0:
   for j in 2:
    var o:Dictionary=s.orders[j]
    if o.crop==crop and Farm.pending(s,j) and s.day+Farm.GROW[crop]<=o.due:
     value+=10 if i<=1 and j==0 or i>1 and j==1 else 2
  elif plan==1:
   value+=4 if crop in [1,4] else 0
  else:
   value+=4 if crop in [2,3] else 0
   value+=3 if b.soil==2 and crop==3 else 0
  if value>best_value:
   best_value=value;best=crop
 return best

static func actions(state:Dictionary,plan:=0,through_day:=Farm.DAYS)->Array[int]:
 var s:=state.duplicate(true)
 var out:Array[int]=[]
 for _d in Farm.DAYS:
  if s.done or s.day>through_day:break
  _use(s,out,Farm.FIELD_TAB)
  for i in 4:
   if s.energy<=0:break
   if Farm.yield_now(s.beds[i])>0:
    _use(s,out,i);_use(s,out,22)
  for cycle in 2:
   for i in 4:
    if s.energy<=0:break
    var b:Dictionary=s.beds[i]
    if b.crop==0 or b.ripe>0 or s.day==Farm.DAYS:continue
    var wet:=Farm._moisture_after(b,s.weather[int(s.day)-1])
    if wet<int(Farm.MIN_WET[b.crop]) and s.water>0 and b.moisture<=5:
     _use(s,out,i);_use(s,out,21)
    elif wet>int(Farm.MAX_WET[b.crop]) and b.moisture>=4:
     _use(s,out,i);_use(s,out,24)
  for i in 4:
   var b:Dictionary=s.beds[i]
   if b.crop>0 or s.energy<=0:continue
   var crop:=_crop(s,b,i,plan)
   if crop<=0:continue
   _use(s,out,i)
   if not b.tilled:_use(s,out,20)
   if s.energy<=0:break
   _use(s,out,10+crop)
   var wet:=Farm._moisture_after(b,s.weather[int(s.day)-1])
   if s.energy>0 and wet<Farm.MIN_WET[crop] and s.water>0 and b.moisture<=5:_use(s,out,21)
   elif s.energy>0 and wet>Farm.MAX_WET[crop] and b.moisture>=4:_use(s,out,24)
   if plan==2 and s.energy>0 and s.day<5 and not b.mulch and s.weather[int(s.day)-1]!=2:_use(s,out,23)
  _use(s,out,Farm.MARKET_TAB)
  if plan!=1:
   for j in 2:
    if Farm.pending(s,j) and s.stock[s.orders[j].crop]>=s.orders[j].qty:_use(s,out,30+j)
  for crop in range(1,5):
   if s.stock[crop]==0:continue
   var wants:=false
   if plan!=1:
    for j in 2:wants=wants or (Farm.pending(s,j) and s.orders[j].crop==crop and s.day<s.orders[j].due)
   if not wants and (s.day==Farm.DAYS or Farm.unit_price(s,crop)>Farm.PRICES[crop]):_use(s,out,40+crop)
  _use(s,out,Farm.NEXT_DAY)
 return out
