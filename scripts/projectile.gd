extends Node2D
const Balance=preload("res://scripts/balance.gd")
var game
var faction=""
var target_actor
const Contact=preload("res://scripts/combat/contact.gd")
var source_rid=RID()
var source_actor: WeakRef
var source_position:Vector2
var operation_id=""
var source_home=""
var room_adapter:WeakRef
var world_per_unit:=1.0
var direction = Vector2.RIGHT
var kind = "log"
var friendly = true
var reflected=false:
 set(value):
  if reflected==value:return
  reflected=value
  queue_redraw()
var draw_debug=false
var speed = 600.0
var max_distance=INF
var travelled=0.0
var damage_override=0
var age = 0.0
var spent = false
var phase = 0
var trail = []
var texture
var vfx_clock=0.0
const TURN_RATE = Balance.TURN_RATE
const HOMING_END = Balance.ROCKET_LOCK

func setup(g,pos,dir,type,is_friendly):
 game=g; faction="player" if is_friendly else "";position=pos; direction=dir.normalized(); kind=type; friendly=is_friendly
 source_position=pos
 speed=Balance.SPEEDS[kind]
 if kind=="mist":process_physics_priority=1
 if not friendly and kind!="rocket":
  max_distance=(g.get_viewport_rect().size/g.camera.zoom).length()+96.0 if is_instance_valid(g.camera) else 1200.0
 z_index=3800 if kind=="rocket" else 3000
 var image="rocket" if kind=="rocket" else "projectile_"+kind
 texture=game.assets.get_texture(image)

func set_room_context(adapter:RefCounted,scale_:float)->void:
 room_adapter=weakref(adapter);world_per_unit=maxf(.01,scale_)
 # The same art and effective size in both scene coordinate systems.
 scale=Vector2.ONE/world_per_unit

func _physics_process(dt):
 var timings=game.perf_timings
 var started=Time.get_ticks_usec() if timings else 0
 _projectile_step(dt)
 if timings:timings.record("projectile",started)

func _projectile_step(dt):
 if spent or is_queued_for_deletion():return
 var local_context=room_adapter.get_ref() if room_adapter!=null else null
 if room_adapter==null:
  if not game.simulating() or get_parent()!=game.shots:return
 elif local_context==null or not local_context.projectile_active(self):return
 age+=dt
 if age>5: queue_free(); return
 if kind=="rocket":
  var old_phase=phase
  phase=rocket_phase(age)
  if old_phase==0 and phase>0: game.sound.play_sfx("rocket_ignite")
  if old_phase<2 and phase==2: game.sound.play_sfx("rocket_flight")
  if phase>0: speed=move_toward(speed,Balance.ROCKET_SPEED,dt*Balance.ROCKET_ACCEL)
  if phase==2:
   var homing=target_actor if is_instance_valid(target_actor) and not target_actor.dead else game.player
   var desired=(homing.position-position).angle()
   direction=Vector2.from_angle(rotate_toward(direction.angle(),desired,TURN_RATE*dt))
  vfx_clock-=dt
  if phase>0 and vfx_clock<=0:
   vfx_clock=.07;game.smoke(position-direction*23)
   game.burst(position-direction*22,Color("ffc56a"),2)
   game.atmosphere.flash(position,Color("ffac54"),.1,.7)
 var step=minf(speed*dt,maxf(0,max_distance-travelled))
 var next=position+direction*step/world_per_unit
 travelled+=step
 var leaves_view=false
 if friendly:
  # Compare in logical viewport coordinates. get_viewport_transform() also
  # includes the embedder/stretch transform, unlike get_viewport_rect().
  # Mixing those spaces can delete a newly spawned log before its first draw.
  var canvas=get_canvas_transform()
  var view=game.get_viewport_rect()
  var start=canvas*global_position
  if not view.has_point(start):
   spent=true;queue_free();return
  var finish=canvas*(get_parent().to_global(next))
  if not view.has_point(finish):
   var delta=finish-start
   var fraction=1.0
   for axis in range(2):
    if delta[axis]>0:fraction=minf(fraction,(view.end[axis]-start[axis])/delta[axis])
    elif delta[axis]<0:fraction=minf(fraction,(view.position[axis]-start[axis])/delta[axis])
   next=position.lerp(next,fraction)
   leaves_view=true
 if local_context!=null:
  var local_hit:Dictionary=local_context.projectile_ray(self,position,next)
  if not local_hit.is_empty():
   position=local_hit.position
   var victim=local_hit.get("collider")
   if is_instance_valid(victim):
    var amount:int=damage_override if damage_override>0 else Balance.SHOT_DAMAGE[kind]
    if not friendly and game.strategy.state.factions.has(faction):amount=int(amount*(1+.12*game.strategy.state.factions[faction].tech))
    if _contact_damage(victim,amount)<0:return
   local_context.projectile_impact(self,local_hit)
   spent=true;queue_free();return
  _flight_end(next,leaves_view)
  return
 var mask=1 | (4 if friendly else 2)
 if faction!="" and is_instance_valid(game.strategy):mask=7
 var skip=source_rid
 if not skip.is_valid() and faction=="player":skip=game.player.get_rid()
 var hit=Contact.ray(game,position,next,mask,skip)
 var contact:Vector2=hit.get("position",next)
 if game.fields.intercept(self,contact):
  spent=true;queue_free();return
 if friendly:game.pursuit.near_miss(position,contact)
 if hit:
  position=hit.position
  var collider=hit.collider
  if collider.has_meta("civilian"):collider=collider.get_meta("civilian")
  if collider.has_meta("field_object"):collider=collider.get_meta("field_object")
  if faction!="" and is_instance_valid(game.strategy):
   var security=game.strategy.state.security
   var opponent=security.target_faction(collider)
   var protected_contact=not security.permits_hit(faction,source_position,operation_id,collider,source_home)
   var friendly_contact=opponent!="" and faction!="player" and not game.strategy.state.hostile(faction,opponent) and collider!=target_actor
   if opponent=="player" and security.hostile_faction(faction):friendly_contact=false
   var bystander=target_actor==game.player and collider!=game.player and collider in game.combatants
   if protected_contact or friendly_contact or bystander:
    game.impact(position);spent=true;queue_free();return
  var amount=damage_override if damage_override>0 else Balance.SHOT_DAMAGE[kind]
  if not friendly and Balance.ENEMIES.has(collider.get("kind")):
   if damage_override==0:amount=Balance.TROOP_SHOT_DAMAGE.get(kind,amount)
   elif kind=="blueprint" and damage_override==Balance.BLUEPRINT_FAN_DAMAGE:amount=Balance.TROOP_BLUEPRINT_FAN
  if not friendly and is_instance_valid(game.strategy) and game.strategy.state.factions.has(faction):amount=int(amount*(1+.12*game.strategy.state.factions[faction].tech))
  var damage_result:=_contact_damage(collider,amount)
  if damage_result==0:
   game.impact(position);spent=true;queue_free();return
  if damage_result<0:return
  spent=true
  if kind=="rocket":
   game.explode(position)
   game.sound.play_sfx("explosion")
  else:
   game.impact(position)
   game.burst(position,Color("bdae77"),6)
   game.sound.play_sfx("wood" if kind=="log" else "hit",position)
  queue_free()
  return
 _flight_end(next,leaves_view)

