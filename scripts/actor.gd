extends CharacterBody2D
const Balance = preload("res://scripts/balance.gd")
var game
var kind = "player"
var hp = 75
var max_hp = 75
var aim = Vector2.DOWN
var cooldown = 0.0
var windup = 0.0
var attack_direction = Vector2.DOWN
var state = "Idle"
var flash = 0.0
var age = 0.0
var recoil = 0.0
var dead = false
var alerted = false
var patrol_origin = Vector2.ZERO
var visual: Sprite2D
var frames=[]
var fire_anim=0.0

func setup(owner_game, type: String, pos: Vector2):
 game = owner_game
 kind = type
 position = pos
 patrol_origin = pos
 if kind != "player": hp = Balance.ENEMIES[kind].hp
 max_hp = hp
 collision_layer = 2 if kind == "player" else 4
 collision_mask = 1 | 2 | 4
 var shape = CollisionShape2D.new()
 var circle = CircleShape2D.new()
 circle.radius = 15 if kind == "player" else 17
 shape.shape = circle
 add_child(shape)
 visual = Sprite2D.new()
 var path = "res://assets/" + kind + ".png"
 if ResourceLoader.exists(path):
  visual.texture = load(path)
  visual.scale = Vector2.ONE * (88.0 / visual.texture.get_width())
 for i in range(6):
  var frame_path="res://assets/"+kind+"_"+str(i)+".png"
  if ResourceLoader.exists(frame_path): frames.append(load(frame_path))
 if frames.size()==6:
  visual.texture=frames[0]
  visual.scale=Vector2.ONE*(96.0/visual.texture.get_width())
 add_child(visual)

func _physics_process(dt):
 if not game or game.mode != "playing" or dead: return
 age += dt
 cooldown = maxf(0,cooldown-dt)
 flash = maxf(0,flash-dt)
 recoil = move_toward(recoil,0,dt*10)
 fire_anim=maxf(0,fire_anim-dt)
 if kind == "player":
  velocity = game.move_input() * Balance.PLAYER_SPEED
  var input_aim = game.aim_input()
  if input_aim.length() > 0.15: aim = input_aim.normalized()
  if game.firing() and cooldown <= 0:
   game.launch(global_position + aim*27, aim, "log", true)
   cooldown = Balance.FIRE_INTERVAL
   recoil = 1.0
   fire_anim=0.14
   game.sound.play_sfx("shot")
 else:
  update_enemy(dt)
 move_and_slide()
 if visual:
  if frames.size()==6:
   var frame_index=0
   if velocity.length()>10: frame_index=1+int(age*9)%2
   if windup>0: frame_index=3
   if fire_anim>0: frame_index=4
   visual.texture=frames[frame_index]
  visual.rotation = aim.angle()-PI/2
  var bob = sin(age*15)*0.05 if velocity.length()>10 else sin(age*3)*0.018
  var size = 96.0 / visual.texture.get_width() if visual.texture else 1.0
  visual.scale = Vector2(size*(1+bob),size*(1-bob-recoil*0.1))
  visual.position = -aim * recoil*5
  visual.modulate = Color(3,1.2,1.0) if flash>0 else Color.WHITE
 z_index = int(position.y/10)+20
 queue_redraw()

func update_enemy(dt):
 if flash>0:
  state="Hit"; velocity=Vector2.ZERO; return
 var delta = game.player.position-position
 var distance = delta.length()
 var cfg = Balance.ENEMIES[kind]
 if not alerted and distance < 500 and game.line_clear(position,game.player.position): alerted = true; state="Alert"
 if not alerted:
  state="Patrol"
  var target = patrol_origin+Vector2(sin(age*0.45)*35,cos(age*0.45)*24)
  velocity = (target-position).limit_length(25)
  return
 aim = delta.normalized()
 if windup > 0:
  velocity = Vector2.ZERO
  windup -= dt
  state = "Attack"
  if windup <= 0:
   fire_anim=0.18
   recoil=0.5
   if kind == "lumberjack" and distance<57:
    game.player.damage(cfg.damage)
    game.burst(position+aim*25,Color.ORANGE,8)
   else:
    var projectile = {"lumberjack":"axe","engineer":"blueprint","musk":"rocket"}[kind]
    var direction = Vector2(-aim.y,aim.x) if kind=="musk" else attack_direction
    game.launch(position+direction*30,direction,projectile,false)
   cooldown=cfg.cooldown
   state="Recover"
  return
 if distance < cfg.range and cooldown<=0 and game.line_clear(position,game.player.position):
  windup=cfg.windup
  attack_direction=aim
  velocity=Vector2.ZERO
  state="Attack"
  game.sound.play_sfx("windup")
  return
 var desired = Vector2.ZERO
 if distance>cfg.range*0.76: desired=aim
 elif kind!="lumberjack" and distance<cfg.range*0.48: desired=-aim
 elif kind=="lumberjack": desired=aim
 state="Chase" if desired.length()>0 else "Recover"
 velocity=game.navigate(position,desired)*cfg.speed

func damage(amount):
 if dead: return
 hp=maxi(0,hp-amount)
 if kind=="player": game.update_hud()
 flash=0.13
 game.burst(position,Color("e7ae62"),10)
 game.sound.play_sfx("hit")
 if hp==0:
  dead=true
  game.sound.play_sfx("death")
  state="Dead"
  collision_layer=0
  collision_mask=0
  game.actor_died(self)
  if frames.size()==6: visual.texture=frames[5]
  if kind!="player":
   var tween=create_tween()
   tween.tween_property(visual,"rotation",visual.rotation+0.1,0.2)
   tween.parallel().tween_property(visual,"modulate",Color(0.35,0.28,0.26,0.55),0.25)
   tween.tween_interval(2.0)
   tween.tween_callback(queue_free)

func _draw():
 if dead: return
 draw_ellipse_shadow()
 if kind=="player":
  draw_line(aim*22,aim*38,Color("f8d67a"),3)
 elif windup>0:
  draw_arc(Vector2.ZERO,29,0,TAU,28,Color("ff735b"),3)
  draw_line(Vector2.ZERO,attack_direction*48,Color(1,0.3,0.2,0.5),3)
 if hp<max_hp:
  draw_rect(Rect2(-22,-47,44,4),Color("17272b"))
  draw_rect(Rect2(-22,-47,44*float(hp)/max_hp,4),Color("e5ae64"))

func draw_ellipse_shadow():
 draw_set_transform(Vector2(0,8),0,Vector2(1,0.5))
 draw_circle(Vector2.ZERO,23,Color(0,0,0,0.3))
 draw_set_transform(Vector2.ZERO)
