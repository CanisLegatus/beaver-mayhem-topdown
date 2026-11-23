extends RefCounted

const CHANCE_PERCENT=3
const TRIGGER_HP=65
const SELF_HIT_HP=15
const WINDUP=.72
const DURATION=2.6
const THROW_INTERVAL=.27
const HEAL_INTERVAL=.25
const HEAL_PER_TICK=3

enum Phase { IDLE, WINDUP, BARRAGE, RECOVERY, SPENT }
var phase=Phase.IDLE
var time=0.0
var beat=0.0

func protected()->bool:return phase==Phase.BARRAGE

func tick(a,target,dt:float)->bool:
 if a.kind!="lumberjack":return false
 match phase:
  Phase.IDLE:
   if not is_instance_valid(target) or target.dead or a.hp>TRIGGER_HP:return false
   var id=a.strategic_id if a.strategic_id!="" else a.pursuit_id
   phase=Phase.WINDUP if posmod((id+":rage:"+str(a.game.world_seed)).hash(),100)<CHANCE_PERCENT else Phase.SPENT
   if phase==Phase.SPENT:return false
   if id=="":phase=Phase.IDLE;return false
   time=WINDUP
   a.windup=0
   a.charge_phase=0
   a.tactics.dash=0
   a.game.sound.play_sfx("charge")
  Phase.WINDUP:
   time-=dt
   if time<=0:
    a.hp=mini(a.hp,SELF_HIT_HP)
    phase=Phase.BARRAGE
    time=DURATION
    beat=0.0
    a.fire_anim=.23
    a.game.sound.play_sfx("hit")
  Phase.BARRAGE:
   time-=dt
   beat-=dt
   if time<=0:
    phase=Phase.RECOVERY
    beat=HEAL_INTERVAL
    a.cooldown=.4
    return false
   if beat<=0 and is_instance_valid(target) and not target.dead:
    beat=THROW_INTERVAL
    var offset:Vector2=target.position-a.position
    var g=a.game
    if offset.length()<560 and g.line_clear(a.position,target.position) and g.strategy.state.security.permits_hit(a.faction,a.position,a.operation_id,target,g.strategy.battle.home_zone(a)):
     a.aim=offset.normalized()
     var shot=g.launch(a.position+a.aim*27,a.aim,"axe",false,a.faction,a)
     if shot:shot.target_actor=target
     a.fire_anim=.17
  Phase.RECOVERY:
   beat-=dt
   if beat<=0:
    beat=HEAL_INTERVAL
    a.hp=mini(a.max_hp,a.hp+HEAL_PER_TICK)
    if a.hp>=a.max_hp:phase=Phase.SPENT
   return false
  Phase.SPENT:return false
 a.velocity=Vector2.ZERO
 a.state="RageWindup" if phase==Phase.WINDUP else "Rage"
 return true

func snapshot()->Dictionary:return {"phase":phase,"time":time,"beat":beat}
func restore(data:Dictionary):
 phase=data.get("phase",Phase.IDLE)
 time=data.get("time",0.0)
 beat=data.get("beat",0.0)
