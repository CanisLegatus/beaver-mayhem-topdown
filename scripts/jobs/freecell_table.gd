extends Control
signal durak_requested
## FreeCell on the guard's actual felt table. Input is projected into the
## same viewport as the 3D cards; there is no second flat card layout.
const Rules=preload("res://scripts/jobs/freecell.gd")
const GuardNight=preload("res://scripts/jobs/guard_night.gd")
const GuardYard=preload("res://scripts/jobs/guard_yard.gd")
const GuardTea=preload("res://scripts/jobs/guard_tea.gd")
const GuardCozy=preload("res://scripts/jobs/guard_cozy_set.gd")
const GuardWeather=preload("res://scripts/jobs/guard_weather.gd")
const GuardSky=preload("res://scripts/jobs/guard_sky.gd")
const GuardDurak=preload("res://scripts/minigames/guard_durak_panel.gd")
const GuardCard=preload("res://assets/jobs/guard/keeper-card.glb")
const GuardDurakTray=preload("res://scripts/jobs/guard_durak_tray.gd")
const ZhuchkaLink=preload("res://scripts/jobs/zhuchka_guard_link.gd")
const BOARD_SCALE:=.117
const BOARD_ORIGIN:=Vector3(0,.705,-3.84)
const SOUND_PATH="res://scripts/jobs/guard_sound.gd"
const S=Vector2(960,540)
const TABLE=Rect2(0,51,960,431)
const SURFACE:=.83
const CARD_W:=1.00
const CARD_D:=1.42
const GAP:=1.29
const GOLD=Color("#efc27f")
const PAPER=Color("#f2e7ca")
const AQUA=Color("#abd4ba")
var viewport:SubViewport
var camera:Camera3D
var table_hit:TextureRect
var space:Node3D
var cards:Node3D
var state:Dictionary
var dispatch:Callable
var positions:Array=[]
var card_nodes:Dictionary={}
var slots:Dictionary={}
var card_mats:Dictionary={}
var keeper_card_stock:Mesh
var selected:=Vector2i(-1,-1)
var hint_to:=-1
var notice:Label
var status:Label
var undo_button:Button
var stack_button:Button
var anchors:Array=[]
var down:Dictionary={}
var busy:=false
var low_quality:=false
var night:Dictionary={}
var yard
var weather:Node3D
var view_in_motion:=false
var sound
var ambient:WorldEnvironment
var sunlight:DirectionalLight3D
var alarm_face:Label3D
var alarm_label=""
var shift_countdown:Label
var view_button:Button
var dogs_button:Button
var noise_button:Button
var clock_button:Button
var book_button:Button
var back_button:Button
var reset_button:Button
var new_button:Button
var hint_button:Button
var morning_left:=-1.0
var receipt_sent:=false
var camera_tween:Tween
var table_transform:Transform3D
var window_transform:Transform3D
var quiet_paint:=0.0
var shed_light:OmniLight3D
var board_space:Node3D
var booth_roof:Node3D
var tea
var sky
var tea_button:Button
var durak_panel:Control
var durak_tray:Node3D
var durak_transform:Transform3D
var durak_move_ticket:=0
var drink_button:Button
var cozy
var dog_view:=false
var dog_transform:Transform3D
var dog_button:Button
var durak_button:Button
var lamp_button:Button
var zhuchka_pet_button:Button
var zhuchka_fur_button:Button
var zhuchka_link:Node
var lab_durak_diagnostics:=false
var title_label:Label
var lamp_on:=true
var local_darkness:=0.35
var salt
const SaltPlay=preload("res://scripts/jobs/guard_salt.gd")

func board_world(at:Vector3)->Vector3:
 return at if night.is_empty() else BOARD_ORIGIN+BOARD_SCALE*at

func board_view_size()->float:
 return 6.05 if night.is_empty() else 6.05*BOARD_SCALE

func setup(s:Dictionary,callback:Callable,low:bool)->void:
 state=s;dispatch=callback;low_quality=low;night=s.get("night",{})
 size=S
 _build_scene()
 _build_controls()
 if not night.is_empty():
  durak_requested.connect(_open_durak)
  zhuchka_link=ZhuchkaLink.new()
  add_child(zhuchka_link)
  var marks:Dictionary[StringName,Vector3]={
   &"player":Vector3(.51,.68,-3.06),&"cards":GuardDurakTray.LOCATION+Vector3(-.015,.02,0.),
   &"paw":GuardDurakTray.LOCATION+Vector3(-.113,.019,0.),
   &"lamp":Vector3(-.635,1.118,-4.080),&"kettle":GuardTea.KETTLE,
   &"window":Vector3(0,1.5,-4.4),&"door":Vector3(.48,1.28,-2.88)}
  var bed:Vector3=cozy.dog.global_position if cozy.dog.is_inside_tree() else cozy.dog.position
  # The narrow walking strip is behind the desk, clear of its front legs.
  var routes:Dictionary[StringName,Vector3]={&"bed":bed,&"table":bed,&"player":bed+Vector3(.19,0.,0.)}
  zhuchka_link.setup(night,cozy.dog,marks,routes)
  if cozy.dog.has_signal(&"cue_contact"):
   cozy.dog.connect(&"cue_contact",_durak_paw_contact)
 _redraw_cards(false)
 if night.is_empty():
  _set_notice("Тап по карте, затем по месту назначения. Один палец — два касания.",AQUA)
 else:
  if ResourceLoader.exists(SOUND_PATH):
   var layer:Variant=load(SOUND_PATH)
   if layer is Script and layer.can_instantiate():
    sound=layer.new();add_child(sound);sound.setup(self)
    tea.enable_audio(func():return not night.finished and sound._available(),func():return night.outside,func():return sound.one_shot.playing)
  salt=SaltPlay.new();add_child(salt);salt.setup(self)
  _set_view(night.get("outside",false),false)
  _refresh_watch()
  if night.finished:_begin_morning()

