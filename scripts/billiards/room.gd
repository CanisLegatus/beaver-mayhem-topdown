extends Control
const FullFrame=preload("res://scripts/systems/full_frame.gd")
signal closed

const Physics=preload("res://scripts/billiards/physics.gd")
const Rules=preload("res://scripts/billiards/rules.gd")
const Stage=preload("res://scripts/billiards/stage.gd")
const FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")
const OPPONENTS=["Тихий Боб","Бармен Кедр","Маэстро Зуб"]
const MINIMUM=[5,20,50]
const STRENGTH=[0.26,0.58,0.92]
const GOLD=Color("#ffe6b0")
const JADE=Color("#72dfb4")
const TARGET_WINDOW:=.085
const TIMING_TRAVEL:=1.23
# The project renders a nominal 960 × 540 canvas. This gives a 48 px hit
# target at our 640 × 360 compact-landscape reference, not a dp guarantee.
const TOUCH_TARGET:=72.0
const TOUCH_GAP:=9


class StrokeMeter extends Control:
 var target:=.48
 var marker:=0.0
 var running:=false
 func _draw()->void:
  var left:=14.0
  var width:=maxf(1.0,size.x-28.0)
  var y:=size.y*.57
  draw_style_box(_rounded(Color("#10151b"),5),Rect2(left,y-5.0,width,10.0))
  var start:=left+width*maxf(0.0,target-TARGET_WINDOW)
  var end:=left+width*minf(1.0,target+TARGET_WINDOW)
  draw_style_box(_rounded(Color("#2e9a80"),4),Rect2(start,y-6.0,end-start,12.0))
  for i in 11:
   var x:=left+width*float(i)*.1
   draw_line(Vector2(x,y+8.0),Vector2(x,y+(13.0 if i%5==0 else 10.0)),Color("#cba483"),1.0)
  var line:=left+width*target
  draw_line(Vector2(line,y-12.0),Vector2(line,y+5.0),Color("#e7fff3"),2.0,true)
  if running:
   var x:=left+width*marker
   var c:=JADE if absf(marker-target)<=TARGET_WINDOW else Color("#ffcf72")
   draw_line(Vector2(x,y-13.0),Vector2(x,y+8.0),c,3.0,true)
   draw_colored_polygon(PackedVector2Array([Vector2(x-5.0,y-16.0),Vector2(x+5.0,y-16.0),Vector2(x,y-9.0)]),c)
 func _rounded(c:Color,r:int)->StyleBoxFlat:
  var box:=StyleBoxFlat.new();box.bg_color=c;box.set_corner_radius_all(r);return box

var game
var table:=Physics.new()
var rules:=Rules.new()
var stage
var sub:SubViewport
var scene:SubViewportContainer
var title_label:Label
var status:Label
var score:Label
var winner:Label
var play:Button
var shoot:Button
var overhead_button:Button
var safe_ui:Control
var table_heading:HBoxContainer
var table_dock:PanelContainer
var table_thumb_dock:VBoxContainer
var leave_address_button:Button
var touch_spin_panel:PanelContainer
var btn_help:Button
var btn_home:Button
var touch_ui:=false
var spin_button:Button
var phase_caption:Label
var power_label:Label
var power_row:HBoxContainer
var timing_label:Label
var power_value:Label
var spin_row:HBoxContainer
var meter:StrokeMeter
var centered:=false
var show_spin:=false
var timing:=false
var timing_age:=0.0
var marker:=0.0
var target_power:=0.48
var released_power:=-1.0
var last_target_error:=-1.0
var address_button:Button
var lobby:PanelContainer
var help:PanelContainer
var hold_prompt:PanelContainer
var shot_hud:PanelContainer
var power:HSlider
var spin_x:HSlider
var spin_y:HSlider
var wager:SpinBox
var rival:OptionButton
var move_pad:Panel
var thumb:Panel
var move_axis:=Vector2.ZERO
var look_delta:=Vector2.ZERO
var touch_start:=Vector2.ZERO
var look_touch:=-1
var move_touch:=-1
var dragged:=false
var active:=false
var focus:=true
var done:=false
var addressed:=false
var shot_live:=false
var penalty_pending:=false
var pending_hit:Dictionary={}
var pending_time:=0.0
var follow_time:=0.0
var opponent_time:=0.0
var held:=0
var cue:=0
var aim:=Vector2(0,-1)
var last_balance:=-100
var feedback:=""
var ui_age:=0.0
var frame_seed:=0

