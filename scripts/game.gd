extends Node2D
const Actor=preload("res://scripts/actor.gd")
const Projectile=preload("res://scripts/projectile.gd")
const Level=preload("res://scripts/level.gd")
const Audio=preload("res://scripts/audio.gd")
var mode="menu"
var player
var level
var world:Node2D
var shots:Node2D
var camera:Camera2D
var sound
var ui:CanvasLayer
var hud:Control
var panel:Control
var hp_label:Label
var money_label:Label
var progress_label:Label
var objective_label:Label
var kills=0
var total=17
var money=0
var elapsed=0.0
var particles=[]
var coins=[]
var touch_move=-1
var touch_aim=-1
var move_origin=Vector2.ZERO
var aim_origin=Vector2.ZERO
var move_vector=Vector2.ZERO
var aim_vector=Vector2.ZERO
var mouse_aim=false
var effects:Node2D
var rain_clock=0.0
var log_style:StyleBoxFlat
var puddle_style:StyleBoxFlat
var nav:AStarGrid2D
var shot_clock=0.0
var preview=false

func _ready():
 randomize()
 log_style=style(Color("9a633c"),4)
 puddle_style=style(Color(0.14,0.3,0.32,0.5),12)
 sound=Audio.new(); add_child(sound)
 build_ui()
 start_level()
 if "--preview" in OS.get_cmdline_user_args():
  mode="playing"; panel.hide(); player.position=Vector2(540,1450); preview=true
 else: show_screen("menu")

func style(color:Color,radius:int)->StyleBoxFlat:
 var s=StyleBoxFlat.new()
 s.bg_color=color
 s.set_corner_radius_all(radius)
 return s

func start_level():
 if world:
  remove_child(world); world.queue_free()
 particles.clear(); coins.clear()
 touch_move=-1; touch_aim=-1; move_vector=Vector2.ZERO; aim_vector=Vector2.ZERO
 kills=0; money=0; elapsed=0
 world=Node2D.new(); add_child(world)
 level=Level.new(); world.add_child(level); level.setup(self)
 nav=AStarGrid2D.new()
 nav.region=Rect2i(0,0,36,83); nav.cell_size=Vector2(30,30); nav.offset=Vector2(15,15)
 nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
 nav.update()
 for y in range(83):
  for x in range(36): nav.set_point_solid(Vector2i(x,y),level.blocked(Vector2(x*30+15,y*30+15),22))
 shots=Node2D.new(); world.add_child(shots)
 player=Actor.new(); player.setup(self,"player",Vector2(540,2300)); world.add_child(player)
 camera=Camera2D.new(); camera.position_smoothing_enabled=true; camera.position_smoothing_speed=8
 camera.limit_left=0; camera.limit_right=1080; camera.limit_top=0; camera.limit_bottom=2480
 player.add_child(camera)
 camera.zoom=Vector2(0.9,0.9)
 var placements={
  "lumberjack":[Vector2(440,2070),Vector2(680,1980),Vector2(400,1790),Vector2(735,1660),Vector2(430,1510),Vector2(680,1420),Vector2(360,680),Vector2(735,590),Vector2(560,260)],
  "engineer":[Vector2(340,1180),Vector2(735,1010),Vector2(520,910),Vector2(700,440),Vector2(350,420),Vector2(550,650)],
  "musk":[Vector2(560,380),Vector2(720,180)]}
 for kind in placements:
  for p in placements[kind]:
   var enemy=Actor.new(); enemy.setup(self,kind,p); world.add_child(enemy)
 effects=Node2D.new(); effects.z_index=500; world.add_child(effects)
 effects.draw.connect(draw_effects)
 mode="playing"
 update_hud()

func move_input()->Vector2:
 var key=Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
 return move_vector if touch_move>=0 else key.limit_length()
func aim_input()->Vector2:
 if touch_aim>=0: return aim_vector
 if mouse_aim: return player.get_global_mouse_position()-player.global_position
 return player.aim
func firing()->bool:
 return (touch_aim>=0 and aim_vector.length()>0.2) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func _notification(what):
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT and mode=="playing" and is_instance_valid(panel):
  show_screen("paused")
 if what==NOTIFICATION_WM_GO_BACK_REQUEST and mode=="playing": show_screen("paused")

