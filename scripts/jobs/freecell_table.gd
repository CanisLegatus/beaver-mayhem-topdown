extends Control
## FreeCell on the guard's actual felt table. Input is projected into the
## same viewport as the 3D cards; there is no second flat card layout.
const Rules=preload("res://scripts/jobs/freecell.gd")
const GuardNight=preload("res://scripts/jobs/guard_night.gd")
const GuardYard=preload("res://scripts/jobs/guard_yard.gd")
const GuardTea=preload("res://scripts/jobs/guard_tea.gd")
const GuardSky=preload("res://scripts/jobs/guard_sky.gd")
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
var lamp_button:Button
var lamp_on:=true
var board_space:Node3D
var booth_roof:Node3D
var tea
var sky
var tea_button:Button
var drink_button:Button

func board_world(at:Vector3)->Vector3:
 return at if night.is_empty() else BOARD_ORIGIN+BOARD_SCALE*at

func board_view_size()->float:
 return 6.05 if night.is_empty() else 6.05*BOARD_SCALE

func setup(s:Dictionary,callback:Callable,low:bool)->void:
 state=s;dispatch=callback;low_quality=low;night=s.get("night",{})
 size=S
 _build_scene()
 _build_controls()
 _redraw_cards(false)
 if night.is_empty():
  _set_notice("Тап по карте, затем по месту назначения. Один палец — два касания.",AQUA)
 else:
  if ResourceLoader.exists(SOUND_PATH):
   var layer:Variant=load(SOUND_PATH)
   if layer is Script and layer.can_instantiate():
    sound=layer.new();add_child(sound);sound.setup(self)
    tea.enable_audio(func():return not night.finished and sound._available(),func():return night.outside,func():return sound.one_shot.playing)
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
 var eye_window:=Vector3(0,1.495,-4.015)
 window_transform=Transform3D(Basis.looking_at(Vector3(0,.78,-11.2)-eye_window,Vector3.UP),eye_window)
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
  for x in [-4.85,4.85]:
   for z in [-2.64,2.64]:_box(space,Vector3(x,.28,z),Vector3(.25,.68,.25),rail)
  _box(space,Vector3(0,.68,.15),Vector3(11.25,.25,6.1),wood)
  _box(space,Vector3(-6.05,.51,-1.7),Vector3(.82,1.02,1.12),rail)
  _box(space,Vector3(-6.05,1.08,-1.7),Vector3(.52,.13,.61),brass)
  _box(space,Vector3(6.05,.52,-1.21),Vector3(.90,1.04,1.03),wood)
  _box(space,Vector3(6.05,1.07,-1.21),Vector3(.63,.10,.65),brass)
  _box(space,Vector3(6.13,1.3,-1.22),Vector3(.08,.47,.08),brass)
  _box(space,Vector3(5.97,1.51,-1.24),Vector3(.55,.14,.48),rail)
 else:
  space.add_child(preload("res://assets/jobs/guard/keeper-window.glb").instantiate())
  booth_roof=preload("res://assets/jobs/guard/keeper-roof.glb").instantiate()
  space.add_child(booth_roof);booth_roof.hide()
  yard=GuardYard.new();space.add_child(yard);yard.setup(not low_quality)
  tea=GuardTea.new();space.add_child(tea);tea.setup()
  sky=GuardSky.new();space.add_child(sky);sky.setup()
 _box(board_space,Vector3(0,.80,.15),Vector3(10.67,.045,5.78),felt)
 for z in [-2.74,3.03]:_box(board_space,Vector3(0,.841,z),Vector3(10.88,.085,.10),brass)
 for x in [-5.3,5.3]:_box(board_space,Vector3(x,.842,.15),Vector3(.10,.09,5.82),brass)
 var key:=DirectionalLight3D.new();space.add_child(key)
 key.rotation_degrees=Vector3(-64,-22,0);key.light_color=Color("#ffdea2");key.light_energy=.78
 key.shadow_enabled=not low_quality;sunlight=key
 var lamp:=OmniLight3D.new();lamp.position=Vector3(5.97,1.42,-1.24) if night.is_empty() else Vector3(-.635,1.118,-4.080)
 lamp.light_color=Color("#ffbc79");lamp.light_energy=.82;lamp.omni_range=7.9 if night.is_empty() else 1.65
 space.add_child(lamp);shed_light=lamp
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
  var plastic:=_mat("#273b2f")
  var alarm:=Node3D.new();alarm.position=Vector3(-4.83,1.03,-3.22);board_space.add_child(alarm)
  _box(alarm,Vector3.ZERO,Vector3(.92,.44,.49),plastic)
  _box(alarm,Vector3(0,.13,.259),Vector3(.74,.20,.045),rail)
  _box(alarm,Vector3(-.25,.25,0),Vector3(.17,.082,.14),brass)
  _box(alarm,Vector3(.25,.25,0),Vector3(.17,.082,.14),brass)
  alarm_face=_text(alarm,Vector3(0,.135,.289),"20:00",Color("#bbed89"),.00215)
  alarm_face.rotation_degrees.x=-22.0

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
 _label("СОЛИТЕР",Rect2(16,3,155,42),27,GOLD)
 if night.is_empty():_label("БУДКА ОХРАНЫ",Rect2(170,5,170,39),15,AQUA)
 else:shift_countdown=_label("",Rect2(167,5,161,39),15,AQUA)
 status=_label("",Rect2(350,4,375,42) if night.is_empty() else Rect2(329,4,201,42),17,PAPER)
 book_button=_button("Правила",Rect2(728,2,101,48),func():_command("manual"))
 back_button=_button("К смене",Rect2(836,2,108,48),func():_command("back"))
 if not night.is_empty():
  lamp_button=_button("Свет",Rect2(534,2,50,48),_toggle_lamp)
  lamp_button.tooltip_text="Настольная лампа"
  view_button=_button("Во двор",Rect2(588,2,132,48),func():_set_view(not night.outside))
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
  dogs_button=_button("Собаки",Rect2(16,488,229,48),func():_intercept("dogs"))
  noise_button=_button("Предупредить",Rect2(253,488,189,48),func():_intercept("bang"))