func _mat(c:String,roughness:=.88)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=Color(c);m.roughness=roughness
 return m

func _box(parent:Node3D,pos:Vector3,dims:Vector3,mat:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new()
 var mesh:=BoxMesh.new();mesh.size=dims;n.mesh=mesh
 n.position=pos;n.material_override=mat;parent.add_child(n)
 return n

func _text(parent:Node3D,at:Vector3,word:String,tint:Color,pixel:=.0039)->Label3D:
 var l:=Label3D.new()
 l.text=word;l.modulate=tint;l.font_size=75;l.outline_size=0;l.pixel_size=pixel
 l.position=at;l.rotation_degrees.x=-90.0
 l.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 parent.add_child(l);return l

func _build_scene()->void:
 var plate:=ColorRect.new();plate.size=S;plate.color=Color("#101813");plate.mouse_filter=MOUSE_FILTER_IGNORE;add_child(plate)
 viewport=SubViewport.new();viewport.size=Vector2i(848,382) if low_quality else Vector2i(960,431)
 viewport.own_world_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
 viewport.msaa_3d=Viewport.MSAA_DISABLED if low_quality else Viewport.MSAA_2X
 add_child(viewport)
 table_hit=TextureRect.new();table_hit.position=TABLE.position;table_hit.size=TABLE.size
 table_hit.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 table_hit.texture=viewport.get_texture();table_hit.mouse_filter=MOUSE_FILTER_STOP
 add_child(table_hit);table_hit.gui_input.connect(_table_input)
 space=Node3D.new();viewport.add_child(space)
 board_space=Node3D.new();space.add_child(board_space)
 if not night.is_empty():
  board_space.position=BOARD_ORIGIN;board_space.scale=Vector3.ONE*BOARD_SCALE
 var atmosphere:=WorldEnvironment.new()
 atmosphere.environment=Environment.new()
 atmosphere.environment.background_mode=Environment.BG_COLOR
 atmosphere.environment.background_color=Color("#14221d")
 atmosphere.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 atmosphere.environment.ambient_light_color=Color("#cfdbbf")
 atmosphere.environment.ambient_light_energy=.55
 space.add_child(atmosphere);ambient=atmosphere
 camera=Camera3D.new();space.add_child(camera)
 var eye:=board_world(Vector3(0,10.8,6.1))
 camera.transform=Transform3D(Basis.looking_at(board_world(Vector3(0,.70,.18))-eye,Vector3.UP),eye)
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=board_view_size();camera.current=true
 table_transform=camera.transform
 # A seated eye, not an overhead inspection rig. One perspective lens for
 # the entire guard booth, even while the gaze is down on the deal.
 if not night.is_empty():
  var seated:=Vector3(0,1.347,-3.285)
  var felt_focus:=Vector3(0,.808,-3.793)
  table_transform=Transform3D(Basis.looking_at(felt_focus-seated,Vector3.UP),seated)
  camera.transform=table_transform
 var eye_window:=Vector3(0,1.438,-3.573)
 window_transform=Transform3D(Basis.looking_at(Vector3(0,.78,-11.2)-eye_window,Vector3.UP),eye_window)
 var eye_dog:=Vector3(.58,.800,-3.246)
 dog_transform=Transform3D(Basis.looking_at(Vector3(-.395,.480,-3.382)-eye_dog,Vector3.UP),eye_dog)
 var table_eye:=Vector3(.51,.68,-3.06)
 durak_transform=Transform3D(Basis.looking_at(Vector3(-.18,.475,-3.26)-table_eye,Vector3.UP),table_eye)
 var wood:=_mat("#4d3526")
 if ResourceLoader.exists("res://assets/jobs/guard/pine.png"):
  wood.albedo_color=Color("#b99c79")
  wood.albedo_texture=load("res://assets/jobs/guard/pine.png")
  wood.uv1_triplanar=true;wood.uv1_scale=Vector3(.46,1.,.46)
  wood.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 var rail:=_mat("#261d17")
 var felt:=_mat("#245747")
 var tile_mat:=_mat("#35443d")
 var plaster:=_mat("#4e6256")
 var brass:=_mat("#8c6437",.38)
 var window:=_mat("#b2ccac")
 window.emission_enabled=true;window.emission=Color("#3a6a55");window.emission_energy_multiplier=.45
 if night.is_empty():
  _box(space,Vector3(0,-.08,0),Vector3(15,.16,10),tile_mat)
  _box(space,Vector3(0,1.3,-4.4),Vector3(15,2.7,.26),plaster)
  _box(space,Vector3(-6.9,1.2,0),Vector3(.32,2.5,8.5),plaster)
  _box(space,Vector3(6.9,1.2,0),Vector3(.32,2.5,8.5),plaster)
  for side in [-1,1]:
   _box(space,Vector3(4.5*side,1.77,-4.23),Vector3(2.6,.96,.06),window)
   _box(space,Vector3(4.5*side,1.77,-4.18),Vector3(.10,.99,.10),rail)
   _box(space,Vector3(4.5*side,1.77,-4.16),Vector3(2.65,.08,.10),rail)
  var craft=preload("res://scripts/visual/interior_craft.gd")
  # This is the older, larger day shift room, not Zhuchka's compact night cabin.
  # Keep the entire footprint of the interactive solitaire layout open.
  craft.mount(space,"archive",Vector3(0,1.10,-4.05),Vector3(1.7,1.45,1.3))
  craft.mount(space,"keepers_cabinet",Vector3(0,0,-3.96),Vector3(2.84,1.23,1.23))
  for wing in [-1,1]:
   craft.mount(space,"club_bench",Vector3(wing*4.44,0,-3.92),Vector3(1.34,.88,.94))
  craft.mount(space,"watch_radio",Vector3(-5.96,1.024,-1.59),Vector3.ONE*1.63)
  craft.mount(space,"dining_table",Vector3(0,-.006,.15),Vector3(6.94,.96,6.49))
  craft.mount(space,"keepers_cabinet",Vector3(-6.05,0,-1.7),Vector3(.88,1.16,2.39))
  craft.mount(space,"keepers_cabinet",Vector3(6.05,0,-1.21),Vector3(.96,1.17,2.28))
  craft.mount(space,"reading_lamp",Vector3(6.05,1.04,-1.21),Vector3(1.63,.65,1.56))
 else:
  var booth:=preload("res://assets/jobs/guard/keeper-window.glb").instantiate() as Node3D
  space.add_child(booth)
  cozy=GuardCozy.new();space.add_child(cozy);cozy.setup(booth,low_quality)
  booth_roof=preload("res://assets/jobs/guard/keeper-roof.glb").instantiate()
  space.add_child(booth_roof);booth_roof.show()
  yard=GuardYard.new();space.add_child(yard);yard.setup(not low_quality)
  weather=GuardWeather.new();yard.add_child(weather);weather.setup(night,not low_quality)
  tea=GuardTea.new();space.add_child(tea);tea.setup()
  sky=GuardSky.new();space.add_child(sky);sky.setup()
 if night.is_empty():
  _box(board_space,Vector3(0,.80,.15),Vector3(10.67,.045,5.78),felt)
  for z in [-2.74,3.03]:_box(board_space,Vector3(0,.841,z),Vector3(10.88,.085,.10),brass)
  for x in [-5.3,5.3]:_box(board_space,Vector3(x,.842,.15),Vector3(.10,.09,5.82),brass)
 var key:=DirectionalLight3D.new();space.add_child(key)
 key.rotation_degrees=Vector3(-64,-22,0);key.light_color=Color("#ffdea2");key.light_energy=.78
 key.shadow_enabled=not low_quality;sunlight=key
 var lamp:=OmniLight3D.new();lamp.position=Vector3(5.97,1.42,-1.24) if night.is_empty() else Vector3(-.635,1.118,-4.080)
 lamp.light_color=Color("#ffbc79");lamp.light_energy=.82;lamp.omni_range=7.9 if night.is_empty() else 1.65
 space.add_child(lamp);shed_light=lamp
 if not night.is_empty():
  lamp.omni_range=1.35;lamp.light_color=Color("#ffb76d")
 var off:=_mat("#143d31")
 card_mats={"card":_mat("#fff1cc"),"selected":_mat("#ffd37c"),"slot":off,"valid":_mat("#45916e")}
 for n in range(16):
  var col:=n if n<8 else n-8
  var x:=(col-3.5)*GAP
  var z:=-2.00 if n>=8 else -.43
  var pos:=Vector3(x,SURFACE,z)
  anchors.append(pos)
  slots[n]=_box(board_space,pos,Vector3(CARD_W+.07,.018,CARD_D+.07),off)
  var mark:String=str(n+1) if n<8 else "·" if n<12 else Rules.SHAPES[n-12]
  _text(board_space,pos+Vector3(0,.014,0),mark,Color("#87a996"),.0050)
 cards=Node3D.new();board_space.add_child(cards)
 if not night.is_empty():
  var blank:Node3D=GuardCard.instantiate()
  var stock:=blank.find_child("playing_card",true,false) as MeshInstance3D
  if stock:keeper_card_stock=stock.mesh
  blank.free()
  durak_tray=GuardDurakTray.new()
  space.add_child(durak_tray)
  durak_tray.setup(keeper_card_stock)
 if not night.is_empty():
  var alarm:=Node3D.new()
  alarm.name="DeskClock";alarm.position=Vector3(-2.01,.92,-3.28)
  alarm.scale=Vector3.ONE*1.58
  alarm.rotation_degrees.y=5.0
  board_space.add_child(alarm)
  var clock_mesh:=preload("res://assets/jobs/guard/keeper-clock.glb").instantiate() as Node3D
  alarm.add_child(clock_mesh)
  alarm_face=_text(alarm,Vector3(0,.142,.294),"20:00",Color("#cdfb99"),.00310)
  alarm_face.rotation_degrees.x=-22.0
  alarm_face.shaded=false
  alarm_face.outline_size=3
  alarm_face.outline_modulate=Color("#101813")

func _label(words:String,rect:Rect2,size_px:int,tint:Color)->Label:
 var l:=Label.new();l.text=words;l.position=rect.position;l.size=rect.size
 l.add_theme_font_size_override("font_size",size_px);l.add_theme_color_override("font_color",tint)
 l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;l.mouse_filter=MOUSE_FILTER_IGNORE
 add_child(l);return l

func _button(words:String,rect:Rect2,callback:Callable)->Button:
 var b:=Button.new();b.text=words;b.position=rect.position;b.size=rect.size
 b.add_theme_font_size_override("font_size",16);b.add_theme_color_override("font_color",PAPER)
 for st in ["normal","hover","pressed","disabled"]:
  var box:=StyleBoxFlat.new();box.bg_color=Color("#263b2c") if st=="normal" else Color("#345840") if st in ["hover","pressed"] else Color("#202b21")
  box.border_color=Color("#56704f");box.set_border_width_all(1);box.set_corner_radius_all(7)
  b.add_theme_stylebox_override(st,box)
 b.pressed.connect(callback)
 b.gui_input.connect(func(event):
  if event is InputEventScreenTouch and not Input.emulate_mouse_from_touch and not event.pressed and not event.canceled and not b.disabled:
   b.accept_event();callback.call())
 add_child(b);return b

func _command(action:String)->void:
 if not night.is_empty() and night.get("finished",false) and action!="morning":return
 if dispatch.is_valid():dispatch.call(action)

func _build_controls()->void:
 title_label=_label("СОЛИТЕР",Rect2(16,3,155,42),27,GOLD)
 if night.is_empty():_label("БУДКА ОХРАНЫ",Rect2(170,5,170,39),15,AQUA)
 else:shift_countdown=_label("",Rect2(167,5,161,39),15,AQUA)
 status=_label("",Rect2(350,4,375,42) if night.is_empty() else Rect2(320,4,214,42),16,PAPER)
 book_button=_button("Правила",Rect2(728,2,101,48),func():_command("manual"))
 back_button=_button("К смене",Rect2(836,2,108,48),func():_command("back"))
 if not night.is_empty():
  view_button=_button("Во двор",Rect2(536,2,94,48),func():_set_view(not night.outside))
  dog_button=_button("К Жучке",Rect2(633,2,90,48),func():set_dog_view(not dog_view))
  view_button.tooltip_text="Посмотреть в окно и проверить двор"
  dog_button.tooltip_text="Повернуться налево к Жучке"
 notice=_label("",Rect2(17,448,927,31),17,Color.WHITE)
 if night.is_empty():
  undo_button=_button("Отменить ход",Rect2(16,488,143,48),_undo)
  hint_button=_button("Подсказка",Rect2(165,488,117,48),_hint)
  stack_button=_button("Взять ещё карту",Rect2(288,488,157,48),_extend)
  reset_button=_button("Повторить раздачу",Rect2(603,488,168,48),func():_command("restart"))
  new_button=_button("Новая раздача",Rect2(777,488,167,48),func():_command("new"))
 else:
  undo_button=_button("Отменить ход",Rect2(16,488,135,48),_undo)
  hint_button=_button("Подсказка",Rect2(155,488,99,48),_hint)
  stack_button=_button("Ещё карту",Rect2(258,488,104,48),_extend)
  clock_button=_button("Часы",Rect2(366,488,91,48),_alarm)
  tea_button=_button("Чайник",Rect2(461,488,116,48),_tea_action)
  drink_button=_button("Чай",Rect2(581,488,54,48),_pick_drink)
  drink_button.add_theme_font_size_override("font_size",14)
  drink_button.tooltip_text="Выбрать чай или кофе. Сначала допей чашку."
  reset_button=_button("Та же раздача",Rect2(639,488,147,48),func():_command("restart"))
  new_button=_button("Новая раздача",Rect2(790,488,154,48),_new_deal)
  dogs_button=_button("Позвать Жучку",Rect2(16,488,229,48),func():_intercept("dogs"))
  noise_button=_button("Предупредить",Rect2(253,488,189,48),func():_intercept("bang"))
  durak_button=_button("Играть в дурака",Rect2(16,488,234,48),_ask_durak)
  lamp_button=_button("Выключить лампу",Rect2(253,488,205,48),_lamp_action)
  zhuchka_pet_button=_button("Погладить",Rect2(464,488,158,48),_pet_zhuchka)
  zhuchka_fur_button=_button(cozy.fur_caption(),Rect2(628,488,170,48),_toggle_zhuchka_fur)

func _ensure_card(card:int)->MeshInstance3D:
 var n:MeshInstance3D=card_nodes.get(card)
 if is_instance_valid(n):return n
 if keeper_card_stock:
  n=MeshInstance3D.new();n.mesh=keeper_card_stock
  n.material_override=card_mats.card
  cards.add_child(n)
 else:
  n=_box(cards,Vector3.ZERO,Vector3(CARD_W,.024,CARD_D),card_mats.card)
 var tint:=Color("#951f26") if Rules.red(card) else Color("#171f1c")
 var rank_label:=_text(n,Vector3(-.20,.016,-.53),Rules.face(card),tint,.00335)
 rank_label.name="RankPlate";n.set_meta("rank_plate",rank_label)
 _text(n,Vector3(.08,.016,.25),Rules.SHAPES[Rules.suit(card)],tint,.0087)
 card_nodes[card]=n
 return n

func _add_card(card:int,location:int,row:int,pos:Vector3,animate:bool,gap:=-1.0)->void:
 var n:=_ensure_card(card)
 var was_visible:=n.visible and n.has_meta("dealt")
 if not was_visible or not animate:n.position=pos
 elif n.position.distance_to(pos)>.04:create_tween().tween_property(n,"position",pos,.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
 n.set_meta("dealt",true);n.show()
 n.material_override=card_mats.selected if location==selected.x and row>=selected.y else card_mats.card
 var rank_label:Label3D=n.get_meta("rank_plate")
 # A long cascade exposes a thinner strip. Leave a margin above the
 # next raised card, sizing the whole rank+symbol to that exposed strip.
 if gap>0.0:
  var strip:=gap-.034
  rank_label.pixel_size=minf(.00335,strip/116.0)
  rank_label.position.z=-CARD_D*.5+.010+strip*.5
 else:
  rank_label.pixel_size=.00335
  rank_label.position.z=-.53
 positions.append({"location":location,"row":row,"pos":pos})

func _redraw_cards(animate:bool)->void:
 positions.clear()
 for id in range(16):
  var slot:MeshInstance3D=slots[id]
  var valid:=selected.x>=0 and Rules.error(state,selected.x,selected.y,id).is_empty()
  slot.material_override=card_mats.selected if hint_to==id else card_mats.valid if valid else card_mats.slot
 var active:Dictionary={}
 for i in range(8):
  var stack:Array=state.cols[i]
  var gap:=minf(.32,2.66/maxf(1,stack.size()-1))
  for j in range(stack.size()):
   active[stack[j]]=true
   _add_card(stack[j],i,j,anchors[i]+Vector3(0,.023+j*.010,j*gap),animate,gap if j<stack.size()-1 else -1.0)
 for i in range(4):
  if state.free[i]>=0:
   active[state.free[i]]=true
   _add_card(state.free[i],i+8,0,anchors[i+8]+Vector3(0,.025,0),animate)
  if state.home[i]>0:
   var top:=i*13+int(state.home[i])-1
   active[top]=true
   _add_card(top,i+12,0,anchors[i+12]+Vector3(0,.025,0),animate)
 for card in card_nodes:
  if not active.has(card):card_nodes[card].hide()
 status.text="В домах %d / 52   ·   Ходов %d"%[Rules.count_home(state),state.moves]
 undo_button.disabled=state.undo.is_empty()
 stack_button.disabled=selected.x<0 or selected.x>=8 or selected.y<=0 or Rules.selection(state,selected.x,selected.y-1).is_empty()

func _set_notice(text:String,tint:Color=PAPER)->void:
 notice.text=text;notice.add_theme_color_override("font_color",tint)

func _pick(screen_at:Vector2)->Vector2i:
 var uv:=screen_at/table_hit.size*Vector2(viewport.size)
 var origin:=camera.project_ray_origin(uv)
 var ray:=camera.project_ray_normal(uv)
 if not night.is_empty():origin=(origin-BOARD_ORIGIN)/BOARD_SCALE
 var row:=Vector2i(-1,-1)
 var top:float=-INF
 # Use the lifted surface of each actual card. Flattening the hit ray to the
 # felt made rank strips near the front of a deep cascade hit the next card.
 for tile:Dictionary in positions:
  var center:Vector3=tile.pos
  var surface:=center.y+.012
  if surface<top:continue
  var hit:=origin+ray*((surface-origin.y)/ray.y)
  if absf(center.x-hit.x)>CARD_W*.515 or absf(center.z-hit.z)>CARD_D*.5+.002:continue
  top=surface;row=Vector2i(tile.location,tile.row)
 if row.x>=0:return row
 var resting:=origin+ray*((SURFACE-origin.y)/ray.y)
 for i in range(16):
  var at:Vector3=anchors[i]
  if absf(at.x-resting.x)<CARD_W*.58 and absf(at.z-resting.z)<CARD_D*.51:return Vector2i(i,-1)
 return row

func _table_input(event:InputEvent)->void:
 if salt!=null and salt.take_input(event):return
 var id:int=-2
 var pressed:bool=false
 var at:Vector2
 if event is InputEventScreenTouch:
  id=event.index;pressed=event.pressed;at=event.position
  if event.canceled:down.erase(id);table_hit.accept_event();return
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION:
  id=-1;pressed=event.pressed;at=event.position
 else:return
 if view_in_motion:table_hit.accept_event();return
 if pressed:down[id]=at
 elif down.has(id):
  var start:Vector2=down[id]
  down.erase(id)
  var delta:=at-start
  if not night.is_empty() and not night.finished:
   if dog_view:
    if delta.x>64.0 and absf(delta.x)>absf(delta.y):
     set_dog_view(false)
    elif delta.y< -70.0 and absf(delta.y)>absf(delta.x):
     _set_view(true)
    elif delta.length()<22.0:
     var spot:=at/table_hit.size*Vector2(viewport.size)
     if cozy.hit_switch(camera,spot):_lamp_action()
     elif cozy.hit_dog(camera,spot):_pet_zhuchka()
    table_hit.accept_event();return
   if night.outside:
    if delta.y>70.0 and absf(delta.y)>absf(delta.x):_set_view(false)
    table_hit.accept_event();return
   if delta.x< -64.0 and absf(delta.x)>absf(delta.y) and _pick(start).x<0:
    set_dog_view(true);table_hit.accept_event();return
   if delta.y< -70.0 and absf(delta.y)>absf(delta.x) and _pick(start).x<0:
    _set_view(true);table_hit.accept_event();return
  if is_instance_valid(tea) and not night.finished and delta.length()<22.0 and _pick(at).x<0:
   var uv:=at/table_hit.size*Vector2(viewport.size)
   if tea.try_touch(camera,uv):_refresh_watch();table_hit.accept_event();return
  if delta.length()>21.0:
   var from:=_pick(start)
   if not Rules.selection(state,from.x,from.y).is_empty():selected=from
  _activate(_pick(at))
 table_hit.accept_event()

func _activate(pos:Vector2i)->void:
 if busy or state.done or (not night.is_empty() and (not is_at_table() or night.finished)):return
 if pos.x<0:
  selected=Vector2i(-1,-1);hint_to=-1;_redraw_cards(false);return
 if selected.x>=0 and selected.x!=pos.x:
  var result:=Rules.move(state,selected.x,selected.y,pos.x)
  if result.ok:
   if is_instance_valid(sound):sound.card_contact()
   selected=Vector2i(-1,-1);hint_to=-1;_redraw_cards(true)
   _set_notice("Ход принят.",AQUA)
   if state.done:
    if night.is_empty():
     busy=true;_set_notice("Все четыре масти на месте. Смена закрыта!",GOLD);_command("win")
    else:
     _set_notice("Пасьянс собран. 100% сохранены — можно раздать ещё.",GOLD)
     _refresh_watch()
   return
  _set_notice(result.reason,Color("#ffcba1"))
  return
 var row:int=pos.y
 if row<0 and pos.x>=8 and pos.x<12:row=0
 if Rules.selection(state,pos.x,row).is_empty():
  _set_notice("Не лежит свободная карта или цепочка другого цвета.",Color("#ffcba1"));return
 selected=Vector2i(pos.x,row);hint_to=-1;_redraw_cards(false)
 var count:=Rules.selection(state,selected.x,selected.y).size()
 var first:int=Rules.selection(state,selected.x,selected.y)[0]
 _set_notice("Выбрано: %s · карт %d. Зелёные места принимают ход."%[Rules.face(first),count],AQUA)

func _extend()->void:
 if selected.x<0 or selected.y<=0:return
 _activate(Vector2i(selected.x,selected.y-1))

func _undo()->void:
 if busy or (not night.is_empty() and (state.done or night.finished)):return
 if Rules.undo(state):
  selected=Vector2i(-1,-1);hint_to=-1;_redraw_cards(true);_set_notice("Предыдущий ход отменён.",AQUA)

func _hint()->void:
 if busy or (not night.is_empty() and (state.done or night.finished)):return
 var move:=Rules.hint(state)
 if move.is_empty():
  _set_notice("Нет доступного хода. Отмени ход или повтори раздачу.",GOLD);return
 selected=Vector2i(move[0],move[1]);hint_to=move[2];_redraw_cards(false)
 _set_notice("Подсвечен допустимый ход. Чтобы открыть карты, освобождай целые столбцы.",AQUA)


func is_at_table()->bool:
 return night.is_empty() or (not night.outside and not dog_view)

func _set_view(outside:bool,animate:=true)->void:
 _switch_guard_view("yard" if outside else "desk",animate)

func set_dog_view(enabled:bool,animate:=true)->void:
 _switch_guard_view("dog" if enabled else "desk",animate)

func _switch_guard_view(view:String,animate:bool)->void:
 _close_durak()
 if night.is_empty() or (night.finished and animate):return
 if salt!=null:salt.leave()
 var outside:=view=="yard"
 night.outside=outside;dog_view=view=="dog"
 if dog_view and is_instance_valid(zhuchka_link):
  if _has_live_deal():
   selected=Vector2i(-1,-1);hint_to=-1;down.clear()
   if is_instance_valid(sound):sound.outside(false)
   _redraw_cards(false)
   _open_durak()
   return
  zhuchka_link.player_near()
 selected=Vector2i(-1,-1);hint_to=-1;down.clear()
 var goal:=window_transform if outside else dog_transform if dog_view else table_transform
 if is_instance_valid(camera_tween):camera_tween.kill()
 booth_roof.show()
 table_hit.modulate.a=1.0
 _set_guard_lens(view)
 var goal_fov:=71.0 if dog_view else 56.0
 view_in_motion=animate
 if animate:
  # No cut, screen fade, roof toggle or change of projection. Maintain a
  # tiny lean and rotate the head about an eye that remains inside the booth.
  camera_tween=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
  camera_tween.tween_property(camera,"transform",goal,.58)
  if not is_equal_approx(camera.fov,goal_fov):camera_tween.parallel().tween_property(camera,"fov",goal_fov,.58)
  camera_tween.tween_callback(func():view_in_motion=false)
 else:
  camera.transform=goal;camera.fov=goal_fov
 if is_instance_valid(sound):sound.outside(outside)
 _redraw_cards(false)
 _set_notice("У окна · свайп вниз вернёт к столу." if outside else "Коснись Жучки, чтобы погладить. Или предложи сыграть." if dog_view else "Слева Жучка. Прямо окно во двор.",AQUA)
 _refresh_watch()

func _set_guard_lens(view:String)->void:
 # All three views are the same live camera and miniature physical booth.
 camera.projection=Camera3D.PROJECTION_PERSPECTIVE
 # Desk-to-window never changes field of view. Other lenses are eased.
 camera.near=.025
 camera.size=board_view_size()

func _has_live_deal()->bool:
 return is_instance_valid(durak_panel) and durak_panel.rules.result=="live" and zhuchka_link.behavior.playing and not night.finished

func _ask_durak()->void:
 if dog_view and not night.finished:durak_requested.emit()

func _toggle_zhuchka_fur()->void:
 if not dog_view or night.finished:return
 cozy.cycle_fur()
 zhuchka_fur_button.text=cozy.fur_caption()

func _pet_zhuchka()->void:
 if not dog_view or night.finished or not is_instance_valid(zhuchka_link):return
 if zhuchka_link.pet():_set_notice("Ты погладил Жучку.",AQUA)

func guard_door_opened()->void:
 if is_instance_valid(zhuchka_link):zhuchka_link.door_opened()

func _lamp_action()->void:
 if night.is_empty() or night.finished:return
 lamp_on=not lamp_on
 _apply_booth_light()
 _refresh_watch()

func _apply_booth_light()->void:
 shed_light.light_energy=lerpf(.65,1.15,local_darkness) if lamp_on else 0.0
 cozy.set_lamp(lamp_on,local_darkness)

func _tea_action()->void:
 if not is_instance_valid(tea) or night.finished or not is_at_table():return
 tea.act();_refresh_watch()

func _pick_drink()->void:
 if not is_instance_valid(tea) or night.finished or not is_at_table():return
 if tea.toggle_drink():
  _set_notice("Кофе выбран." if tea.chosen=="coffee" else "Чай выбран.",AQUA)
  _refresh_watch()

func _new_deal()->void:
 var solved:bool=state.done
 _command("new")
 if solved and not state.done:
  selected=Vector2i(-1,-1);hint_to=-1
  _redraw_cards(false)
  _set_notice("Новая раскладка. За смену уже засчитано 100%.",GOLD)
  _refresh_watch()

func _alarm()->void:
 if night.is_empty():return
 _set_notice("Будильник %s · %d/52 карт: $%d · штраф $%d · итог $%d."%[GuardNight.clock(night),GuardNight.earned_cards(state),GuardNight.gross(state),night.lost*GuardNight.PENALTY,GuardNight.pay(state)],GOLD)

func _zhuchka_available()->bool:
 return is_instance_valid(cozy) and is_instance_valid(cozy.dog) and cozy.dog.has_method("_leg") and cozy.dog.get("skeleton")!=null

func _intercept(action:String)->void:
 if action=="dogs" and not _zhuchka_available():return
 if night.is_empty() or not GuardNight.intercept(night,action):return
 if is_instance_valid(sound):sound.cue(action)
 _set_notice("Жучка спугнула вора." if action=="dogs" else "Предупредительный сигнал: вор отступает.",AQUA)
 _refresh_watch()

func _audible_watch_warning()->bool:
 # No omniscient "thief" indicator while a real quiet visitor slips by or
 # thunder ate the approach cue. Zhuchka can still visibly prick her ears.
 return GuardNight.active(night) and GuardWeather.step_heard(night,weather.rain,weather.rumble,night.outside)

func _refresh_watch()->void:
 if night.is_empty() or not is_instance_valid(view_button):return
 var available:bool=GuardNight.active(night) and night.outside and not night.finished
 if salt!=null:salt.refresh()
 var cooldown:=ceili(night.dogs)
 var caption_view:="К столу" if night.outside else "Во двор"
 if view_button.text!=caption_view:view_button.text=caption_view
 dogs_button.visible=night.outside
 var zhuchka_present:=_zhuchka_available()
 dogs_button.disabled=not available or cooldown>0 or not zhuchka_present
 var caption_dogs:="Жучка недоступна" if not zhuchka_present else ("Жучка · %d с"%cooldown if cooldown>0 else "Позвать Жучку")
 if dogs_button.text!=caption_dogs:dogs_button.text=caption_dogs
 noise_button.visible=night.outside
 noise_button.disabled=not available or cooldown<=0
 var caption_dog:="К столу" if dog_view else "К Жучке"
 if dog_button.text!=caption_dog:dog_button.text=caption_dog
 if title_label.text!=("ЖУЧКА" if dog_view else "ДВОР" if night.outside else "СОЛИТЕР"):
  title_label.text="ЖУЧКА" if dog_view else "ДВОР" if night.outside else "СОЛИТЕР"
 lamp_button.visible=dog_view
 durak_button.visible=dog_view and (not is_instance_valid(durak_panel) or not durak_panel.visible)
 lamp_button.disabled=night.finished
 zhuchka_pet_button.visible=dog_view and (not is_instance_valid(durak_panel) or not durak_panel.visible)
 zhuchka_pet_button.disabled=night.finished or (is_instance_valid(zhuchka_link) and zhuchka_link.behavior.alert)
 zhuchka_fur_button.visible=zhuchka_pet_button.visible
 zhuchka_fur_button.disabled=night.finished
 var play_caption:="Продолжить партию" if _has_live_deal() else "Играть в дурака"
 if durak_button.text!=play_caption:durak_button.text=play_caption
 durak_button.disabled=night.finished
 dog_button.disabled=night.finished
 var lamp_caption:="Выключить лампу" if lamp_on else "Включить лампу"
 if lamp_button.text!=lamp_caption:lamp_button.text=lamp_caption
 for b:Button in [undo_button,hint_button,stack_button,reset_button,new_button]:b.visible=is_at_table()
 tea_button.visible=is_at_table()
 drink_button.visible=tea_button.visible
 drink_button.disabled=night.finished or not tea.can_choose()
 if drink_button.text!=tea.drink_caption():drink_button.text=tea.drink_caption()
 tea_button.disabled=night.finished or tea.busy()
 var tea_status:String=tea.caption()
 if tea_button.text!=tea_status:tea_button.text=tea_status
 undo_button.disabled=state.undo.is_empty() or state.done or night.finished
 hint_button.disabled=state.done or night.finished
 stack_button.disabled=selected.x<0 or selected.x>=8 or selected.y<=0 or state.done or night.finished or Rules.selection(state,selected.x,selected.y-1).is_empty()
 reset_button.disabled=state.done or night.finished;new_button.disabled=night.finished
 view_button.disabled=night.finished;book_button.disabled=night.finished;back_button.disabled=night.finished
 clock_button.visible=is_at_table()
 var clock:=GuardNight.clock(night)
 if is_instance_valid(durak_panel) and durak_panel.visible:
  durak_panel.set_shift_context(clock,_audible_watch_warning())
 if alarm_label!=clock:
  alarm_label=clock;alarm_face.text=clock
 var left:=maxi(0,ceili(GuardNight.DURATION-night.seconds))
 var count:="До 09:00 · %02d:%02d"%[left/60,left%60]
 if shift_countdown.text!=count:shift_countdown.text=count
 var caption:="%s  ·  %d%%  ·  %d/%d  ·  $%d"%[clock,GuardNight.percent(state),GuardNight.LOT-night.lost,GuardNight.LOT,GuardNight.pay(state)]
 if status.text!=caption:status.text=caption
 if clock_button.text!=clock:clock_button.text=clock
 if clock_button.tooltip_text!=clock:clock_button.tooltip_text=clock

func _open_durak()->void:
 if night.is_empty() or night.finished or night.outside or not dog_view:return
 if not is_instance_valid(durak_panel):
  # Keep the watch controls, its event message and outside access visible.
  var host:=Control.new()
  # Leave Zhuchka and her corner of the booth in frame while we play.
  host.position=Vector2(511,51);host.size=Vector2(433,396)
  host.mouse_filter=MOUSE_FILTER_IGNORE
  add_child(host)
  durak_panel=GuardDurak.new()
  durak_panel.lab_diagnostics=lab_durak_diagnostics
  host.add_child(durak_panel)
  zhuchka_link.bind_durak(durak_panel)
  durak_panel.closed.connect(_refresh_watch)
  durak_panel.closed.connect(_durak_view_closed)
  durak_panel.round_started.connect(_durak_sync_round)
  durak_panel.action_committed.connect(_durak_sync_action)
 durak_tray.show()
 _shift_durak_camera(durak_transform)
 zhuchka_link.enter_durak()
 durak_panel.open_game()
 _refresh_watch()
 _durak_sync_round()
 durak_panel.set_shift_context(GuardNight.clock(night),_audible_watch_warning())

func _shift_durak_camera(goal:Transform3D)->void:
 if is_instance_valid(camera_tween):camera_tween.kill()
 _set_guard_lens("dog")
 var goal_fov:=63.0 if goal==durak_transform else 71.0
 booth_roof.show()
 table_hit.modulate.a=1.0
 view_in_motion=true
 camera_tween=create_tween()
 camera_tween.tween_property(camera,"transform",goal,.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 camera_tween.parallel().tween_property(camera,"fov",goal_fov,.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 camera_tween.tween_callback(func():view_in_motion=false)

func _durak_view_closed()->void:
 durak_move_ticket+=1
 durak_tray.release_paw(true)
 # Cards stay on their physical tray while the guard checks the yard.
 durak_tray.visible=_has_live_deal()
 if dog_view and not night.finished:_shift_durak_camera(dog_transform)

func _durak_sync_round()->void:
 durak_tray.sync_table(durak_panel.rules.table)

func _durak_sync_action(by_dog:bool,action:StringName,slot:int,_advantage:bool,_result:StringName,_waiting:bool)->void:
 var pairs:Array=durak_panel.rules.table
 var index:=1 if action==&"defend" else 0
 var card:int=pairs[slot][index] if action in [&"attack",&"defend"] and slot>=0 and slot<pairs.size() else -1
 var wait_for_paw:bool=by_dog and card>=0 and cozy.dog.has_signal(&"cue_contact")
 if card>=0 and not wait_for_paw and is_instance_valid(sound):sound.card_contact()
 if wait_for_paw:durak_panel.hold_presented_move()
 durak_tray.sync_table(pairs,1 if by_dog else 0,action,card,wait_for_paw)
 if wait_for_paw:
  durak_move_ticket+=1
  var ticket:=durak_move_ticket
  await get_tree().create_timer(3.2,false).timeout
  # A real approach plus sit can take longer than the ordinary paw gesture.
  # Wait for the authored route before recovering a genuinely lost contact signal.
  if ticket==durak_move_ticket and is_instance_valid(cozy.dog) and cozy.dog.travel_active():
   await get_tree().create_timer(2.5,false).timeout
  if ticket==durak_move_ticket:_durak_paw_contact(&"card_paw")

func _durak_paw_contact(cue:StringName)->void:
 if cue!=&"card_paw" or durak_tray.pending_paw_card<0:return
 durak_move_ticket+=1
 if is_instance_valid(sound):sound.card_contact()
 durak_tray.release_paw()
 durak_panel.release_presented_move()

func _close_durak()->void:
 if is_instance_valid(durak_panel):durak_panel.close_game()

func _begin_morning()->void:
 if morning_left>=0.0 or receipt_sent:return
 _close_durak()
 morning_left=1.10
 _set_notice("09:00 · Смена окончена. Собрано %d/52, за потерянный мешок −$%d."%[GuardNight.earned_cards(state),GuardNight.PENALTY],GOLD)
 _refresh_watch()

func _process(dt:float)->void:
 if night.is_empty() or receipt_sent or not is_visible_in_tree():return
 var had_morning:bool=night.finished
 if is_instance_valid(tea) and not had_morning:tea.advance(dt)
 var cues:=GuardNight.tick(night,dt)
 if is_instance_valid(weather):weather.observe(night.seconds)
 if is_instance_valid(zhuchka_link):zhuchka_link.observe(night,tea.heating,lamp_on,dt)
 for event in cues:
  if is_instance_valid(sound):sound.cue(event)
  match event:
   "warning":
    if GuardWeather.step_heard(night,weather.rain,weather.rumble,night.outside):
     _set_notice("Топот у ограды." if GuardNight.visitor_style(night)=="rush" else "Шаги у ограды.",GOLD)
   "grab":
    if night.outside or GuardWeather.step_heard(night,weather.rain,weather.rumble,night.outside):
     _set_notice("Вор поднял мешок. Перехвати его во дворе!",GOLD)
   "loss":_set_notice("Мешок унесли · −$%d."%GuardNight.PENALTY,Color("#ffcba1"))
   "morning":_begin_morning()
 if is_instance_valid(yard):
  yard.observe(night,dt)
  quiet_paint-=dt
  if quiet_paint<=0.0:
   quiet_paint=.09
   var tone:Color=yard.light_for(night.seconds)
   var transition:float=yard.darkness(night.seconds)
   var toward:Vector3=sky.update_sky(night.seconds)
   sunlight.look_at_from_position(Vector3(toward.x,maxf(3.,toward.y),toward.z*.4),Vector3(0,0,-13))
   var rain:float=weather.rain
   sunlight.light_color=tone.lerp(Color("#829bb5"),rain*.48)
   sunlight.light_energy=lerpf(.92,.31,transition)*(1.-rain*.36)
   sky.apply_cloud_cover(rain)
   ambient.environment.background_color=Color("#7e7670").lerp(Color("#1e334c"),transition)
   ambient.environment.ambient_light_color=Color("#b3c9b0").lerp(tone,.52)
   ambient.environment.ambient_light_energy=lerpf(.67,.46,transition)
   local_darkness=maxf(transition,rain*.38);_apply_booth_light()
   _refresh_watch()
 if not cues.is_empty():_refresh_watch()
 if night.finished:
  if morning_left<0.0:_begin_morning()
  if had_morning:morning_left-=dt
  if morning_left<=0.0:
   receipt_sent=true;_command("morning")
