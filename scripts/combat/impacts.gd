extends RefCounted
# Physical impulse lives independently from steering and attack animation.
var velocity=Vector2.ZERO
var pairs={}
var clock=0.0
func update(actor,dt):
 clock+=dt
 velocity=velocity.move_toward(Vector2.ZERO,dt*preload("res://scripts/strategy/war_balance.gd").IMPACT_DECELERATION)
 for key in pairs.keys():
  if pairs[key]<clock:pairs.erase(key)
 if velocity.length()<155:return
 for i in range(actor.get_slide_collision_count()):
  var other=actor.get_slide_collision(i).get_collider()
  if not is_instance_valid(other) or not other.has_method("receive_impulse") or other.get("dead")==true or other.get("kind")=="player" or other.get("impacts")==null:continue
  var key=other.get_instance_id()
  if pairs.has(key) or other.impacts.pairs.has(actor.get_instance_id()):continue
  var relative=(velocity-other.impacts.velocity).length()
  if relative<155:continue
  pairs[key]=clock+.65
  other.impacts.pairs[actor.get_instance_id()]=other.impacts.clock+.65
  var damage=clampi(int(relative*.022),4,15)
  other.receive_impulse(velocity*.58)
  other.damage(damage)
  actor.damage(maxi(2,damage/2))
  velocity*=.6
  actor.game.burst(actor.position,Color("f9dfae"),12)
  actor.game.sound.play_sfx("collision")
