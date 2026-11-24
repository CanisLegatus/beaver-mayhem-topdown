extends RefCounted

const MAX_STAMINA=100.0
const CAPACITY=25.0
const ACCELERATION=1750.0
const BRAKING=2100.0
const TURN_ACCELERATION=1380.0
const DODGE_DISTANCE=132.0
const DODGE_DURATION=.24
const DODGE_COOLDOWN=.55
const DODGE_COST=MAX_STAMINA
const DODGE_INVULNERABILITY=.145
const REGEN_DELAY=.65
const LIGHT_RECHARGE=19.0
const HEAVY_RECHARGE=29.0

var carried_weight=0.0
var capacity_multiplier=1.0
var fatigue=0.0
var stamina=MAX_STAMINA
var regen_delay=0.0
var cooldown=0.0
var dodge_left=0.0
var invulnerable=0.0
var dodge_velocity=Vector2.ZERO
var velocity=Vector2.ZERO
var last_direction=Vector2.DOWN

func load_ratio()->float:
 return clampf(carried_weight/maxf(1.0,CAPACITY*capacity_multiplier),0,2.5)

func burden()->float:
 return clampf((load_ratio()-.55)/1.45,0,1)

func recharge_time()->float:
 return lerpf(LIGHT_RECHARGE,HEAVY_RECHARGE,.6*burden()+.4*fatigue)

func spend(amount:float)->bool:
 if amount<0 or stamina<amount:return false
 stamina-=amount
 regen_delay=REGEN_DELAY
 return true

func ready_to_dodge()->bool:
 return dodge_left<=0 and cooldown<=0 and stamina>=DODGE_COST

func dodge(input:Vector2)->bool:
 if not ready_to_dodge() or not spend(DODGE_COST):return false
 var direction=input.normalized() if input.length_squared()>.01 else last_direction
 var speed=DODGE_DISTANCE/DODGE_DURATION*(1.0-.19*burden()-.12*fatigue)
 dodge_velocity=(direction*speed+velocity.slide(direction)*.12).limit_length(speed)
 last_direction=direction
 dodge_left=DODGE_DURATION
 invulnerable=DODGE_INVULNERABILITY
 cooldown=DODGE_DURATION+DODGE_COOLDOWN
 return true

func advance(input:Vector2,speed:float,dt:float)->Vector2:
 cooldown=maxf(0,cooldown-dt)
 invulnerable=maxf(0,invulnerable-dt)
 regen_delay=maxf(0,regen_delay-dt)
 var heavy=burden()
 if input.length_squared()>.01 and heavy>0 and velocity.length()>20:
  fatigue=move_toward(fatigue,heavy,dt/22.0)
 else:
  fatigue=move_toward(fatigue,0,dt/(8.0 if input.length_squared()<=.01 else 18.0))
 if regen_delay<=0 and dodge_left<=0:
  stamina=minf(MAX_STAMINA,stamina+dt*MAX_STAMINA/(recharge_time()-REGEN_DELAY))
 if dodge_left>0:
  var slice=minf(dt,dodge_left)
  dodge_left-=slice
  velocity=dodge_velocity.limit_length(speed)*.82
  return dodge_velocity*(slice/dt)
 var wanted=input*speed*(1.0-.24*heavy-.25*fatigue)
 if input.length_squared()>.01:last_direction=input.normalized()
 var rate=BRAKING if wanted==Vector2.ZERO else TURN_ACCELERATION if velocity.dot(wanted)<0 else ACCELERATION
 velocity=velocity.move_toward(wanted,dt*rate*(1.0-.24*heavy-.25*fatigue))
 return velocity

func stop_dodge():
 dodge_left=0.0
 invulnerable=0.0
 velocity=Vector2.ZERO

func snapshot()->Dictionary:
 return {"weight":carried_weight,"capacity":capacity_multiplier,"fatigue":fatigue,"stamina":stamina,"recovery":regen_delay,"cooldown":cooldown,"direction":last_direction}

func restore(data:Dictionary):
 carried_weight=maxf(0,data.get("weight",0.0))
 capacity_multiplier=maxf(.1,data.get("capacity",1.0))
 fatigue=clampf(data.get("fatigue",0.0),0,1)
 stamina=clampf(data.get("stamina",MAX_STAMINA),0,MAX_STAMINA)
 regen_delay=maxf(0,data.get("recovery",0.0))
 cooldown=maxf(0,data.get("cooldown",0.0))
 last_direction=data.get("direction",Vector2.DOWN)
