extends Control
signal closed

const Stage = preload("res://scripts/kitchen/stage.gd")
const Sim = preload("res://scripts/kitchen/simulation.gd")
const Guide = preload("res://scripts/kitchen/recipes.gd")
const FONT = preload("res://assets/ui/front_menu/menu-bold.ttf")
const INK := Color("#fff1cc")
const WATER_RATE_ML := 210.0
const SINK_RANGE := 2.35
const TOUCH_TARGET := 56.0
const INGREDIENTS := {
 "milk":"Молоко","egg":"Яйца","flour":"Мука","sugar":"Сахар","salt":"Соль","oil":"Растительное масло",
 "butter":"Сливочное масло","water":"Вода","chicken":"Курица","potato":"Картофель","carrot":"Морковь",
 "onion":"Лук","noodles":"Вермишель","vermicelli":"Вермишель","pepper":"Чёрный перец","bay":"Лавровый лист","greens":"Зелень",
}
const NAMES := {
 "scales":"Весы","bowl":"Миска","small_bowl":"Малая миска","large_bowl":"Большая миска","pan":"Сковорода","pot":"Кастрюля","pot_lid":"Крышка","lid":"Крышка","counter":"Столешница","burner_pan":"Конфорка","burner_pot":"Конфорка",
 "sink":"Раковина","faucet":"Кран","burner":"Конфорка","fridge":"Холодильник","cabinet":"Шкаф","drawer":"Ящик",
 "rack":"Сушилка","recipe":"Книга рецептов","table":"Обеденный стол","knife":"Нож","board":"Разделочная доска",
 "whisk":"Венчик","ladle":"Половник","spatula":"Лопатка","plate":"Тарелка","soup_bowl":"Суповая тарелка",
 "cup":"Мерный стакан","sponge":"Губка","soap":"Средство для мытья","spoon":"Ложка","teaspoon":"Чайная ложка","fork":"Вилка",
}
const FLUIDS := ["milk","oil","water"]
const STORAGE := ["fridge","cabinet","drawer","cabinet_0","cabinet_3","cabinet_4"]
const PACKAGED := ["milk","flour","sugar","salt","oil","water","noodles","pepper"]
const VESSEL_POSITIONS := ["scales","sink","burner","burner_pan","burner_pot","table","rack","counter"]
var game
var sim
var stage
var sub: SubViewport
var scene: SubViewportContainer
var title_label: Label
var readout: Label
var hint: Label
var tools_row: HFlowContainer
var exact_row: HBoxContainer
var amount: SpinBox
var tilt: HSlider
var cross: Label
var book: PanelContainer
var page_body: RichTextLabel
var focus_id := ""
var holding := ""
var flow_target := ""
var flow_budget := 0.0
var pouring := false
var faucet_fill := ""
var faucet_remaining := 0.0
var faucet_delivered := 0.0
var touch_controls := OS.has_feature("mobile")
var gesture_time:=0.0
var gesture_span:=.36
var gesture_target:=""
var gesture_type:=""
var scale_id := ""
var on_hob: Dictionary = {}
var on_pot := false
var stove_power := 0.0
var stream_on := false
var focus_time := 0.0
var recipe_index := 0
var stick := Vector2.ZERO
var move_index := -1
var move_thumb: Panel
var move_pad: Panel
var look_delta := Vector2.ZERO
var last_touch := Vector2.ZERO
var look_index := -1
var moved_touch := false
var view_entry := Vector2.ZERO
var splash: ColorRect
var closed_already := false
var inactive := false
var age := 0.0
var opened: Dictionary = {}
var grabbed_layer := 0
var grabbed_mask := 0
var held_yaw := 0.0
var held_distance := 0.82
var target_miss_time := 0.0
var hover_enabled := true
var desktop_cursor_active := false
var last_aim_cursor:=Vector2.ZERO
var panel_rect: PanelContainer
var more_panel: PanelContainer
var more_list: VBoxContainer
var audio: Dictionary = {}

func setup(owner, entry: Vector2, existing = null) -> void:
 game=owner
 view_entry=entry
 sim=existing if existing != null else Sim.new()

func _ready() -> void:
 mouse_filter=Control.MOUSE_FILTER_PASS
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 if sim==null:sim=Sim.new()
 scene=SubViewportContainer.new()
 scene.stretch=true
 scene.stretch_shrink=1
 scene.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(scene)
 scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 sub=SubViewport.new()
 sub.own_world_3d=true
 sub.audio_listener_enable_3d=true
 sub.msaa_3d=Viewport.MSAA_2X if OS.has_feature("mobile") else Viewport.MSAA_4X
 sub.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 scene.add_child(sub)
 stage=Stage.new()
 sub.add_child(stage)
 on_hob={"pan":true,"pot":true}
 _mount_foley()
 _make_hud()
 splash=ColorRect.new()
 splash.color=Color("#180f10")
 splash.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(splash)
 splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 create_tween().tween_property(splash,"modulate:a",0.0,0.65)
 _say("Проведи по экрану: наведи прицел и выбери действие." if touch_controls else "WASD: ходить · ПКМ: оглядеться · Наведи курсор · E: действие · Q: отпустить")
 _actions()