func setup(owner, _entry:Vector2)->void:
 game=owner

func _ready()->void:
 touch_ui=OS.has_feature("mobile") or (OS.has_feature("editor") and "--family-touch-qa" in OS.get_cmdline_user_args())
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_PASS
 table.setup_rack()
 scene=SubViewportContainer.new()
 scene.stretch=true;scene.stretch_shrink=1
 scene.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(scene)
 scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 sub=SubViewport.new();sub.own_world_3d=true;sub.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 sub.audio_listener_enable_3d=true
 sub.msaa_3d=Viewport.MSAA_2X if touch_ui else Viewport.MSAA_4X
 scene.add_child(sub)
 stage=Stage.new();sub.add_child(stage);stage.sync_balls(table.balls,0.0)
 var before:=get_children()
 _build_hud()
 safe_ui=FullFrame.mount_ui(self,get_children().filter(func(node):return node not in before),false)
 var fade:=ColorRect.new();fade.color=Color("#170d12");fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(fade);fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var tween:=create_tween();tween.tween_property(fade,"modulate:a",0.0,.62);tween.finished.connect(fade.queue_free)
 _update_hud()

func _skin(alpha:float)->StyleBoxFlat:
 var s:=StyleBoxFlat.new();s.bg_color=Color(0.057,0.065,0.081,alpha);s.border_color=Color("#786152")
 s.set_border_width_all(1);s.set_corner_radius_all(8)
 s.content_margin_left=11;s.content_margin_right=11;s.content_margin_top=7;s.content_margin_bottom=7
 return s

func _box()->PanelContainer:
 var p:=PanelContainer.new();p.add_theme_stylebox_override("panel",_skin(.92));add_child(p);return p

func _label(parent:Node,value:String,font_size:int)->Label:
 var l:=Label.new();l.text=value;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_font_override("font",FONT);l.add_theme_font_size_override("font_size",maxi(font_size,18) if touch_ui else font_size)
 l.add_theme_color_override("font_color",GOLD);parent.add_child(l);return l

func _button(parent:Node,value:String,action:Callable)->Button:
 var b:=Button.new();b.text=value;b.focus_mode=Control.FOCUS_NONE
 b.custom_minimum_size=Vector2(TOUCH_TARGET,TOUCH_TARGET) if touch_ui else Vector2(0,36)
 b.add_theme_font_override("font",FONT);b.add_theme_stylebox_override("normal",_skin(1.0))
 b.add_theme_stylebox_override("hover",_skin(.75));b.add_theme_color_override("font_color",GOLD)
 if touch_ui:b.add_theme_font_size_override("font_size",18)
 parent.add_child(b)
 if action.is_valid():b.pressed.connect(action)
 return b

func _slider(parent:Node,minimum:float,maximum:float,value:float)->HSlider:
 var node:=HSlider.new();node.min_value=minimum;node.max_value=maximum;node.step=.01;node.value=value
 node.custom_minimum_size=Vector2(136,TOUCH_TARGET) if touch_ui else Vector2(104,26)
 node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 parent.add_child(node);return node

