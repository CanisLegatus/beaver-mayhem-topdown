extends RefCounted

const DURATION:=7200.0
const SPENT_SPEED:=0.76
const SPENT_FIRE_CYCLE:=1.40
var expires_at:=0.0
var last_wall:=0.0

func now()->float:
 # App shutdown/background and any world pause do not pause real time.
 last_wall=maxf(last_wall,Time.get_unix_time_from_system())
 return last_wall

func refill()->void:
 expires_at=now()+DURATION

func remaining(at:float=-1.0)->float:
 return clampf(expires_at-(now() if at<0.0 else at),0.0,DURATION)

func fraction()->float:
 return remaining()/DURATION

func exhausted()->bool:
 return remaining()<=0.0

func restore(value:Variant)->void:
 var wall:=now()
 if value is float or value is int:
  var stamp:=float(value)
  if is_finite(stamp):
   expires_at=clampf(stamp,0.0,wall+DURATION);return
 refill()
