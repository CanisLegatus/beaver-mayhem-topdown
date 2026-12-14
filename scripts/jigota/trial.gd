extends Control
signal finished(won:bool)

const Maze=preload("res://scripts/jigota/maze.gd")
const FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")
const FX=preload("res://scripts/jigota/rift.gdshader")
const MAX_THROWS:=3
const ENTER_TIME:=0.97
const WIN_TIME:=2.05
const AMBER:=Color("#ffe3a2")
enum {ENTER, CORRIDORS, LAKE, REWIND, WON, DONE}
var phase:=ENTER
var maze
var lake
var game
var seed_value:int
var origin_2d:=Vector2(470,270)
var age:=0.0
var all_time:=0.0
var remaining:=MAX_THROWS
var in_flight:=false
var step_timer:=0.0
var prior_music_pause:=false
var sound:Dictionary={}
var layer:ColorRect
var mat:ShaderMaterial
var hud:Node2D
var throw_button:Button
var back_button:Button

func setup(owner,seed:int,room_position:Vector2)->void:
 game=owner
 seed_value=seed
 origin_2d=room_position

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 prior_music_pause=game.sound.music_player.stream_paused
 game.sound.music_player.stream_paused=true
 maze=Maze.new()
 maze.setup(seed_value, game.jigota_previous_maze)
 maze.input_enabled=false
 maze.arena_reached.connect(_arrived)
 maze.back_at_house.connect(func():_finish(false))
 maze.throw_pressed.connect(_throw)
 add_child(maze)
 game.jigota_previous_maze=maze.map_signature
 maze.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 maze.hide()
 lake=load("res://scripts/jigota/lake.gd").new()
 maze.arena_root.add_child(lake)
 lake.attempt_resolved.connect(_resolved)
 var levels:Dictionary={"entry":-6.0,"step":-11.0,"throw":-4.5,"miss":-5.0,"rewind":-5.0,"success":-5.5}
 for key in levels:
  var stream:=AudioStreamPlayer.new()
  var path:="res://assets/jigota/audio/%s.wav"%key
  if ResourceLoader.exists(path):stream.stream=load(path)
  stream.volume_db=levels[key]
  add_child(stream);sound[key]=stream
 hud=Node2D.new();hud.z_index=8;add_child(hud);hud.draw.connect(_hud_draw)
 layer=ColorRect.new();layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
 mat=ShaderMaterial.new();mat.shader=FX;layer.material=mat
 layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 add_child(layer);layer.z_index=9
 throw_button=_button("Бросить серп",Rect2(763,451,170,54))
 throw_button.pressed.connect(func():maze.request_throw())
 back_button=_button("Вернуться",Rect2(22,22,121,43))
 back_button.pressed.connect(cancel)
 throw_button.hide()
 back_button.hide()
 _play("entry")
 queue_redraw()

func _exit_tree()->void:
 if is_instance_valid(game) and is_instance_valid(game.sound) and is_instance_valid(game.sound.music_player):
  game.sound.music_player.stream_paused=prior_music_pause or game.sound.music_muted

func _button(text_:String,rect:Rect2)->Button:
 var b:=Button.new()
 b.text=text_;b.position=rect.position;b.size=rect.size
 b.add_theme_font_override("font",FONT)
 b.add_theme_font_size_override("font_size",16)
 b.z_index=10
 add_child(b)
 return b

func _play(key:String)->void:
 if is_instance_valid(game) and game.sound.muted:return
 if sound.has(key) and sound[key].stream!=null:sound[key].play()

func _arrived()->void:
 if phase not in [CORRIDORS,ENTER]:return
 phase=LAKE;age=0.0
 throw_button.show()
 queue_redraw()

func _throw(origin:Vector3,direction:Vector3)->void:
 if phase!=LAKE or in_flight or remaining<=0:return
 if lake.throw(origin,direction):
  in_flight=true
  remaining-=1
  throw_button.disabled=true
  _play("throw")

func _resolved(hit:bool)->void:
 if not in_flight or phase!=LAKE:return
 in_flight=false
 if hit:
  phase=WON;age=0.0
  maze.input_enabled=false
  throw_button.hide();back_button.hide()
  _play("success")
  if OS.has_feature("mobile") and not game.sound.muted:Input.vibrate_handheld(350,0.78)
 elif remaining<=0:
  phase=REWIND;age=0.0
  maze.input_enabled=false
  throw_button.hide();back_button.hide()
  _play("miss")
  _play("rewind")
  maze.begin_reverse()
 else:
  _play("miss")
  throw_button.disabled=false

func cancel()->void:
 if phase in [WON,DONE,REWIND]:return
 _finish(false)