func _build_hud()->void:
 var header:=HBoxContainer.new();add_child(header)
 table_heading=header
 header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
 header.offset_left=18;header.offset_right=-18;header.offset_top=17
 title_label=_label(header,"Б И Л Ь Я Р Д",24);title_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 btn_help=_button(header,"Правила",_toggle_rules)
 btn_home=_button(header,"В дом",cancel)
 if touch_ui:header.add_theme_constant_override("separation",TOUCH_GAP)
 var panel:=_box()
 table_dock=panel
 panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
 panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
 panel.offset_left=18;panel.offset_right=-268 if touch_ui else -18;panel.offset_bottom=-16;panel.grow_vertical=Control.GROW_DIRECTION_BEGIN
 var bar:=VBoxContainer.new();bar.add_theme_constant_override("separation",4);panel.add_child(bar)
 var top:=HBoxContainer.new();bar.add_child(top)
 top.add_theme_constant_override("separation",8)
 score=_label(top,"",18);score.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 phase_caption=_label(top,"",14)
 phase_caption.add_theme_color_override("font_color",JADE)
 var primary:Container=top
 var utilities:Container=top
 if touch_ui:
  # Stable right-thumb zone. No aim/commit button moves as the meter starts.
  var rail:=VBoxContainer.new()
  table_thumb_dock=rail
  add_child(rail)
  rail.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
  rail.offset_left=-252;rail.offset_right=-18;rail.offset_bottom=-16
  rail.grow_vertical=Control.GROW_DIRECTION_BEGIN
  rail.add_theme_constant_override("separation",TOUCH_GAP)
  var secondary:=HBoxContainer.new()
  secondary.add_theme_constant_override("separation",TOUCH_GAP)
  rail.add_child(secondary)
  utilities=secondary;primary=rail
  leave_address_button=_button(utilities,"Отойти",_flip_address)
  leave_address_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 address_button=_button(primary,"Занять позицию",_flip_address)
 overhead_button=_button(utilities,"Вид сверху" if touch_ui else "Сверху",_toggle_overhead)
 if touch_ui:overhead_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 shoot=_button(primary,"Зарядить удар",Callable() if touch_ui else _request_shot)
 shoot.custom_minimum_size.x=180 if touch_ui else 152
 if touch_ui:
  # Stock BaseButton Press reacts to native touch and its emulated mouse event.
  # Only the native event may change the state of this deliberately two-step action.
  shoot.button_mask=0
  shoot.gui_input.connect(_strike_touch_input)
 var highlight:=_skin(1.0);highlight.bg_color=Color("#184a42");highlight.border_color=Color("#75d7b4")
 shoot.add_theme_stylebox_override("normal",highlight)
 var hover:=highlight.duplicate() as StyleBoxFlat;hover.bg_color=Color("#29675b");shoot.add_theme_stylebox_override("hover",hover)
 status=_label(bar,"",14)
 status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 shot_hud=PanelContainer.new();shot_hud.add_theme_stylebox_override("panel",_skin(.72));bar.add_child(shot_hud)
 var pad:=VBoxContainer.new();pad.add_theme_constant_override("separation",2);shot_hud.add_child(pad)
 var inputs:=HBoxContainer.new();inputs.add_theme_constant_override("separation",8);pad.add_child(inputs)
 power_row=inputs
 power_label=_label(inputs,"Желаемая сила",14)
 power=_slider(inputs,.035,1,.48)
 power.value_changed.connect(func(value:float):
  if not timing:target_power=value
  if meter!=null:_update_meter()
 )
 power_value=_label(inputs,"48%",15);power_value.custom_minimum_size.x=49
 spin_button=_button(inputs,"Подкрутка ▾",func():show_spin=not show_spin;_update_hud())
 timing_label=_label(pad,"",14);timing_label.hide()
 meter=StrokeMeter.new();meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
 meter.custom_minimum_size.y=34;pad.add_child(meter)
 if touch_ui:
  touch_spin_panel=_box()
  touch_spin_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
  touch_spin_panel.offset_left=18;touch_spin_panel.offset_right=424;touch_spin_panel.offset_bottom=-177
  touch_spin_panel.grow_vertical=Control.GROW_DIRECTION_BEGIN
  var adjustments:=VBoxContainer.new();touch_spin_panel.add_child(adjustments)
  _label(adjustments,"Подкрутка",18)
  var lateral:=HBoxContainer.new();adjustments.add_child(lateral)
  _label(lateral,"Боковик",14);spin_x=_slider(lateral,-1,1,0)
  var vertical:=HBoxContainer.new();adjustments.add_child(vertical)
  _label(vertical,"Накат / оттяжка",14);spin_y=_slider(vertical,-1,1,0)
  _button(adjustments,"Готово",func():show_spin=false;_update_hud())
  touch_spin_panel.hide()
 else:
  spin_row=HBoxContainer.new();pad.add_child(spin_row)
  _label(spin_row,"Боковик",14);spin_x=_slider(spin_row,-1,1,0)
  _label(spin_row,"Накат / оттяжка",14);spin_y=_slider(spin_row,-1,1,0)
 lobby=_box()
 lobby.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
 lobby.offset_left=18;lobby.offset_top=101 if touch_ui else 69
 var options:=VBoxContainer.new();lobby.add_child(options)
 _label(options,"Свободная пирамида",20)
 rival=OptionButton.new()
 for id in OPPONENTS.size():rival.add_item(OPPONENTS[id],id)
 rival.item_selected.connect(func(_id:int):_sync_wager());options.add_child(rival)
 if touch_ui:rival.custom_minimum_size.y=TOUCH_TARGET
 _label(options,"Ставка · деньги кампании",14)
 wager=SpinBox.new();wager.min_value=MINIMUM[0];wager.max_value=1000000;wager.step=1;wager.value=MINIMUM[0];options.add_child(wager)
 if touch_ui:wager.custom_minimum_size.y=TOUCH_TARGET
 play=_button(options,"Начать партию",_start)
 winner=_label(options,"",14)
 help=_box();help.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
 help.offset_top=101 if touch_ui else 71;help.offset_left=30 if touch_ui else 240;help.offset_right=-31
 var notes:=VBoxContainer.new();help.add_child(notes)
 _label(notes,"Сначала разбой, потом любой шар может стать битком.",15)
 _label(notes,"Побеждает тот, кто первым забьёт восемь.",15)
 _label(notes,"Левый стик — ходьба. Правый край экрана — обзор." if touch_ui else "WASD — ходьба. ПКМ — обзор.",15)
 _label(notes,"1 / Подойди к шару и нажми «Занять позицию».",15)
 _label(notes,"2 / Тапни точку или веди пальцем по горизонтали для доводки." if touch_ui else "2 / Тап или мышь. Q / E — точная доводка.",15)
 _label(notes,"3 / Выбери силу. «Зарядить» → нажми снова, когда метка в зелёной зоне.",15)
 _label(notes,"Промах по зоне не штрафует: шар получает ту силу, где остановилась метка.",15)
 if not touch_ui:_label(notes,"F — позиция, V — вид сверху, пробел — зарядить / ударить.",15)
 _button(notes,"Закрыть",func():help.hide());help.hide()
 hold_prompt=_box();hold_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 hold_prompt.offset_left=-200;hold_prompt.offset_right=200;hold_prompt.offset_top=-55
 var ask:=VBoxContainer.new();hold_prompt.add_child(ask)
 _label(ask,"Выйти из партии? Ставка останется сопернику.",15)
 _button(ask,"Продолжить",func():hold_prompt.hide())
 _button(ask,"Сдаться и выйти",_leave);hold_prompt.hide()
 if touch_ui:_create_pad()