func _ensure_card(card:int)->MeshInstance3D:
 var n:MeshInstance3D=card_nodes.get(card)
 if is_instance_valid(n):return n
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
 status.text="В домах %d/52 · Ходы %d"%[Rules.count_home(state),state.moves]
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
 var id:int=-2
 var pressed:bool=false
 var at:Vector2
 if event is InputEventScreenTouch:
  id=event.index;pressed=event.pressed;at=event.position
  if event.canceled:down.erase(id);table_hit.accept_event();return
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION:
  id=-1;pressed=event.pressed;at=event.position
 else:return
 if pressed:down[id]=at
 elif down.has(id):
  var start:Vector2=down[id]
  down.erase(id)
  var delta:=at-start
  if not night.is_empty() and not night.finished:
   if night.outside:
    if delta.y>70.0 and absf(delta.y)>absf(delta.x):_set_view(false)
    table_hit.accept_event();return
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
 if busy or state.done or (not night.is_empty() and (night.outside or night.finished)):return
 if pos.x<0:
  selected=Vector2i(-1,-1);hint_to=-1;_redraw_cards(false);return
 if selected.x>=0 and selected.x!=pos.x:
  var result:=Rules.move(state,selected.x,selected.y,pos.x)
  if result.ok:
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


func _set_view(outside:bool,animate:=true)->void:
 if night.is_empty() or (night.finished and animate):return
 night.outside=outside;selected=Vector2i(-1,-1);hint_to=-1
 down.clear()
 var goal:=window_transform if outside else table_transform
 if is_instance_valid(camera_tween):camera_tween.kill()
 if is_instance_valid(booth_roof) and not outside:booth_roof.hide()
 if animate:
  camera_tween=create_tween()
  camera_tween.tween_property(table_hit,"modulate:a",.67,.075)
  camera_tween.tween_callback(_set_guard_lens.bind(outside))
  camera_tween.tween_property(camera,"transform",goal,.37).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
  camera_tween.parallel().tween_property(table_hit,"modulate:a",1.,.22)
  if outside and is_instance_valid(booth_roof):camera_tween.tween_callback(booth_roof.show)
 else:
  _set_guard_lens(outside)
  camera.transform=goal
  if is_instance_valid(booth_roof):booth_roof.visible=outside
  table_hit.modulate.a=1.0
 if is_instance_valid(sound):sound.outside(outside)
 _redraw_cards(false)
 _set_notice("Двор полигона. Свайп вниз вернёт к столу." if outside else "Свайп вверх с пустого участка стола: посмотреть во двор.",AQUA)
 _refresh_watch()

func _set_guard_lens(outside:bool)->void:
 # The same camera and World3D shift from board-projection to a natural
 # eye-height view through the real wall aperture. No second yard is loaded.
 camera.projection=Camera3D.PROJECTION_PERSPECTIVE if outside else Camera3D.PROJECTION_ORTHOGONAL
 camera.fov=56.0
 camera.near=.025
 camera.size=board_view_size()