func _make_hud() -> void:
 var header := HBoxContainer.new()
 add_child(header)
 header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
 header.offset_left=19;header.offset_right=-19;header.offset_top=12 if touch_controls else 17
 title_label=_label(header,"К У Х Н Я",24)
 title_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 title_label.add_theme_color_override("font_outline_color",Color("352620"))
 title_label.add_theme_constant_override("outline_size",4)
 _button(header,"Рецепты",_toggle_book)
 _button(header,"В дом",cancel)
 var center:=CenterContainer.new()
 add_child(center)
 center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 center.mouse_filter=Control.MOUSE_FILTER_IGNORE
 cross=_label(center,"+",17)
 cross.modulate=Color(1.0,1.0,1.0,0.7)
 cross.add_theme_color_override("font_outline_color",Color("212323"))
 cross.add_theme_constant_override("outline_size",4)
 var panel:=PanelContainer.new()
 panel_rect=panel
 add_child(panel)
 panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
 panel.offset_left=145 if touch_controls else 18;panel.offset_right=-18;panel.offset_bottom=-15
 panel.grow_vertical=Control.GROW_DIRECTION_BEGIN
 panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
 panel.add_theme_stylebox_override("panel",_paper(true))
 var layout:=VBoxContainer.new()
 layout.add_theme_constant_override("separation",4)
 panel.add_child(layout)
 readout=_label(layout,"",17);hint=_label(layout,"",14)
 readout.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 tools_row=HFlowContainer.new()
 tools_row.alignment=FlowContainer.ALIGNMENT_END if touch_controls else FlowContainer.ALIGNMENT_BEGIN
 tools_row.add_theme_constant_override("h_separation",8 if touch_controls else 5)
 tools_row.add_theme_constant_override("v_separation",7 if touch_controls else 4)
 layout.add_child(tools_row)
 exact_row=HBoxContainer.new();layout.add_child(exact_row)
 _label(exact_row,"Порция, г / мл",14)
 amount=SpinBox.new();amount.min_value=0.1;amount.max_value=2000;amount.step=0.1;amount.value=50.0
 amount.custom_minimum_size=Vector2(101 if touch_controls else 96,TOUCH_TARGET if touch_controls else 30)
 exact_row.add_child(amount)
 _label(exact_row,"Наклон",14)
 tilt=HSlider.new();tilt.min_value=-1;tilt.max_value=1;tilt.step=0.01;tilt.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 tilt.custom_minimum_size=Vector2(94,TOUCH_TARGET if touch_controls else 30);exact_row.add_child(tilt)
 _button(exact_row,"↻",func():held_yaw=wrapf(held_yaw+PI*0.25,-PI,PI))
 var distance:=HSlider.new()
 distance.min_value=0.56;distance.max_value=1.18;distance.step=0.01;distance.value=held_distance
 distance.custom_minimum_size=Vector2(92 if touch_controls else 62,TOUCH_TARGET if touch_controls else 30);distance.tooltip_text="Дальность удержания"
 _label(exact_row,"↔",18)
 exact_row.add_child(distance)
 distance.value_changed.connect(func(value:float):held_distance=value)
 if touch_controls:
  move_pad=Panel.new()
  add_child(move_pad)
  move_pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
  move_pad.offset_left=19;move_pad.offset_right=125
  move_pad.offset_top=-121;move_pad.offset_bottom=-15
  move_pad.add_theme_stylebox_override("panel",_paper(true))
  move_pad.self_modulate.a=0.68
  move_pad.gui_input.connect(_pad_input)
  move_thumb=Panel.new();move_pad.add_child(move_thumb)
  move_thumb.size=Vector2(38,38);move_thumb.position=Vector2(34,34)
  move_thumb.mouse_filter=Control.MOUSE_FILTER_IGNORE
  move_thumb.add_theme_stylebox_override("panel",_paper(false))
 more_panel=PanelContainer.new()
 more_panel.custom_minimum_size.x=238
 more_panel.add_theme_stylebox_override("panel",_paper(true))
 add_child(more_panel)
 more_list=VBoxContainer.new()
 more_list.add_theme_constant_override("separation",7)
 more_panel.add_child(more_list)
 more_panel.hide()
 panel_rect.resized.connect(_position_more)
 more_panel.resized.connect(_position_more)
 book=PanelContainer.new()
 add_child(book)
 book.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 book.offset_top=73;book.offset_bottom=-102;book.offset_left=60;book.offset_right=-60
 book.add_theme_stylebox_override("panel",_paper(false))
 var pages:=VBoxContainer.new();book.add_child(pages)
 var tabs:=HBoxContainer.new();pages.add_child(tabs)
 _button(tabs,Guide.TITLES[0],func():_page(0))
 _button(tabs,Guide.TITLES[1],func():_page(1))
 _button(tabs,"Закрыть",_toggle_book)
 page_body=RichTextLabel.new()
 page_body.bbcode_enabled=true;page_body.selection_enabled=false
 page_body.add_theme_font_size_override("normal_font_size",18);page_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
 pages.add_child(page_body)
 _page(0)
 book.hide()