func _input(event):
 if event is InputEventMouseMotion: mouse_aim=true
 if event is InputEventKey and event.pressed:
  if event.keycode==KEY_ESCAPE:
   if mode=="playing": show_screen("paused")
   elif mode=="paused": resume()
  if event.keycode==KEY_R and mode in ["dead","victory"]: restart()
 if mode!="playing": return
 if event is InputEventScreenTouch:
  var p=event.position
  if event.pressed and p.y>430:
   if p.x<270 and touch_move<0:
    touch_move=event.index; move_origin=p; move_vector=Vector2.ZERO
   elif p.x>=270 and touch_aim<0:
    touch_aim=event.index; aim_origin=p; aim_vector=Vector2.ZERO
  elif not event.pressed:
   if event.index==touch_move: touch_move=-1; move_vector=Vector2.ZERO
   if event.index==touch_aim: touch_aim=-1; aim_vector=Vector2.ZERO
 if event is InputEventScreenDrag:
  if event.index==touch_move: move_vector=((event.position-move_origin)/55).limit_length()
  if event.index==touch_aim: aim_vector=((event.position-aim_origin)/55).limit_length()

func _process(dt):
 rain_clock+=dt
 if mode=="playing":
  elapsed+=dt
  shot_clock+=dt
  if move_input().length()>0.2 and shot_clock>0.28:
   sound.play_sfx("step"); shot_clock=0
  for i in range(coins.size()-1,-1,-1):
   if player.position.distance_to(coins[i])<30:
    coins.remove_at(i); money+=5; sound.play_sfx("coin"); update_hud()
  if kills==total and player.position.y<155 and absf(player.position.x-540)<125: show_screen("victory"); sound.play_sfx("victory")
  objective_label.text="EXIT OPEN · REACH THE NORTH GATE" if kills==total else ("01 / LOADING YARD" if player.position.y>1600 else "02 / TIMBER WORKS" if player.position.y>820 else "03 / EXECUTIVE CLEARANCE")
 for i in range(particles.size()-1,-1,-1):
  particles[i].life-=dt
  particles[i].p+=particles[i].v*dt
  if particles[i].life<=0: particles.remove_at(i)
 if effects: effects.queue_redraw()
 hud.queue_redraw()

func launch(pos,dir,kind,friendly):
 var p=Projectile.new(); p.setup(self,pos,dir,kind,friendly); shots.add_child(p)
 if not friendly and kind!="rocket": sound.play_sfx(kind)
func burst(pos,color,count):
 for i in range(count): particles.append({"p":pos,"v":Vector2.from_angle(randf()*TAU)*randf_range(25,130),"life":randf_range(0.15,0.48),"c":color})
func actor_died(actor):
 if actor==player: show_screen("dead")
 else:
  kills+=1
  coins.append(actor.position)
  update_hud()
func line_clear(a:Vector2,b:Vector2)->bool:
 return get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(a,b,1)).is_empty()
func navigate(pos:Vector2,desired:Vector2)->Vector2:
 if desired.length()<0.01: return Vector2.ZERO
 if not level.blocked(pos+desired*55,22): return desired
 var source=Vector2i(clampi(int(pos.x/30),0,35),clampi(int(pos.y/30),0,82))
 var target=Vector2i(clampi(int(player.position.x/30),0,35),clampi(int(player.position.y/30),0,82))
 if nav.is_point_solid(source) or nav.is_point_solid(target): return desired.rotated(PI/2)
 var path=nav.get_point_path(source,target)
 if path.size()>1: return (path[1]-pos).normalized()
 return Vector2.ZERO

func draw_effects():
 for c in coins:
  effects.draw_circle(c+Vector2(0,sin(rain_clock*4+c.x)*2),7,Color("eabc62"))
  effects.draw_circle(c,4,Color("8b602d"),false,1)
 for p in particles: effects.draw_line(p.p,p.p-p.v*0.025,p.c,2)
 var center=player.position
 for i in range(85):
  var x=fposmod(i*79.3+rain_clock*85,780)-390
  var y=fposmod(i*147.7+rain_clock*600,1250)-625
  var p=center+Vector2(x,y)
  effects.draw_line(p,p+Vector2(-4,15),Color(0.57,0.78,0.8,0.16),1)

func build_ui():
 ui=CanvasLayer.new(); add_child(ui)
 hud=Control.new(); hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); hud.mouse_filter=Control.MOUSE_FILTER_IGNORE; ui.add_child(hud)
 hud.draw.connect(draw_hud)
 var top=Panel.new(); top.position=Vector2(16,16); top.size=Vector2(508,87); top.add_theme_stylebox_override("panel",style(Color(0.025,0.065,0.075,0.94),12)); top.mouse_filter=Control.MOUSE_FILTER_IGNORE; hud.add_child(top)
 hp_label=label_at(hud,"",Vector2(31,25),25,Color("f1ce88"))
 money_label=label_at(hud,"",Vector2(206,29),19,Color("f1ce88"))
 progress_label=label_at(hud,"",Vector2(31,65),15,Color("a6c1bc"))
 objective_label=label_at(hud,"",Vector2(28,118),15,Color("b0d6c9"))
 button(hud,"Ⅱ",Vector2(461,29),Vector2(47,51),func(): show_screen("paused"))
 panel=Control.new(); panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui.add_child(panel)