func _tea_action()->void:
 if not is_instance_valid(tea) or night.finished or night.outside:return
 tea.act();_refresh_watch()

func _pick_drink()->void:
 if not is_instance_valid(tea) or night.finished or night.outside:return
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

func _toggle_lamp()->void:
 if night.is_empty() or night.finished or night.outside:return
 lamp_on=not lamp_on
 shed_light.visible=lamp_on
 lamp_button.modulate=Color.WHITE if lamp_on else Color("#a5a198")
 _set_notice("Настольная лампа включена." if lamp_on else "Настольная лампа выключена.",GOLD)

func _alarm()->void:
 if night.is_empty():return
 _set_notice("Будильник %s · %d/52 карт: $%d · штраф $%d · итог $%d."%[GuardNight.clock(night),GuardNight.earned_cards(state),GuardNight.gross(state),night.lost*GuardNight.PENALTY,GuardNight.pay(state)],GOLD)

func _intercept(action:String)->void:
 if night.is_empty() or not GuardNight.intercept(night,action):return
 if is_instance_valid(sound):sound.cue(action)
 _set_notice("Собаки спугнули вора." if action=="dogs" else "Предупредительный сигнал: вор отступает.",AQUA)
 _refresh_watch()

func _refresh_watch()->void:
 if night.is_empty() or not is_instance_valid(view_button):return
 var available:bool=GuardNight.active(night) and night.outside and not night.finished
 var cooldown:=ceili(night.dogs)
 var caption_view:="К столу" if night.outside else "Во двор"
 if view_button.text!=caption_view:view_button.text=caption_view
 dogs_button.visible=night.outside
 dogs_button.disabled=not available or cooldown>0
 var caption_dogs:="Собаки · %d с"%cooldown if cooldown>0 else "Собаки"
 if dogs_button.text!=caption_dogs:dogs_button.text=caption_dogs
 noise_button.visible=night.outside
 noise_button.disabled=not available or cooldown<=0
 for b:Button in [undo_button,hint_button,stack_button,reset_button,new_button]:b.visible=not night.outside
 tea_button.visible=not night.outside
 drink_button.visible=tea_button.visible
 lamp_button.visible=tea_button.visible
 lamp_button.disabled=night.finished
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
 var clock:=GuardNight.clock(night)
 if alarm_label!=clock:
  alarm_label=clock;alarm_face.text=clock
 var left:=maxi(0,ceili(GuardNight.DURATION-night.seconds))
 var count:="До 09:00 · %02d:%02d"%[left/60,left%60]
 if shift_countdown.text!=count:shift_countdown.text=count
 var caption:="%s  ·  %d%%  ·  %d/%d  ·  $%d"%[clock,GuardNight.percent(state),GuardNight.LOT-night.lost,GuardNight.LOT,GuardNight.pay(state)]
 if status.text!=caption:status.text=caption
 if clock_button.tooltip_text!=clock:clock_button.tooltip_text=clock

func _begin_morning()->void:
 if morning_left>=0.0 or receipt_sent:return
 morning_left=1.10
 _set_notice("09:00 · Смена окончена. Собрано %d/52, за потерянный мешок −$%d."%[GuardNight.earned_cards(state),GuardNight.PENALTY],GOLD)
 _refresh_watch()

func _process(dt:float)->void:
 if night.is_empty() or receipt_sent or not is_visible_in_tree():return
 var had_morning:bool=night.finished
 if is_instance_valid(tea) and not had_morning:tea.advance(dt)
 var cues:=GuardNight.tick(night,dt)
 for event in cues:
  if is_instance_valid(sound):sound.cue(event)
  match event:
   "warning":_set_notice("Шорох у ограды. Кто-то идёт к мешкам.",GOLD)
   "grab":_set_notice("Вор поднял мешок. Перехвати его во дворе!",GOLD)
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
   sunlight.light_color=tone;sunlight.light_energy=lerpf(.92,.31,transition)
   ambient.environment.background_color=Color("#7e7670").lerp(Color("#1e334c"),transition)
   ambient.environment.ambient_light_color=Color("#b3c9b0").lerp(tone,.52)
   ambient.environment.ambient_light_energy=lerpf(.67,.46,transition)
   shed_light.light_energy=lerpf(.62,1.32,transition)
   _refresh_watch()
 if not cues.is_empty():_refresh_watch()
 if night.finished:
  if morning_left<0.0:_begin_morning()
  if had_morning:morning_left-=dt
  if morning_left<=0.0:
   receipt_sent=true;_command("morning")
