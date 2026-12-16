extends RefCounted
## Shared record vitality; independent of street/room rendering and police.
const Balance=preload("res://scripts/balance.gd")
const FULL_HP:int=Balance.LOG_DAMAGE

static func hp(record:Dictionary)->int:
 if record.get("alive",true)==false:return 0
 var value:Variant=record.get("civilian_hp",FULL_HP)
 return clampi(value,0,FULL_HP) if value is int else FULL_HP

static func alive(record:Dictionary)->bool:return hp(record)>0

static func hit(record:Dictionary,amount:int)->Dictionary:
 var before:=hp(record)
 if before==0 or amount<=0:return {"accepted":false,"killed":false,"hp":before}
 var remaining:=maxi(0,before-amount)
 record["civilian_hp"]=remaining
 if remaining==0:record["alive"]=false
 return {"accepted":true,"killed":remaining==0,"hp":remaining}