func _pad_input(event:InputEvent) -> void:
 if event is InputEventScreenTouch:
  if event.pressed and move_index<0 and event.index!=look_index:move_index=event.index
  elif not event.pressed and move_index==event.index:
   move_index=-1
   _set_stick(Vector2.ZERO)
 if (event is InputEventScreenDrag or event is InputEventScreenTouch) and move_index==event.index:
  _set_stick(((event.position-move_pad.size*0.5)/42.0).limit_length(1.0))
 move_pad.accept_event()

func _set_stick(axis:Vector2) -> void:
 stick=axis
 if move_thumb!=null:move_thumb.position=(move_pad.size-move_thumb.size)*0.5+axis*37.0

func _paper(dark:bool) -> StyleBoxFlat:
 var s:=StyleBoxFlat.new()
 s.bg_color=Color(0.10,0.055,0.06,0.94) if dark else Color("#402321")
 s.border_color=Color("#9a5d42");s.set_border_width_all(1);s.set_corner_radius_all(10)
 s.content_margin_left=12;s.content_margin_right=12;s.content_margin_top=7;s.content_margin_bottom=7
 return s

func _label(parent:Node, value:String, px:int) -> Label:
 var l:=Label.new();l.text=value;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_font_override("font",FONT);l.add_theme_font_size_override("font_size",px)
 l.add_theme_color_override("font_color",INK);parent.add_child(l);return l

func _button(parent:Node, value:String, fn:Callable) -> Button:
 var b:=Button.new();b.text=value;b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size.y=36
 if touch_controls:b.custom_minimum_size=Vector2(TOUCH_TARGET,TOUCH_TARGET)
 b.add_theme_font_override("font",FONT);b.add_theme_font_size_override("font_size",16 if touch_controls else 14)
 b.add_theme_stylebox_override("normal",_paper(false));b.add_theme_color_override("font_color",INK)
 parent.add_child(b)
 if fn.is_valid():b.pressed.connect(fn)
 return b

func _page(index:int) -> void:
 recipe_index=index
 page_body.text=Guide.PAGES[index]
 page_body.scroll_to_line(0)

func _toggle_book() -> void:
 book.visible=not book.visible
 _play_cue("porcelain",-17.0)
 reset_controls()

func _name(id:String) -> String:
 return str(NAMES.get(id,INGREDIENTS.get(id,id)))

func _data_id(id:String) -> String:
 return "vermicelli" if id=="noodles" else ("cup" if id=="measuring_cup" else id)

func _say(message:String) -> void:
 if hint!=null:hint.text=message

func _vessel(id:String) -> bool:
 return sim.vessels.has(_data_id(id))

func _body(id:String) -> RigidBody3D:
 return stage.get_prop(id) if stage.has_method("get_prop") else null

func _grab(id:String) -> void:
 var obj:=_body(id)
 if obj==null:
  _say("Этот предмет закреплён.")
  return
 if not holding.is_empty():return
 holding=id
 held_yaw=wrapf(obj.global_rotation.y-stage.camera.global_rotation.y,-PI,PI)
 obj.linear_velocity=Vector3.ZERO;obj.angular_velocity=Vector3.ZERO
 obj.set_meta("prior_speed",0.0)
 _play_cue(_material_cue(id),-19.0)
 if scale_id==_data_id(id):scale_id=""
 if on_hob.erase(id):sim.flame(id,0.0)
 if id=="lid" and on_pot:sim.cover("pot",false);on_pot=false
 grabbed_layer=obj.collision_layer;grabbed_mask=obj.collision_mask
 obj.freeze_mode=RigidBody3D.FREEZE_MODE_KINEMATIC
 obj.freeze=true;obj.collision_layer=0;obj.collision_mask=0
 _say("В руках: "+_name(id))
 _actions()