func _strike_touch_input(event:InputEvent)->void:
 if event is InputEventScreenTouch:
  if event.pressed and not event.canceled and event.device!=InputEvent.DEVICE_ID_EMULATION:_request_shot()
  shoot.accept_event()
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  if event.pressed and event.device!=InputEvent.DEVICE_ID_EMULATION:_request_shot()
  shoot.accept_event()

func _create_pad()->void:
 move_pad=Panel.new();add_child(move_pad);move_pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
 move_pad.offset_left=18;move_pad.offset_right=148;move_pad.offset_top=-244;move_pad.offset_bottom=-114
 move_pad.add_theme_stylebox_override("panel",_skin(.68));move_pad.gui_input.connect(_pad)
 thumb=Panel.new();move_pad.add_child(thumb);thumb.size=Vector2(52,52);thumb.position=Vector2(39,39)
 thumb.mouse_filter=Control.MOUSE_FILTER_IGNORE;thumb.add_theme_stylebox_override("panel",_skin(.95))

func _pad(event:InputEvent)->void:
 if addressed or centered or lobby.visible or help.visible or hold_prompt.visible:return
 if event is InputEventScreenTouch:
  if event.pressed and move_touch<0:move_touch=event.index
  elif not event.pressed and move_touch==event.index:
   move_touch=-1;move_axis=Vector2.ZERO
 if (event is InputEventScreenTouch or event is InputEventScreenDrag) and event.index==move_touch:
  move_axis=((event.position-move_pad.size*.5)/51).limit_length()
 thumb.position=(move_pad.size-thumb.size)*.5+move_axis*40
 move_pad.accept_event()