func label_at(parent,text,pos,size,color)->Label:
 var l=Label.new(); l.text=text; l.position=pos; l.add_theme_font_size_override("font_size",size); l.add_theme_color_override("font_color",color); parent.add_child(l); return l
func button(parent,text,pos,size,action):
 var b=Button.new(); b.text=text; b.position=pos; b.size=size
 b.add_theme_font_size_override("font_size",20)
 b.add_theme_color_override("font_color",Color("152b2d"))
 b.add_theme_stylebox_override("normal",style(Color("edc17a"),8))
 b.add_theme_stylebox_override("hover",style(Color("ffe0a1"),8))
 b.add_theme_stylebox_override("pressed",style(Color("a6c9b3"),8))
 b.pressed.connect(action); parent.add_child(b); return b

func show_screen(next_mode):
 mode=next_mode
 move_vector=Vector2.ZERO; aim_vector=Vector2.ZERO; touch_move=-1; touch_aim=-1
 for c in panel.get_children(): panel.remove_child(c); c.queue_free()
 panel.show()
 var bg=ColorRect.new(); bg.color=Color(0.02,0.045,0.055,0.94); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); panel.add_child(bg)
 label_at(panel,"A WOODLAND REVENGE STORY",Vector2(47,85),15,Color("7ea89e"))
 label_at(panel,"BEAVER\nMAYHEM",Vector2(42,119),64,Color("efca88"))
 label_at(panel,"N I G H T   S H I F T",Vector2(48,280),22,Color("91c9c2"))
 var art=TextureRect.new(); art.texture=load("res://assets/player.png") if ResourceLoader.exists("res://assets/player.png") else null
 art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; art.position=Vector2(185,335); art.size=Vector2(170,180); panel.add_child(art)
 var title={"menu":"THE FOREST HAS HAD ENOUGH.","paused":"TAKE A BREATHER.","dead":"TIMBER. YOU WENT DOWN.","victory":"HOSTILE TAKEOVER COMPLETE."}[mode]
 label_at(panel,title,Vector2(45,543),22,Color("efca88"))
 var desc="Clear three yards. Dodge the rockets.\nCollect the cash. Reach the north exit."
 if mode=="dead": desc="Axe, paperwork, or rocket? Keep moving.\nYour next attempt starts immediately."
 if mode=="victory": desc="17 contracts terminated. $%d recovered.\nTime: %02d:%02d. The forest says thanks." % [money,int(elapsed)/60,int(elapsed)%60]
 if mode=="paused": desc="The night shift can wait a moment.\nYour progress stays here."
 label_at(panel,desc,Vector2(45,588),17,Color("a9c3bd"))
 button(panel,"START SHIFT" if mode=="menu" else "RESUME" if mode=="paused" else "TRY AGAIN" if mode=="dead" else "ANOTHER SHIFT",Vector2(45,670),Vector2(450,64),resume if mode=="paused" else restart)
 button(panel,"SFX: "+("OFF" if sound.muted else "ON"),Vector2(45,750),Vector2(216,48),func(): sound.muted=not sound.muted; show_screen(mode))
 button(panel,"MUSIC: "+("OFF" if sound.music_muted else "ON"),Vector2(279,750),Vector2(216,48),func(): sound.toggle_music(); show_screen(mode))
 label_at(panel,"WASD + MOUSE / TWO THUMBS\nLeft: move   ·   Right: aim & fire\nESC: pause   ·   R: retry after defeat",Vector2(48,839),16,Color("72958f"))
func restart():
 start_level(); panel.hide()
func resume():
 mode="playing"; panel.hide()
func update_hud():
 hp_label.text="HP  %02d" % player.hp
 money_label.text="$ %03d" % money
 progress_label.text="LOG LAUNCHER    /    CLEARED %02d : %02d" % [kills,total]
func draw_hud():
 if mode!="playing": return
 # restrained fixed rings serve as hints; active sticks float under each thumb.
 for right in [false,true]:
  var origin=(aim_origin if touch_aim>=0 else Vector2(423,820)) if right else (move_origin if touch_move>=0 else Vector2(117,820))
  var value=aim_vector if right else move_vector
  hud.draw_circle(origin,58,Color(0.03,0.09,0.1,0.24))
  hud.draw_arc(origin,58,0,TAU,48,Color(0.72,0.84,0.76,0.25),2)
  hud.draw_circle(origin+value*42,19,Color(0.83,0.77,0.56,0.35))
  hud.draw_string(ThemeDB.fallback_font,origin+Vector2(-24,88),"FIRE" if right else "MOVE",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color(0.7,0.8,0.75,0.5))
 if kills==total:
  hud.draw_string(ThemeDB.fallback_font,Vector2(174,168),"↑  EXIT OPEN  ↑",HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color("eed18d"))
