extends RefCounted
# Locomotion circles remain on their original physics layers. Projectile
# queries use the visible torso hurtboxes while retaining world/vehicle blockers.
const PLAYER_HURT=32
const ENEMY_HURT=64
const RADII={"player":23.0,"beaver":23.0,"lumberjack":26.0,"engineer":22.0,"musk":24.0,"elder":45.0,"raskolnikov":43.0,"outcast":20.0,"outcast_leader":29.0}
const MELEE_REACH=54.0
const MELEE_ANGLE=1.0

static func ray(game,from:Vector2,to:Vector2,mask:int,skip:RID=RID())->Dictionary:
 if from.is_equal_approx(to):return {}
 var hurts=(PLAYER_HURT if mask&2 else 0)|(ENEMY_HURT if mask&4 else 0)
 var excluded:Array[RID]=[]
 if skip.is_valid():excluded.append(skip)
 var query=PhysicsRayQueryParameters2D.create(from,to,mask|hurts,excluded)
 query.collide_with_areas=true
 query.hit_from_inside=true
 var space=game.physics_space()
 while true:
  var hit=space.intersect_ray(query)
  if hit.is_empty():return hit
  var collider=hit.collider
  if collider.has_meta("hurt_owner"):
   var actor=collider.get_meta("hurt_owner")
   if is_instance_valid(actor) and actor.get_rid()!=skip and actor.targetable():
    hit.collider=actor
    return hit
  elif collider.has_meta("civilian"):
   var resident=collider.get_meta("civilian")
   if is_instance_valid(resident) and (not resident.has_method("targetable") or resident.targetable()):return hit
  elif not collider.has_method("targetable"):return hit
  excluded.append(hit.rid)
  query.exclude=excluded
 return {}

static func clear(game,from:Vector2,to:Vector2)->bool:
 if from.is_equal_approx(to):return true
 return game.line_clear(from,to,true)

static func in_arc(origin:Vector2,forward:Vector2,point:Vector2,radius:float,angle:float)->bool:
 var offset=point-origin
 return offset.length_squared()<=radius*radius and (offset.is_zero_approx() or forward.dot(offset.normalized())>=cos(angle))

static func melee(actor,victim,amount:int,reach=MELEE_REACH,angle=MELEE_ANGLE)->bool:
 if not is_instance_valid(victim) or victim.dead:return false
 if not in_arc(actor.position,actor.attack_direction,victim.position,reach,angle):return false
 var g=actor.game
 if not clear(g,actor.position,victim.position):return false
 if not g.strategy.state.security.permits_hit(actor.faction,actor.position,actor.operation_id,victim,g.strategy.battle.home_zone(actor)):return false
 return apply(actor,victim,amount)

static func apply(source,victim,amount:int)->bool:
 if victim.has_method("can_take_hit") and not victim.can_take_hit(amount):return false
 if victim.has_method("record_attacker"):victim.record_attacker(source.faction)
 victim.damage(amount)
 return true