func _clear_touches()->void:
 look_touch=-1;move_touch=-1
 look_delta=Vector2.ZERO;move_axis=Vector2.ZERO
 if is_instance_valid(thumb):thumb.position=(move_pad.size-thumb.size)*.5

func _toggle_rules()->void:
 help.visible=not help.visible
 if help.visible:_clear_touches()
 _update_hud()

func _sync_wager()->void:
 wager.min_value=MINIMUM[rival.selected]
 wager.value=maxf(wager.min_value,wager.value)
 if stage.has_method("set_opponent"):stage.set_opponent([1,5,19][rival.selected])

func _start()->void:
 if active or held>0:return
 var buy_in:=int(wager.value)
 if buy_in<int(MINIMUM[rival.selected]) or buy_in>int(game.money):
  feedback="Не хватает денег кампании на ставку."
  _update_hud();return
 game.money-=buy_in;held=buy_in
 rules=Rules.new()
 table.setup_rack()
 if stage.has_method("set_opponent"):stage.set_opponent([1,5,19][rival.selected])
 stage.sync_balls(table.balls,0.0)
 cue=0;active=true;done=false;shot_live=false;penalty_pending=false
 feedback="Цветной шар уже выбран для разбоя. Подойди к нему и нажми «Занять позицию»."
 lobby.hide();_update_hud()

func _available()->bool:
 return active and not done and not shot_live and pending_hit.is_empty() and rules.turn==0 and not penalty_pending

func _flip_address()->void:
 if addressed:
  _cancel_meter()
  addressed=false;centered=false
  _clear_touches()
  stage.cue_address(Vector2.ZERO,aim,false);stage.clear_guide();_update_hud();return
 if not _available():return
 var row:Dictionary=table.ball(cue)
 if row.is_empty() or not rules.can_strike(cue,table.balls):
  feedback="Выбери доступный шар.";_update_hud();return
 var eye:Vector3=stage.camera.global_position
 var pos:Vector2=row.position
 if not _in_reach(pos):
  feedback="Подойди по дорожке к выбранному шару.";_update_hud();return
 var primary_direction:=pos-Vector2(eye.x,eye.z)
 if primary_direction.length_squared()>.001:aim=primary_direction.normalized()
 if rules.opening:
  # First shot starts aimed at the rack, not the irrelevant last walking direction.
  aim=(Physics.RACK_APEX-pos).normalized()
 addressed=true;centered=false
 _clear_touches()
 stage.overhead(false)
 stage.cue_address(pos,aim,true)
 stage.show_cue(pos,aim,float(power.value),true)
 stage.show_guide(pos,aim,table.balls,cue)
 _update_hud()

func _in_reach(pos:Vector2)->bool:
 var eye:Vector3=stage.camera.global_position
 return Vector2(eye.x,eye.z).distance_squared_to(pos)<2.35*2.35

func _toggle_overhead()->void:
 if not active or done or timing or shot_live or not pending_hit.is_empty() or (not _available() and not penalty_pending):return
 centered=not centered
 _clear_touches()
 stage.overhead(centered)
 _update_hud()
 if centered:
  _frame_overhead()
  _frame_overhead.call_deferred()

func overhead_safe_rect()->Rect2:
 var top:=table_heading.position.y+table_heading.size.y+8.0
 var bottom:=table_dock.position.y-10.0
 if is_instance_valid(table_thumb_dock):bottom=minf(bottom,table_thumb_dock.position.y-10.0)
 if is_instance_valid(touch_spin_panel) and touch_spin_panel.visible:bottom=minf(bottom,touch_spin_panel.position.y-10.0)
 var offset:Vector2=safe_ui.position if is_instance_valid(safe_ui) else Vector2.ZERO
 var width:float=safe_ui.size.x if is_instance_valid(safe_ui) else size.x
 return Rect2(offset+Vector2(12,top),Vector2(width-24,maxf(1.0,bottom-top)))

func _frame_overhead()->void:
 if not centered or size.y<=1.0:return
 var visible:=overhead_safe_rect()
 stage.frame_overhead(visible.position.y/size.y,visible.end.y/size.y)