func _drop(target:String) -> void:
 var obj:=_body(holding)
 if obj==null:return
 if target in VESSEL_POSITIONS or (holding=="lid" and target=="pot"):
  var anchor:=target
  if target=="burner" and holding in ["pan","pot"] and stage.position_of("burner_"+holding).is_finite():
   anchor="burner_"+holding
  var point:Vector3=stage.position_of(anchor)
  if point.is_finite():
   var rest:float=stage.support_height(anchor)
   obj.global_position=Vector3(point.x,rest+stage.half_height(obj)+0.014,point.z)
  obj.global_rotation=Vector3(0,stage.camera.global_rotation.y+held_yaw,0)
 if target=="scales" and _vessel(holding):scale_id=_data_id(holding)
 if target.begins_with("burner") and holding in ["pan","pot"]:
  on_hob[holding]=true
  sim.flame(holding,stove_power)
 if holding=="lid" and target=="pot":
  sim.cover("pot",true);on_pot=true
 obj.collision_layer=grabbed_layer;obj.collision_mask=grabbed_mask
 obj.freeze=false
 holding="";flow_target="";tilt.value=0.0
 _stop_fill()
 stage.mark_placement(Vector3.INF)
 _say("Предмет отпущен.")
 _actions()

func _choose(id:String) -> void:
 if focus_id==id:return
 focus_id=id
 stage.focus(id)
 cross.modulate=Color("ffdf9a") if not id.is_empty() else Color(1.0,1.0,1.0,0.65)
 if not flow_target.is_empty() and _data_id(id)!=flow_target:flow_target=""
 if not _at_sink(id):_stop_fill()
 _actions()

func _action(label:String, action:Callable) -> void:
 _button(tools_row,label,action)

func _actions() -> void:
 if tools_row==null:return
 more_panel.hide()
 for group:Container in [tools_row,more_list]:
  for old:Node in group.get_children():
   group.remove_child(old);old.queue_free()
 var id:=focus_id
 var dest:=_data_id(id)
 var src:=_data_id(holding)
 exact_row.visible=not holding.is_empty()
 if not holding.is_empty():
  if id in VESSEL_POSITIONS or (holding=="lid" and id=="pot"):_action("Поставить",func():_drop(id))
  else:_action("Отпустить",func():_drop(""))
  if holding in PACKAGED and not opened.has(holding):
   _action("Открыть",func():opened[holding]=true;_play_cue("porcelain",-21.0);_say("Упаковка открыта.");_actions())
  elif _vessel(id) and id!=holding:
   if holding=="egg":_action("Разбить яйцо",func():_play_cue("egg_crack");_add(dest,"egg",50.0))
   elif INGREDIENTS.has(holding):
    if holding in FLUIDS or holding in ["flour","salt","sugar","noodles","pepper"]:
     _action("Лить / сыпать",func():_toggle_flow(dest))
    else:_action("Добавить порцию",func():_add(dest,src,amount.value))
   elif holding in ["whisk","spoon","fork","teaspoon"]:
    _action("Перемешать",func():sim.stir(dest,0.22);_gesture(dest,"stir");_play_cue("porcelain",-13.0))
   elif holding=="ladle":
    _action("Зачерпнуть",func():_transfer(dest,"ladle"))
    _action("Вылить",func():_transfer("ladle",dest))
    if id=="pot":_action("Вынуть курицу",func():_lift_chicken())
   elif holding=="spatula" and id=="pan":
    _action("Перевернуть",func():_flip())
    _action("На тарелку",func():_transfer("pan","plate"))
   elif holding=="sponge":
    _action("Помыть",func():_wash(dest))
   elif _vessel(holding):
    _action("Перелить / переложить",func():_transfer(src,dest))
  if holding=="knife" and _vessel(id):
   _action("Нарезать",func():_prepare(dest,"chop"))
   _action("Очистить",func():_prepare(dest,"peel"))
  if _vessel(holding) and _at_sink(id):
   _action("Остановить набор" if not faucet_fill.is_empty() else "Набрать воды",func():_fill(src))
   _action("Слить",func():_drain_sink(src))
   _action("Промыть",func():_prepare(src,"wash"))
 else:
  if _body(id)!=null:_action("Взять",func():_grab(id))
  if id in STORAGE:_action("Открыть / закрыть",func():stage.toggle_storage(id);_play_cue("metal",-19.0))
  if id=="scales" and not scale_id.is_empty():_action("Тара",func():sim.tare(scale_id))
  if id.begins_with("burner"):
   _action("Пламя −",func():_heat(-0.25));_action("Пламя +",func():_heat(0.25))
  if id=="recipe":_action("Читать",_toggle_book)
  if _vessel(id):
   if id=="board" and sim.mass("board")>0.0:
    _action("С доски в суп",func():_transfer_all("board","pot"))
    _action("С доски на сковороду",func():_transfer_all("board","pan"))
   if id=="pan" and sim.vessels.pan.pancakes.is_empty() and sim.mass("pan")>0.0:
    _action("Зажарку в суп",func():_transfer_all("pan","pot"))
   if id=="pot":_action("Снять пену",func():sim.skim("pot",0.5))
   if id in ["plate","soup_bowl"]:_action("Попробовать",func():_taste(dest))
 if _at_sink(id):_action("Закрыть кран" if stream_on else "Открыть кран",_tap_water)
 _pack_touch_actions()
 _refresh()

