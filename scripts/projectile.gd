extends Node2D
const Balance=preload("res://scripts/balance.gd")
var game
var direction = Vector2.RIGHT
var kind = "log"
var friendly = true
var reflected=false
var speed = 600.0
var age = 0.0
var spent = false
var phase = 0
var trail = []
var texture
var vfx_clock=0.0
const TURN_RATE = Balance.TURN_RATE
const HOMING_END = Balance.ROCKET_LOCK

func setup(g,pos,dir,type,is_friendly):
 game=g; position=pos; direction=dir.normalized(); kind=type; friendly=is_friendly
 speed=Balance.SPEEDS[kind]
 z_index=3800 if kind=="rocket" else 3000
 if kind=="rocket" and ResourceLoader.exists("res://assets/rocket.png"):texture=load("res://assets/rocket.png")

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
  vfx_clock-=dt
  if phase>0 and vfx_clock<=0:
   vfx_clock=.07;game.smoke(position-direction*23)
   game.burst(position-direction*22,Color("ffc56a"),2)
   game.atmosphere.flash(position,Color("ffac54"),.1,.7)
 var next=position+direction*speed*dt
 if game.fields.intercept(self,next):
  spent=true;queue_free();return
 var query=PhysicsRayQueryParameters2D.create(position,next,(2 if kind=="rocket" else 1 | (4 if friendly else 2)))
 var hit=game.get_world_2d().direct_space_state.intersect_ray(query)
 if hit:
  position=hit.position
  var collider=hit.collider
  if collider.has_meta("field_object"):collider=collider.get_meta("field_object")
  if friendly and kind=="log" and collider.has_method("receive_log"):
   if not collider.receive_log(self):return
  elif collider.has_method("damage"):
   var amount=Balance.LOG_DAMAGE if kind=="log" else Balance.ENEMIES[{"axe":"lumberjack","blueprint":"engineer","rocket":"musk"}[kind]].damage
   collider.damage(int(amount*(1.0+game.damage_level*.25)) if friendly else amount)
  spent=true
  if kind=="rocket":
   game.explode(position)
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
   if reflected:
    draw_line(Vector2(-32,0),Vector2(0,0),Color("83f1ff"),6)
    draw_arc(Vector2.ZERO,22,0,TAU,20,Color("83f1ff"),2)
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
    var length=28+sin(age*75)*9
    draw_circle(Vector2(-20,0),17,Color(1,.5,.2,.1))
    draw_colored_polygon(PackedVector2Array([Vector2(-17,-6),Vector2(-26-length,0),Vector2(-17,6)]),Color("ff8b3d"))
    draw_colored_polygon(PackedVector2Array([Vector2(-19,-3),Vector2(-21-length*.65,0),Vector2(-19,3)]),Color("fff2b0"))
   if texture:draw_texture_rect(texture,Rect2(-26,-10,52,20),false)