func _select(point:Vector2)->void:
 if sub==null or size.x<=0 or size.y<=0:return
 var hit:Vector2=stage.aim_point(point*Vector2(sub.size)/size)
 if not hit.is_finite():return
 if penalty_pending:
  var target:=_closest(hit,0.072,false)
  if target>=0 and rules.award_penalty(target,table.balls):
   if table.has_method("remove_ball"):table.remove_ball(target)
   else:table.ball(target).active=false
   penalty_pending=false
   _finish_if_won()
  return
 if not _available() or timing:return
 if addressed:
  var row:Dictionary=table.ball(cue)
  if not row.is_empty() and hit.distance_squared_to(row.position)>.04*.04:
   aim=(hit-Vector2(row.position)).normalized()
 else:
  var selected:=_closest(hit,0.072,true)
  if selected>=0:cue=selected;feedback="Выбран шар %d. Подойди и нажми «Занять позицию»."%cue

func _closest(hit:Vector2,reach:float,legal:bool)->int:
 var nearest:=-1
 var dist:=reach*reach
 for row:Dictionary in table.balls:
  if not row.active or (legal and not rules.can_strike(int(row.id),table.balls)):continue
  var squared:float=hit.distance_squared_to(row.position)
  if squared<dist:nearest=int(row.id);dist=squared
 return nearest

func _request_shot()->void:
 if not _available() or not addressed:return
 if not timing:
  timing=true;timing_age=0.0;marker=.035;target_power=power.value
  released_power=-1.0;last_target_error=-1.0
  _update_hud()
  return
 var achieved:=clampf(marker,.035,1.0)
 released_power=achieved
 last_target_error=absf(achieved-target_power)
 timing=false
 var english:=Vector2(spin_x.value,spin_y.value).limit_length()
 _schedule_hit(cue,aim,.16+pow(achieved,1.25)*7.0,english)

func _advance_meter(dt:float)->void:
 timing_age+=maxf(0.0,dt)
 var cycle:=fposmod(timing_age/TIMING_TRAVEL,2.0)
 marker=lerpf(.035,1.0,1.0-absf(1.0-cycle))
 _update_meter()

func _cancel_meter()->void:
 timing=false;timing_age=0.0;marker=.035

func _update_meter()->void:
 if meter==null:return
 meter.running=timing
 meter.target=target_power if timing else float(power.value)
 meter.marker=marker
 meter.queue_redraw()
 power_value.text="%d%%"%roundi(100.0*(marker if timing else float(power.value)))
 var on_target:=timing and absf(marker-target_power)<=TARGET_WINDOW
 power_value.add_theme_color_override("font_color",JADE if on_target else GOLD)
 timing_label.text="ЦЕЛЬ %d%%  ·  СЕЙЧАС %d%%"%[roundi(target_power*100.0),roundi(marker*100.0)]
 timing_label.add_theme_color_override("font_color",JADE if on_target else GOLD)

func _schedule_hit(id:int,direction:Vector2,speed:float,english:Vector2)->void:
 if not pending_hit.is_empty() or shot_live or not rules.can_strike(id,table.balls):return
 stage.clear_guide()
 pending_hit={"ball":id,"direction":direction,"speed":speed,"english":english}
 var animation_power:=clampf(speed/7.0,0.0,1.0)
 pending_time=Stage.STROKE_CONTACT
 var row:Dictionary=table.ball(id)
 stage.show_cue(row.position,direction,animation_power,true)
 stage.stroke(animation_power)
 _update_hud()

func _commit_hit()->void:
 var hit:=pending_hit
 pending_hit={}
 if not table.strike(int(hit.ball),hit.direction,float(hit.speed),hit.english):return
 if not rules.begin_shot(int(hit.ball),table.balls):return
 _impact("cue",table.ball(int(hit.ball)).position,clampf(float(hit.speed)/5.0,.15,1.0))
 if addressed:follow_time=.24
 shot_live=true
 feedback=("Удар %d%%  ·  цель %d%%"%[roundi(released_power*100.0),roundi(target_power*100.0)]) if rules.turn==0 and released_power>=0.0 else "Шары в движении."