func _pack_touch_actions()->void:
 var buttons:=tools_row.get_children()
 if not touch_controls or buttons.size()<=3:return
 for i in range(2,buttons.size()):
  var button:=buttons[i] as Button
  if button.text.ends_with("кран"):continue
  button.reparent(more_list,false)
  button.pressed.connect(more_panel.hide)
 if more_list.get_child_count()>0:
  _button(tools_row,"Ещё · %d"%more_list.get_child_count(),func():
   more_panel.visible=not more_panel.visible
   _position_more.call_deferred())

func _position_more()->void:
 if not is_instance_valid(more_panel) or not more_panel.visible:return
 more_panel.position=Vector2(size.x-more_panel.size.x-18,maxf(78.0,panel_rect.position.y-more_panel.size.y-8))

func _flip() -> void:
 if sim.flip("pan"):_gesture("pan","flip");_play_cue("metal",-13.0);_say("Перевёрнут! Теперь жарится вторая сторона.")
 else:_say("Низ ещё не схватился. Блин пока не переворачивается.")

func _prepare(id:String, action:String) -> void:
 if action=="wash" and not stream_on:
  _say("Сначала открой кран.")
  return
 var changed:=false
 for ingredient:String in sim.contents(id):
  changed=sim.prepare(id,ingredient,action) or changed
 if changed and action in ["chop","peel"]:_gesture(id,"chop");_play_cue("chop")
 _say("Готово." if changed else "В этой ёмкости нечего обработать.")

func _add(id:String, ingredient:String, grams:float) -> void:
 var inserted:float=sim.add(id,ingredient,grams)
 _say("%s: %.1f г → %s"%[_name(ingredient),inserted,_name(id)] if inserted>0.0 else "Не помещается.")

func _transfer(src:String, dst:String) -> void:
 var moved:float=sim.transfer(src,dst,amount.value)
 if moved>0.0:_play_cue("pour")
 _say("%s → %s · %.1f мл"%[_name(src),_name(dst),moved] if moved>0.0 else "Перелить или переложить нечего.")

func _transfer_all(src:String, dst:String) -> void:
 var moved:float=sim.transfer(src,dst,sim.volume(src))
 _say("%s → %s · %.1f мл"%[_name(src),_name(dst),moved] if moved>0.0 else "Переложить нечего.")
 _actions()

func _lift_chicken() -> void:
 var parts:Array=sim.vessels.pot.parts
 for index in range(parts.size()):
  if parts[index].ingredient!="chicken":continue
  if sim.transfer_piece("pot","board",index):
   _say("Курица на доске. Теперь можно нарезать.")
   return
 _say("Курицу не удалось подцепить.")

func _toggle_flow(id:String) -> void:
 flow_target="" if flow_target==id else id
 flow_budget=amount.value
 if not flow_target.is_empty():
  _say("Наклони тару. Чем сильнее, тем быстрее подача.")
 else:_say("Подача остановлена.")

func _heat(change:float) -> void:
 stove_power=clampf(stove_power+change,0.0,1.0)
 stage.set_appliance("burner",stove_power)
 for id:String in on_hob:sim.flame(id,stove_power)
 _say("Пламя: %d%%"%roundi(stove_power*100.0))

func _at_sink(id:String)->bool:
 return id in ["sink","faucet"]

func _tap_water() -> void:
 stream_on=not stream_on
 if not stream_on:_stop_fill()
 stage.set_faucet(stream_on)
 _actions()

func _stop_fill() -> void:
 faucet_fill=""
 faucet_remaining=0.0

func _fill(id:String) -> void:
 if not faucet_fill.is_empty():
  _stop_fill()
  _say("Набор остановлен.")
  _actions()
  return
 if not _at_sink(focus_id) or not sim.vessels.has(id) or _data_id(holding)!=id or _body(holding)==null:return
 if stage.camera.global_position.distance_to(stage.position_of("faucet_lip"))>SINK_RANGE:
  _say("Подойди ближе к крану.");return
 if not stream_on:
  stream_on=true
  stage.set_faucet(true)
 flow_target=""
 faucet_fill=id
 faucet_remaining=amount.value
 faucet_delivered=0.0
 _say("Посуда под струёй. Набираем %.0f мл."%faucet_remaining)
 _actions()