# Same original health, dodge immunity, reflection/shield and damage path.
# -1 resumes a reflected shot, 0 stops an immune hit, 1 handled normally.
func _contact_damage(collider,amount:int)->int:
 if collider.has_method("can_take_hit") and not collider.can_take_hit(amount):return 0
 if collider.has_method("record_attacker"):collider.record_attacker(faction)
 if friendly and kind=="log" and collider.has_method("receive_log"):
  if not collider.receive_log(self):return -1
 elif collider.has_method("damage"):
  collider.damage(int(amount*(1.0+game.damage_level*.25)) if friendly else amount)
  if kind=="mist" and collider.get("status")!=null and not collider.dead:
   collider.status.apply_blind()
   if collider==game.player:game.sound.play_sfx("blind")
 return 1

func _flight_end(next:Vector2,leaves_view:bool)->void:
 position=next
 if travelled>=max_distance:
  spent=true;queue_free();return
 if leaves_view:
  spent=true;queue_free();return
 rotation=direction.angle()
 update_flight_draw()

func update_flight_draw():
 # CanvasItem keeps its draw commands when the node only moves or turns.
 # Rebuild them for animated art, or to add/remove the diagnostic overlay.
 var debug:bool=game.debug_hitboxes
 if debug!=draw_debug or kind=="axe" or kind=="blueprint" or (kind=="rocket" and phase>0):
  queue_redraw()
 draw_debug=debug

static func rocket_phase(t:float)->int:
 if t<Balance.ROCKET_IGNITE: return 0
 if t<Balance.ROCKET_GUIDE: return 1
 if t<HOMING_END: return 2
 return 3

func _draw():
 if game.debug_hitboxes:draw_line(-Vector2.RIGHT*maxf(6,speed/60.0),Vector2(7,0),Color("fb8ccd"),2,true)
 match kind:
  "mist":
   if texture:draw_texture_rect(texture,Rect2(-28,-28,56,56),false)
  "log":
   if reflected:
    draw_line(Vector2(-32,0),Vector2(0,0),Color("83f1ff"),6)
    draw_arc(Vector2.ZERO,22,0,TAU,20,Color("83f1ff"),2)
   if texture:draw_texture_rect(texture,Rect2(-25,-25,50,50),false)
  "axe":
   draw_set_transform(Vector2.ZERO,age*13)
   if texture:draw_texture_rect(texture,Rect2(-26,-26,52,52),false)
  "blueprint":
   draw_set_transform(Vector2.ZERO,sin(age*15)*.3)
   if texture:draw_texture_rect(texture,Rect2(-23,-23,46,46),false)
  "rocket":
   if phase>0:
    var jet=game.assets.get_texture("fx_jet")
    var length=64+sin(age*75)*7
    if jet:draw_texture_rect(jet,Rect2(-20-length,-length/2,length,length),false)
   if texture:draw_texture_rect(texture,Rect2(-26,-10,52,20),false)