func _settle_shot()->void:
 shot_live=false
 if addressed:addressed=false;centered=false;stage.cue_address(Vector2.ZERO,aim,false)
 var outcome:Dictionary
 if rules.has_method("adjudicate"):
  outcome=rules.adjudicate(table)
 else:
  outcome=rules.finish_shot(table.balls)
  for id:int in outcome.get("respot",[]):_respot(id)
 penalty_pending=bool(outcome.get("penalty_pending",false))
 feedback=str(outcome.get("reason","Удар завершён."))
 if penalty_pending and rules.turn!=0:
  for row:Dictionary in table.balls:
   if not row.active:continue
   if rules.award_penalty(int(row.id),table.balls):
    if table.has_method("remove_ball"):table.remove_ball(int(row.id))
    else:table.ball(int(row.id)).active=false
    penalty_pending=false
    break
 _finish_if_won()
 opponent_time=.85
 stage.show_cue(Vector2.ZERO,aim,0.0,false)
 cue=0
 if rules.turn==0:
  for row:Dictionary in table.balls:
   if rules.can_strike(int(row.id),table.balls):cue=int(row.id);break
 _update_hud()

func _respot(id:int)->void:
 for i in range(60):
  var y:=.86-float(i%19)*.072
  var x:=float(i/19)*.078
  var pos:=Vector2(x,y)
  if table.can_place(pos,id):
   if table.has_method("respot_ball"):table.respot_ball(id,pos)
   else:
    table.ball(id).active=true
    table.place_ball(id,pos)
   return

func _finish_if_won()->void:
 if rules.winner<0:return
 done=true;active=false
 if rules.winner==0:game.money+=held*2
 held=0
 winner.text="Победа." if rules.winner==0 else "Партия за соперником."
 feedback=winner.text
 lobby.show()

func _opponent(dt:float)->void:
 if rules.turn==0 or penalty_pending or not active or done:return
 opponent_time-=dt
 if opponent_time>0.0:return
 frame_seed+=1
 var choice:Dictionary=rules.plan(table.balls,float(STRENGTH[rival.selected]),frame_seed)
 if not choice.has("ball"):
  opponent_time=1.0;feedback="Соперник ищет удар.";return
 if not rules.can_strike(int(choice.ball),table.balls):
  opponent_time=.8;return
 _schedule_hit(int(choice.ball),choice.direction,float(choice.speed),choice.get("english",Vector2.ZERO))

func _physics_process(dt:float)->void:
 if stage==null or not focus or hold_prompt.visible:return
 if timing and not help.visible:_advance_meter(dt)
 if not addressed and not centered and not help.visible:
  var axis:=move_axis+Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
  stage.walk(axis.limit_length(),look_delta,dt)
 look_delta=Vector2.ZERO
 if not pending_hit.is_empty():
  pending_time-=dt
  if pending_time<=0.0:_commit_hit()
 elif shot_live:
  if addressed:
   follow_time-=dt
   if follow_time<=0.0:
    addressed=false;centered=false;stage.cue_address(Vector2.ZERO,aim,false)
  table.step(dt)
  rules.observe(table.events,table.balls)
  for event:Dictionary in table.events:
   if event.kind in ["ball","rail","pocket"]:
    _impact(event.kind,event.position,clampf(float(event.impulse)*1.8,.08,1.0))
  if not table.moving():_settle_shot()
 else:
  _opponent(dt)
  if addressed:
   if not timing:
    var correction:=float(Input.is_key_pressed(KEY_E))-float(Input.is_key_pressed(KEY_Q))
    if correction!=0.0:aim=aim.rotated(correction*dt*.42)
   var row:Dictionary=table.ball(cue)
   if not row.is_empty():
    stage.show_cue(row.position,aim,marker if timing else float(power.value),true)
    stage.show_guide(row.position,aim,table.balls,cue)
 if centered:_frame_overhead()
 stage.update_opponent_stance(dt,active and rules.turn==0)
 stage.sync_balls(table.balls,dt)
 ui_age+=dt
 if ui_age>.16:_update_hud();ui_age=0.0

func _impact(kind:String,pos:Vector2,strength:float)->void:
 var audible:bool=game==null or not game.sound.muted
 stage.impact(kind,pos,strength,audible)