func _faucet_tick(delta:float) -> void:
 var exit_point:=Vector3.INF
 if not faucet_fill.is_empty():
  var obj:=_body(holding)
  if not stream_on or obj==null or book.visible or _data_id(holding)!=faucet_fill or not _at_sink(focus_id) or stage.camera.global_position.distance_to(stage.position_of("faucet_lip"))>SINK_RANGE:
   _stop_fill()
   _actions()
  elif obj.global_position.distance_to(stage.faucet_hold(obj))<.075:
   exit_point=obj.global_position+Vector3.UP*minf(stage.half_height(obj)*.50,.065)
   var requested:=minf(WATER_RATE_ML*delta,faucet_remaining)
   if requested>.0001:
    var accepted:float=sim.fill_water(faucet_fill,requested)
    faucet_remaining-=accepted
    faucet_delivered+=accepted
    var full:=accepted+.0001<requested
    if full or faucet_remaining<=.005:
     var served:=faucet_delivered
     _stop_fill()
     _say(("Посуда полная. " if full else "")+"Набрано %.0f мл."%served)
     _actions()
 stage.set_faucet(stream_on,exit_point)

func _pour_tick(delta:float) -> void:
 var obj:=_body(holding) if not holding.is_empty() else null
 var lean:=absf(obj.global_rotation.z)/1.35 if obj!=null else 0.0
 if book.visible or flow_target.is_empty() or obj==null or absf(tilt.value)<=.22 or lean<=.22:
  stage.set_pour()
  pouring=false
  return
 var rate:=3.5 if holding in ["salt","pepper"] else 120.0
 var kind:=_data_id(holding)
 var density:=Sim.density(kind) if holding in FLUIDS else 1.0
 var requested:=minf(rate*delta*minf(lean,absf(tilt.value)),flow_budget)
 var target:Vector3=stage.position_of(flow_target)
 if not target.is_finite() or stage.camera.global_position.distance_squared_to(target)>9.0:
  flow_target="";stage.set_pour();pouring=false
  return
 var accepted:float=sim.add(flow_target,kind,requested*density)/density
 flow_budget-=accepted
 if accepted>.0001:
  var target_obj:=_body(flow_target)
  var height:float=stage.half_height(target_obj)*.65 if target_obj!=null else .035
  stage.set_pour(obj,target+Vector3.UP*height,holding,minf(lean,absf(tilt.value)),signf(tilt.value))
  if not pouring:
   if audio.has("pour"):audio["pour"].global_position=target
   _play_cue("pour")
  pouring=true
 if accepted+.0001<requested or flow_budget<=.005:
  _say("Ёмкость заполнена." if accepted+.0001<requested else "Порция закончилась.")
  flow_target=""
  pouring=false
  if accepted<=.0001:stage.set_pour()

func _drain_sink(id:String)->void:
 _stop_fill()
 var drained:float=sim.drain(id,amount.value)
 _say("Слито %.0f мл."%drained if drained>.01 else "Нечего сливать.")
 _actions()

func _wash(id:String) -> void:
 if not stream_on:
  _say("Сначала открой кран.")
  return
 sim.wash(id,1.0)
 _say("Промыта "+_name(id))

func _taste(id:String) -> void:
 if sim.mass(id)<=0.01:
  _say("На тарелке пусто.")
  return
 var result:Dictionary=sim.quality(id)
 sim.eat(id)
 _say(str(result.get("text","")))
 _actions()

func _refresh() -> void:
 var info:=""
 if _vessel(focus_id):
  var key:=_data_id(focus_id)
  var row:Dictionary=sim.vessels[key]
  info="   ·   %d г / %d мл   ·   %.0f °C"%[roundi(sim.mass(key)),roundi(sim.volume(key)),float(row.get("temp",22.0))]
 if focus_id=="scales" and not scale_id.is_empty():info="   ·   %+.1f г"%sim.scale_grams(scale_id)
 if focus_id.begins_with("burner"):info="   ·   %d%%"%roundi(stove_power*100.0)
 if focus_id=="faucet":info="   ·   "+("Открыт" if stream_on else "Закрыт")
 var held:=""
 if not holding.is_empty():
  held="   /   В руках: "+_name(holding)
  if _at_sink(focus_id) and _vessel(holding):
   held+=" · %.0f мл"%sim.volume(_data_id(holding))
   if not faucet_fill.is_empty():held+=" (набор %.0f / %.0f)"%[faucet_delivered,faucet_delivered+faucet_remaining]
 readout.text=(_name(focus_id) if not focus_id.is_empty() else "Осмотр кухни")+info+held

func _gesture(target:String, action:String)->void:
 gesture_target=target;gesture_type=action
 gesture_span=.42 if action=="stir" else .29
 gesture_time=gesture_span