func _finish(won:bool)->void:
 if phase==DONE:return
 phase=DONE
 maze.input_enabled=false
 finished.emit(won)

func _process(dt:float)->void:
 age+=dt;all_time+=dt
 var fx:float=0.0
 var tunnel:float=0.0
 var blackout:float=0.0
 var gold:float=0.0
 var center:=Vector2(.5,.5)
 if phase==ENTER:
  var t:=clampf(age/ENTER_TIME,0.0,1.0)
  var local:Vector2=get_global_transform_with_canvas()*origin_2d
  center=local/get_viewport_rect().size
  tunnel=pow(clampf(t/.68,0.0,1.0),2.6)*.90 if t<.69 else 0.08*(1.0-t)
  blackout=smoothstep(.43,.64,t)*(1.0-smoothstep(.72,.99,t))
  fx=sin(t*PI)*.92
  if t>.65 and not maze.visible:maze.show()
  if t>=1.0:
   phase=CORRIDORS;age=0.0
   maze.input_enabled=true;back_button.show()
 elif phase==CORRIDORS:
  if Vector2(maze.avatar.velocity.x,maze.avatar.velocity.z).length()>.3:
   step_timer-=dt
   if step_timer<=0.0:
    _play("step");step_timer=.37
 elif phase==REWIND:
  fx=.54
  tunnel=.065
  blackout=minf(.25,age*.073)
 elif phase==WON:
  var shock:=exp(-age*3.4)
  fx=.78*shock
  gold=clampf(.62*shock+smoothstep(.42,1.7,age)*.61,0.0,1.0)
  blackout=smoothstep(1.58,WIN_TIME,age)*.93
  maze.camera.h_offset=sin(age*58.0)*shock*.19
  maze.camera.v_offset=sin(age*75.0)*shock*.15
  if age>=WIN_TIME:_finish(true);return
 layer.visible=fx>0.001 or blackout>0.001 or gold>0.001
 if layer.visible:
  mat.set_shader_parameter("focus_uv",center)
  mat.set_shader_parameter("surge",fx)
  mat.set_shader_parameter("tunnel",tunnel)
  mat.set_shader_parameter("darken",blackout)
  mat.set_shader_parameter("gold",gold)
 queue_redraw()
 hud.queue_redraw()

func _caption(text_:String,at:Vector2,px:int,color:Color=AMBER)->void:
 hud.draw_string_outline(FONT,at,text_,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color("#100c12"))
 hud.draw_string(FONT,at,text_,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw()->void:
 if phase==ENTER:
  if age>.34 and age<.87:
   var pulse:=sin(clampf((age-.34)/.53,0.0,1.0)*PI)
   draw_rect(Rect2(Vector2.ZERO,size),Color(.12,.06,.22,pulse*.23))
   var p:=origin_2d.lerp(size*.5,pulse*.7)
   for i in range(8):
    draw_arc(p,20+i*14+age*90,0,TAU,32,Color(.74,.67,1.0,pulse*.1),2,true)
  return

func _hud_draw()->void:
 if phase==ENTER:return
 if phase in [CORRIDORS,LAKE]:
  var p:=size*.5
  hud.draw_circle(p,1.4,Color(.89,.88,.71,.83))
  if phase==LAKE:
   hud.draw_line(p-Vector2(9,0),p-Vector2(4,0),Color(AMBER,.61),1.2)
   hud.draw_line(p+Vector2(4,0),p+Vector2(9,0),Color(AMBER,.61),1.2)
   _caption("ДЖИГОТНАЯ  /  КОЛОКОЛ",Vector2(166,49),18)
   _caption("Попытки: %d / %d"%[remaining,MAX_THROWS],Vector2(740,50),20)
   if not in_flight:_caption("Целься в колокол за озером",Vector2(27,491),15)
  else:
   _caption("ДЖИГОТНАЯ  /  ЛАБИРИНТ",Vector2(166,49),18)
   _caption("WASD или левый палец — идти  ·  мышь или правый палец — смотреть",Vector2(26,508),14)
 elif phase==REWIND:
  _caption("ТЕМНОТА ТЯНЕТ НАЗАД",Vector2(307,478),23,Color("#e0c3c4"))
 elif phase==WON:
  var v:=clampf(1.0-age/2.0,0.0,1.0)
  for i in range(4):
   hud.draw_arc(size*.5,35.0+age*110.0+i*15.0,0,TAU,80,Color(1.0,.73,.27,v*.41),3.0,true)
  _caption("ДЖИГОТНОСТЬ ВОССТАНОВЛЕНА",Vector2(238,478),25)
