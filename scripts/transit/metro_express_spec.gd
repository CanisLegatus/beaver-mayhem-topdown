extends RefCounted

const GENERATION:=10
const WORLD_UNITS_PER_METRE:=18.0
const TOP_SPEED_MPS:=32.0
const SERVICE_ACCEL_MPS2:=1.15
const LOCAL_SCENE_METRES:=480.0
const MIN_EXPRESS_WORLD_UNITS:=9000.0

static func is_express(row:Dictionary)->bool:
 return row.get("service_class","")=="express"

static func leg(from_id:String,to_id:String,line_id:String,world_length:float)->Dictionary:
 var metres:=world_length/WORLD_UNITS_PER_METRE
 # x=L/2*(1-cos(pi*t/T)): speed and acceleration bounds for the same
 # physical geometry, time and progress shown to the passenger.
 var speed_limit:=PI*metres/(2.*TOP_SPEED_MPS)
 var acceleration_limit:=PI*sqrt(metres/(2.*SERVICE_ACCEL_MPS2))
 var seconds:=maxf(1.,maxf(speed_limit,acceleration_limit))
 return {"from":from_id,"to":to_id,"line":line_id,"world_units":world_length,
  "scene_metres":metres,"seconds":seconds,"peak_mps":PI*metres/(2.*seconds),
  "peak_accel_mps2":PI*PI*metres/(2.*seconds*seconds)}