func _process(delta:float) -> void:
 if inactive or closed_already:return
 age+=delta
 gesture_time=maxf(0.0,gesture_time-delta)
 if not book.visible:
  if not holding.is_empty():
   var obj:=_body(holding)
   if obj!=null and stage.camera!=null:
    var cam:Camera3D=stage.camera
    var dest:Vector3=stage.safe_hold(held_distance,obj)
    if not faucet_fill.is_empty():dest=stage.faucet_hold(obj)
    elif not flow_target.is_empty():
     var lip:Vector3=stage.position_of(flow_target)
     if lip.is_finite() and cam.global_position.distance_squared_to(lip)<9.0:
      var yaw:=cam.global_rotation.y+held_yaw
      var sideways:=Vector3(cos(yaw),0.0,-sin(yaw))
      dest=lip-sideways*(.10*signf(tilt.value))+Vector3.UP*(stage.half_height(obj)+0.16)
    var rotation:=Vector3(0.0,cam.global_rotation.y+held_yaw,-tilt.value*1.35 if faucet_fill.is_empty() else 0.0)
    if gesture_time>0.0 and str(focus_id)==gesture_target:
     var target:Vector3=stage.position_of(gesture_target)
     var phase:=1.0-gesture_time/gesture_span
     var pulse:=sin(phase*PI)
     if target.is_finite():
      var touch:=target+Vector3.UP*.13
      if gesture_type=="chop":touch+=Vector3.UP*absf(sin(phase*TAU))*.068
      elif gesture_type=="stir":touch+=Vector3(cos(phase*TAU)*.057,0,sin(phase*TAU)*.057)
      else:rotation.z+=pulse*.78
      dest=dest.lerp(touch,pulse)
    obj.global_position=obj.global_position.lerp(dest,1.0-exp(-delta*19.0))
    obj.global_rotation=Vector3(lerp_angle(obj.global_rotation.x,rotation.x,1.0-exp(-delta*22.0)),lerp_angle(obj.global_rotation.y,rotation.y,1.0-exp(-delta*22.0)),lerp_angle(obj.global_rotation.z,rotation.z,1.0-exp(-delta*22.0)))
   var marker:=Vector3.INF
   if focus_id in VESSEL_POSITIONS or (holding=="lid" and focus_id=="pot"):
    var anchor: String= "burner_"+holding if focus_id=="burner" and holding in ["pan","pot"] else focus_id
    marker=stage.position_of(anchor)
    if marker.is_finite():marker.y=stage.support_height(anchor)+.009
   stage.mark_placement(marker)
   if holding=="pan" and absf(tilt.value)>0.05:sim.spread("pan",Vector2(tilt.value,0),delta)
 _pour_tick(delta)
 _faucet_tick(delta)
 sim.tick(delta*8.0)
 focus_time+=delta
 if focus_time>0.15:
  _refresh()
  for id:String in on_hob.keys():
   var station:Vector3=stage.position_of("burner_"+id)
   var body:=_body(id)
   if station.is_finite() and (body==null or body.global_position.distance_squared_to(station)>0.42*0.42):
    on_hob.erase(id)
    sim.flame(id,0.0)
  stage.set_appliance("steam",float(sim.vessels.pot.steam))
  stage.set_appliance("smoke",maxf(float(sim.vessels.pan.smoke),float(sim.vessels.pot.smoke)))
  _update_foley()
  if stage.has_method("set_food"):
   for id:String in ["bowl","small_bowl","large_bowl","pan","pot","plate","cup","ladle","soup_bowl","board"]:
    stage.set_food(id,sim.vessels[id])
  focus_time=0.0

func _physics_process(delta:float) -> void:
 if inactive or book==null or book.visible or stage==null or closed_already:return
 var direction:=stick
 direction+=Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
 stage.move_camera(direction.limit_length(1.0),look_delta,delta)
 look_delta=Vector2.ZERO
 if not hover_enabled or more_panel.visible:return
 var cursor_mode:=desktop_cursor_active and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not touch_controls
 cross.visible=not cursor_mode
 var point:=last_aim_cursor if cursor_mode else size*0.5
 if cursor_mode and panel_rect.get_rect().has_point(point):return
 # A small centre reticle allowance helps finger aiming; never select through the first physical obstacle.
 var id:=_aim(point,not cursor_mode)
 if id.is_empty():
  target_miss_time+=delta
  if target_miss_time>=0.105:_choose("")
 else:
  target_miss_time=0.0
  _choose(id)

func _aim(point:Vector2, assisted:=false) -> String:
 if sub==null or size.x<=0 or size.y<=0 or sub.size.x<2 or not Rect2(Vector2.ZERO,size).has_point(point):return ""
 return str(stage.aim(point*Vector2(sub.size)/size,assisted))

func _gui_input(event:InputEvent) -> void:
 if inactive or book.visible or closed_already:return
 if event is InputEventMouseMotion and event.device!=-1:
  desktop_cursor_active=true
  last_aim_cursor=event.position
  if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):look_delta+=event.relative
 elif event is InputEventScreenTouch:
  desktop_cursor_active=false
  if event.pressed and look_index<0 and event.index!=move_index:
   look_index=event.index;last_touch=event.position;moved_touch=false
  elif not event.pressed and event.index==look_index:look_index=-1
 elif event is InputEventScreenDrag and event.index==look_index:
  if event.position.distance_squared_to(last_touch)>15.0:moved_touch=true
  if moved_touch:look_delta+=event.relative

