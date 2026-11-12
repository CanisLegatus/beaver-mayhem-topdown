extends RefCounted
const B=preload("res://scripts/balance.gd")
var actor
var turret_clock=4.0
var drone_clock=6.0
var radio_clock=9.0
var orbital_clock=6.0
var shield_clock=12.0
var waves=0
var drone_type=0
var pattern=0
var channel=0.0
var pending=""
func setup(a):
 actor=a
 var offset=a.tactics.rng.randf_range(0,3)
 turret_clock+=offset;drone_clock+=offset;radio_clock+=offset
func update(dt)->bool:
 for prop in ["turret_clock","drone_clock","radio_clock","orbital_clock","shield_clock"]:set(prop,maxf(0,get(prop)-dt))
 if channel>0:
  channel-=dt;actor.state="Radio";actor.velocity=Vector2.ZERO
  if channel<=0:
   match pending:
    "convoy":
     var amount=actor.game.fields.convoy(actor)
     if amount>0:waves+=1
     radio_clock=B.REINFORCEMENT_COOLDOWN if amount>0 else 5.0
    "orbital":actor.game.fields.orbital(actor,pattern);pattern+=1;orbital_clock=B.ORBITAL_COOLDOWN
    "shield":actor.game.fields.spawn("shield",actor.position,actor);shield_clock=B.SHIELD_COOLDOWN
  return true
 if not actor.alerted or not actor.visible_target:return false
 var fields=actor.game.fields
 if actor.kind=="engineer":
  if turret_clock<=0:
   turret_clock=B.TURRET_COOLDOWN
   if fields.count("turret",actor)<B.TURRETS_PER_ENGINEER:
    var p=fields.free_position(actor.position,25)
    if p!=Vector2.ZERO and actor.game.line_clear(p,actor.last_seen):
     fields.spawn("turret",p,actor);actor.game.sound.play_sfx("deploy");actor.fire_anim=.3
  if drone_clock<=0:
   drone_clock=B.DRONE_COOLDOWN
   var type="guard" if drone_type%2==0 else "electric"
   drone_type+=1
   if fields.count("guard",actor)+fields.count("electric",actor)<2:
    fields.spawn(type,actor.position,actor);actor.game.sound.play_sfx("deploy")
 if actor.kind=="musk":
  if shield_clock<=0 and actor.hp<actor.max_hp*.7:pending="shield"
  elif radio_clock<=0 and waves<B.REINFORCEMENT_WAVES:pending="convoy"
  elif orbital_clock<=0:pending="orbital"
  else:return false
  channel=.8;actor.fire_anim=.8;actor.game.sound.play_sfx("radio");return true
 return false
