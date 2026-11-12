extends Node2D
const Balance=preload("res://scripts/balance.gd")
var game
var direction = Vector2.RIGHT
var kind = "log"
var friendly = true
var speed = 600.0
var age = 0.0
var spent = false
var phase = 0
var trail = []
const TURN_RATE = Balance.TURN_RATE
const HOMING_END = Balance.ROCKET_LOCK

func setup(g,pos,dir,type,is_friendly):
 game=g; position=pos; direction=dir.normalized(); kind=type; friendly=is_friendly
 speed=Balance.SPEEDS[kind]
 z_index=350

func _physics_process(dt):
 if spent or game.mode!="playing": return
 age+=dt
 if age>5: queue_free(); return
 if kind=="rocket":
  var old_phase=phase
  phase=rocket_phase(age)
  if old_phase==0 and phase>0: game.sound.play_sfx("rocket_ignite")
  if old_phase<2 and phase==2: game.sound.play_sfx("rocket_flight")
  if phase>0: speed=move_toward(speed,Balance.ROCKET_SPEED,dt*Balance.ROCKET_ACCEL)
  if phase==2:
   var desired=(game.player.position-position).angle()
   direction=Vector2.from_angle(rotate_toward(direction.angle(),desired,TURN_RATE*dt))
  if phase>0 and Engine.get_physics_frames()%3==0: game.burst(position-direction*14,Color("e5a953"),1)
 var next=position+direction*speed*dt
 var query=PhysicsRayQueryParameters2D.create(position,next,(2 if kind=="rocket" else 1 | (4 if friendly else 2)))
 var hit=game.get_world_2d().direct_space_state.intersect_ray(query)
 if hit:
  spent=true
  position=hit.position
  if hit.collider.has_method("damage"): hit.collider.damage(Balance.LOG_DAMAGE if friendly else Balance.ENEMIES[{"axe":"lumberjack","blueprint":"engineer","rocket":"musk"}[kind]].damage)
  if kind=="rocket":
   game.burst(position,Color("ff9b50"),24)
   game.sound.play_sfx("explosion")
  else:
   game.burst(position,Color("bdae77"),6)
   game.sound.play_sfx("wood" if kind=="log" else "hit")
  queue_free()
  return
 position=next
 rotation=direction.angle()
 queue_redraw()

static func rocket_phase(t:float)->int:
 if t<Balance.ROCKET_IGNITE: return 0
 if t<Balance.ROCKET_GUIDE: return 1
 if t<HOMING_END: return 2
 return 3

func _draw():
 match kind:
  "log":
   draw_style_box(game.log_style,Rect2(-17,-6,34,12))
   draw_circle(Vector2(14,0),6,Color("e9c98b"))
   draw_arc(Vector2(14,0),3,0,TAU,12,Color("976739"),1)
   draw_line(Vector2(-12,-2),Vector2(7,-2),Color("dfb46e"),2)
  "axe":
   draw_set_transform(Vector2.ZERO,age*13)
   draw_line(Vector2(-13,0),Vector2(13,0),Color("bb8a58"),4)
   draw_colored_polygon(PackedVector2Array([Vector2(5,-3),Vector2(17,-13),Vector2(21,8),Vector2(5,4)]),Color("cfdfd9"))
  "blueprint":
   draw_set_transform(Vector2.ZERO,sin(age*15)*0.3)
   draw_rect(Rect2(-12,-9,24,18),Color("76d0df"))
   for i in range(3): draw_line(Vector2(-8,-5+i*4),Vector2(7,-5+i*4),Color("e0f8eb"),1)
   draw_rect(Rect2(-4,-4,8,9),Color("e0f8eb"),false,1)
  "rocket":
   if phase>0:
    draw_colored_polygon(PackedVector2Array([Vector2(-12,-5),Vector2(-30-randf()*14,0),Vector2(-12,5)]),Color("ffc66d"))
   draw_colored_polygon(PackedVector2Array([Vector2(18,0),Vector2(7,-6),Vector2(-12,-6),Vector2(-17,-11),Vector2(-16,11),Vector2(-12,6),Vector2(7,6)]),Color("e4e6dc"))
   draw_line(Vector2(-6,0),Vector2(5,0),Color("3b5b63"),3)