func _update_hud()->void:
 if lobby==null:return
 if lobby.visible:
  play.disabled=int(game.money)<int(MINIMUM[rival.selected])
 score.text="%d : %d   ·   %s"%[rules.scores[0],rules.scores[1],"Твой ход" if rules.turn==0 else OPPONENTS[rival.selected]]
 var ready:=_available()
 shot_hud.visible=addressed and active and ready
 shoot.visible=addressed and active and ready
 shoot.disabled=not ready
 shoot.text="Ударить сейчас" if timing else "Зарядить удар"
 power.editable=not timing
 power_row.visible=not timing
 timing_label.visible=timing
 meter.visible=timing or not touch_ui
 spin_button.disabled=timing
 if spin_row!=null:spin_row.visible=show_spin and not timing
 if touch_spin_panel!=null:touch_spin_panel.visible=show_spin and addressed and ready and not timing
 spin_button.text="Подкрутка ▴" if show_spin and not timing else "Подкрутка ▾"
 address_button.visible=active and not (touch_ui and addressed)
 address_button.disabled=not (ready or addressed)
 address_button.text="Отойти" if addressed else "Занять позицию"
 if leave_address_button!=null:
  leave_address_button.visible=active and addressed and ready
  leave_address_button.disabled=not ready
 overhead_button.visible=active and (ready or penalty_pending)
 overhead_button.disabled=timing
 overhead_button.text=("К кию" if addressed else "К столу") if centered else ("Сверху" if addressed or not touch_ui else "Вид сверху")
 if move_pad!=null:move_pad.visible=active and not addressed and not centered and not help.visible and not hold_prompt.visible
 phase_caption.text="03  УДАР" if timing else ("02  ПРИЦЕЛ" if addressed and ready else ("01  ПОЗИЦИЯ" if ready else ""))
 if penalty_pending:status.text="Выбери штрафной шар. «Вид сверху» покажет весь стол." if touch_ui else "Выбери шар, который соперник отдаст за штраф."
 elif timing:status.text="Поймай метку в зелёной зоне. Сила зависит от момента нажатия." if touch_ui else "Останови метку в зелёной зоне. Где остановишь, такой и будет сила."
 elif addressed and ready:status.text="Тап — направление. Свайп — доводка. Задай силу и заряди." if touch_ui else "Тап или свайп вправо / влево: прицел. Выбери силу → «Зарядить удар»."
 else:status.text=feedback
 _update_meter()

func _gui_input(event:InputEvent)->void:
 if not focus or hold_prompt.visible or help.visible or lobby.visible:return
 if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
  if addressed and not timing:aim=aim.rotated(-event.relative.x*.0022)
  elif not addressed and not centered:look_delta+=event.relative
 elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and event.device!=-1:
  _select(event.position)
 elif event is InputEventScreenTouch:
  if event.pressed and look_touch<0:
   look_touch=event.index;touch_start=event.position;dragged=false
  elif not event.pressed and event.index==look_touch:
   if not dragged:_select(event.position)
   look_touch=-1
 elif event is InputEventScreenDrag and event.index==look_touch:
  if event.position.distance_squared_to(touch_start)>25:dragged=true
  if dragged:
   if addressed and not timing and not centered:aim=aim.rotated(-event.relative.x*.0022)
   elif not addressed and not centered:look_delta+=event.relative

func _unhandled_key_input(event:InputEvent)->void:
 if not focus or hold_prompt.visible or help.visible:return
 if event is InputEventKey and event.pressed and not event.echo:
  if event.keycode==KEY_F:_flip_address()
  elif event.keycode==KEY_SPACE:_request_shot()
  elif event.keycode==KEY_V:_toggle_overhead()

func _input(event:InputEvent)->void:
 if not touch_ui or not is_instance_valid(move_pad):return
 if event is InputEventScreenTouch and not event.pressed and event.index==move_touch:
  move_touch=-1;move_axis=Vector2.ZERO
  if is_instance_valid(thumb):thumb.position=(move_pad.size-thumb.size)*.5

func set_focused(value:bool)->void:
 focus=value;_clear_touches()
 if not value:
  _cancel_meter();_update_hud()
  if stage!=null:stage.silence()

func cancel()->void:
 if help.visible:help.hide();_clear_touches();_update_hud();return
 if timing:_cancel_meter();_update_hud();return
 if hold_prompt.visible:hold_prompt.hide();_clear_touches();_update_hud();return
 if active and not done:hold_prompt.show();_clear_touches();_update_hud();return
 _leave()

func _leave()->void:
 held=0;active=false
 closed.emit()
