extends RefCounted
## Physical site interactions own presentation; no clock ticks until the single
## successful lease transaction. The activity already owns the durable clock.
static func make(duration:float,cost:int)->Dictionary:
 return {"phase":"waiting","duration":maxf(0.,duration),"cost":maxi(0,cost)}

static func begin(shift:Dictionary,balance:Callable,change:Callable)->bool:
 if shift.get("phase")!="waiting" or not balance.is_valid() or not change.is_valid():return false
 var cost:=int(shift.cost)
 if int(balance.call())<cost or (cost>0 and not bool(change.call(-cost))):return false
 shift.phase="active"
 return true

static func finish(shift:Dictionary)->bool:
 if shift.get("phase")!="active":return false
 shift.phase="finished"
 return true