func _input(event:InputEvent) -> void:
 # Keep cursor coordinates fresh over the HUD without treating a widget as world input.
 if event is InputEventMouseMotion and event.device!=-1 and not inactive and not closed_already:
  last_aim_cursor=get_global_transform_with_canvas().affine_inverse()*event.position

func _unhandled_key_input(event:InputEvent) -> void:
 if inactive or book.visible or more_panel.visible or closed_already:return
 if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_E:
  var choices:=tools_row.get_children()
  if not choices.is_empty():
   var choice:Button=choices[0]
   if choices.size()>1 and choice.text in ["Отпустить","Поставить"]:choice=choices[1]
   choice.pressed.emit()
 elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_Q and not holding.is_empty():
  _drop("")

func _mount_foley() -> void:
 var effects:Dictionary={"faucet":"faucet","boil":"pot","sizzle":"pan","smoke":"pan",
  "chop":"board","egg_crack":"bowl","porcelain":"table","metal":"burner","pour":"scales"}
 for id:String in effects:
  var path:="res://assets/kitchen/audio/%s.ogg"%id
  if not ResourceLoader.exists(path):continue
  var stream:AudioStream=load(path)
  if stream is AudioStreamOggVorbis:stream.loop=id in ["faucet","boil","sizzle","smoke"]
  var cue:=AudioStreamPlayer3D.new()
  cue.stream=stream;cue.unit_size=2.0;cue.max_distance=7.0;cue.max_polyphony=2
  cue.bus=&"SFX" if AudioServer.get_bus_index(&"SFX")>=0 else &"Master"
  stage.add_child(cue)
  var spot:Vector3=stage.position_of(effects[id])
  if spot.is_finite():cue.global_position=spot
  audio[id]=cue
 stage.prop_impact.connect(_impact_sound)

func _material_cue(id:String) -> String:
 return "metal" if id in ["pot","pan","lid","knife","spoon","fork","ladle","whisk","teaspoon"] else "porcelain"

func _impact_sound(id:String, speed:float, spot:Vector3) -> void:
 if INGREDIENTS.has(id) or id in ["sponge","soap"]:return
 var effect:=_material_cue(id)
 if audio.has(effect):
  var player:AudioStreamPlayer3D=audio[effect]
  player.global_position=spot
 _play_cue(effect,clampf(-18.0+speed*3.0,-17.0,-6.0))

func _sound_allowed() -> bool:
 return not inactive and not closed_already and (game==null or not game.sound.muted)

func _play_cue(id:String, db:float=-8.0) -> void:
 if not audio.has(id) or not _sound_allowed():return
 var cue:AudioStreamPlayer3D=audio[id]
 cue.volume_db=db;cue.pitch_scale=randf_range(0.94,1.06);cue.play()

func _update_loop(id:String, strength:float, prop:String) -> void:
 if not audio.has(id):return
 var cue:AudioStreamPlayer3D=audio[id]
 var spot:Vector3=stage.position_of(prop)
 if spot.is_finite():cue.global_position=spot
 if strength<0.065 or not _sound_allowed():
  if cue.playing:cue.stop()
  return
 cue.volume_db=-9.0+linear_to_db(clampf(strength,0.065,1.0))
 if not cue.playing:cue.play()

func _update_foley() -> void:
 _update_loop("faucet",1.0 if stream_on else 0.0,"faucet")
 _update_loop("boil",float(sim.vessels.pot.boiling),"pot")
 _update_loop("sizzle",float(sim.vessels.pan.sizzle),"pan")
 _update_loop("smoke",float(sim.vessels.pan.smoke),"pan")

func reset_controls() -> void:
 _set_stick(Vector2.ZERO)
 look_delta=Vector2.ZERO;look_index=-1;move_index=-1
 flow_target="";moved_touch=false;gesture_time=0.0;pouring=false
 _stop_fill()
 if is_instance_valid(stage):
  stage.set_pour()
  stage.set_faucet(stream_on)
 _actions()

func set_focused(value:bool) -> void:
 inactive=not value
 reset_controls()
 if inactive:
  for cue:AudioStreamPlayer3D in audio.values():cue.stop()

func cancel() -> void:
 if more_panel.visible:
  more_panel.hide();return
 if book.visible:
  _toggle_book();return
 if closed_already:return
 closed_already=true
 for cue:AudioStreamPlayer3D in audio.values():cue.stop()
 reset_controls()
 if not holding.is_empty():_drop("")
 for id:String in on_hob:sim.flame(id,0.0)
 closed.emit()
