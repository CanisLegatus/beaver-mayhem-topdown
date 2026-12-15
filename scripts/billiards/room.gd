extends Control
signal closed

const Physics=preload("res://scripts/billiards/physics.gd")
const Rules=preload("res://scripts/billiards/rules.gd")
const Stage=preload("res://scripts/billiards/stage.gd")
const FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")
const OPPONENTS=["Тихий Боб","Бармен Кедр","Маэстро Зуб"]
const MINIMUM=[5,20,50]
const STRENGTH=[0.26,0.58,0.92]
const GOLD=Color("#ffe6b0")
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
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_PASS
 table.setup_rack()
 scene=SubViewportContainer.new()
 scene.stretch=true;scene.stretch_shrink=2 if OS.has_feature("mobile") else 1
 scene.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(scene)
 scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 sub=SubViewport.new();sub.own_world_3d=true;sub.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 scene.add_child(sub)
 stage=Stage.new();sub.add_child(stage);stage.sync_balls(table.balls,0.0)
 _build_hud()
 var fade:=ColorRect.new();fade.color=Color("#170d12");fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(fade);fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var tween:=create_tween();tween.tween_property(fade,"modulate:a",0.0,.62);tween.finished.connect(fade.queue_free)
 _update_hud()

func _skin(alpha:float)->StyleBoxFlat:
 var s:=StyleBoxFlat.new();s.bg_color=Color(0.10,0.050,0.069,alpha);s.border_color=Color("#ac8055")
 s.set_border_width_all(1);s.set_corner_radius_all(9)
 s.content_margin_left=11;s.content_margin_right=11;s.content_margin_top=7;s.content_margin_bottom=7
 return s

func _box()->PanelContainer:
 var p:=PanelContainer.new();p.add_theme_stylebox_override("panel",_skin(.92));add_child(p);return p

func _label(parent:Node,value:String,font_size:int)->Label:
 var l:=Label.new();l.text=value;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_font_override("font",FONT);l.add_theme_font_size_override("font_size",font_size)
 l.add_theme_color_override("font_color",GOLD);parent.add_child(l);return l

func _button(parent:Node,value:String,action:Callable)->Button:
 var b:=Button.new();b.text=value;b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size.y=36
 b.add_theme_font_override("font",FONT);b.add_theme_stylebox_override("normal",_skin(1.0))
 b.add_theme_stylebox_override("hover",_skin(.75));b.add_theme_color_override("font_color",GOLD)
 parent.add_child(b);b.pressed.connect(action);return b

func _slider(parent:Node,minimum:float,maximum:float,value:float)->HSlider:
 var node:=HSlider.new();node.min_value=minimum;node.max_value=maximum;node.step=.01;node.value=value
 node.custom_minimum_size=Vector2(104,26);node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 parent.add_child(node);return node

func _build_hud()->void:
 var header:=HBoxContainer.new();add_child(header)
 header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
 header.offset_left=18;header.offset_right=-18;header.offset_top=17
 title_label=_label(header,"Б И Л Ь Я Р Д",24);title_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 _button(header,"Правила",func():help.visible=not help.visible)
 _button(header,"В дом",cancel)
 var panel:=_box()
 panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
 panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
 panel.offset_left=18;panel.offset_right=-18;panel.offset_bottom=-16;panel.grow_vertical=Control.GROW_DIRECTION_BEGIN
 var bar:=VBoxContainer.new();panel.add_child(bar)
 var top:=HBoxContainer.new();bar.add_child(top)
 score=_label(top,"",19);score.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 status=_label(bar,"",15)
 address_button=_button(top,"Прицел",_flip_address)
 shoot=_button(top,"Удар",_request_shot)
 shot_hud=PanelContainer.new();shot_hud.add_theme_stylebox_override("panel",_skin(.75));bar.add_child(shot_hud)
 var inputs:=HBoxContainer.new();shot_hud.add_child(inputs)
 _label(inputs,"Сила",14);power=_slider(inputs,.035,1,.48)
 _label(inputs,"Боковик",14);spin_x=_slider(inputs,-1,1,0)
 _label(inputs,"Накат / оттяжка",14);spin_y=_slider(inputs,-1,1,0)
 lobby=_box()
 lobby.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
 lobby.offset_left=18;lobby.offset_top=69
 var options:=VBoxContainer.new();lobby.add_child(options)
 _label(options,"Свободная пирамида",20)
 rival=OptionButton.new()
 for id in OPPONENTS.size():rival.add_item(OPPONENTS[id],id)
 rival.item_selected.connect(func(_id:int):_sync_wager());options.add_child(rival)
 _label(options,"Ставка · деньги кампании",14)
 wager=SpinBox.new();wager.min_value=MINIMUM[0];wager.max_value=1000000;wager.step=1;wager.value=MINIMUM[0];options.add_child(wager)
 play=_button(options,"Начать партию",_start)
 winner=_label(options,"",14)
 help=_box();help.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
 help.offset_top=71;help.offset_left=240;help.offset_right=-31
 var notes:=VBoxContainer.new();help.add_child(notes)
 _label(notes,"Сначала разбой, потом любой шар может стать битком.",15)
 _label(notes,"Побеждает тот, кто первым забьёт восемь.",15)
 _label(notes,"WASD / левый стик — ходьба. ПКМ / свайп — обзор.",15)
 _label(notes,"Тапни шар, встань ближе и нажми «Прицел». Точка накладки влияет на вращение.",15)
 _button(notes,"Закрыть",func():help.hide());help.hide()
 hold_prompt=_box();hold_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 hold_prompt.offset_left=-200;hold_prompt.offset_right=200;hold_prompt.offset_top=-55
 var ask:=VBoxContainer.new();hold_prompt.add_child(ask)
 _label(ask,"Выйти из партии? Ставка останется сопернику.",15)
 _button(ask,"Продолжить",func():hold_prompt.hide())
 _button(ask,"Сдаться и выйти",_leave);hold_prompt.hide()
 if OS.has_feature("mobile"):_create_pad()

func _create_pad()->void:
 move_pad=Panel.new();add_child(move_pad);move_pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
 move_pad.offset_left=18;move_pad.offset_right=124;move_pad.offset_top=-257;move_pad.offset_bottom=-151
 move_pad.add_theme_stylebox_override("panel",_skin(.68));move_pad.gui_input.connect(_pad)
 thumb=Panel.new();move_pad.add_child(thumb);thumb.size=Vector2(38,38);thumb.position=Vector2(34,34)
 thumb.mouse_filter=Control.MOUSE_FILTER_IGNORE;thumb.add_theme_stylebox_override("panel",_skin(.95))

func _pad(event:InputEvent)->void:
 if event is InputEventScreenTouch:
  if event.pressed and move_touch<0:move_touch=event.index
  elif not event.pressed and move_touch==event.index:
   move_touch=-1;move_axis=Vector2.ZERO
 if (event is InputEventScreenTouch or event is InputEventScreenDrag) and event.index==move_touch:
  move_axis=((event.position-move_pad.size*.5)/41).limit_length()
 thumb.position=(move_pad.size-thumb.size)*.5+move_axis*35
 move_pad.accept_event()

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
 feedback="Разбой цветным шаром. Подойди и займи позицию."
 lobby.hide();_update_hud()

func _available()->bool:
 return active and not done and not shot_live and pending_hit.is_empty() and rules.turn==0 and not penalty_pending

func _flip_address()->void:
 if addressed:
  addressed=false;stage.cue_address(Vector2.ZERO,aim,false);_update_hud();return
 if not _available():return
 var row:Dictionary=table.ball(cue)
 if row.is_empty() or not rules.can_strike(cue,table.balls):
  feedback="Выбери доступный шар.";_update_hud();return
 var eye:Vector3=stage.camera.global_position
 var pos:Vector2=row.position
 if Vector2(eye.x,eye.z).distance_squared_to(pos)>2.35*2.35:
  feedback="Подойди к шару с нужной стороны.";_update_hud();return
 var primary_direction:=pos-Vector2(eye.x,eye.z)
 if primary_direction.length_squared()>.001:aim=primary_direction.normalized()
 addressed=true
 stage.cue_address(pos,aim,true)
 stage.show_cue(pos,aim,float(power.value),true)
 _update_hud()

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
 if not _available():return
 if addressed:
  var row:Dictionary=table.ball(cue)
  if not row.is_empty() and hit.distance_squared_to(row.position)>.04*.04:
   aim=(hit-Vector2(row.position)).normalized()
 else:
  var selected:=_closest(hit,0.072,true)
  if selected>=0:cue=selected;feedback="Выбран шар %d. Нажми «Прицел» рядом со столом."%cue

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
 var english:=Vector2(spin_x.value,spin_y.value).limit_length()
 _schedule_hit(cue,aim,.16+pow(float(power.value),1.25)*7.0,english)

func _schedule_hit(id:int,direction:Vector2,speed:float,english:Vector2)->void:
 if not pending_hit.is_empty() or shot_live or not rules.can_strike(id,table.balls):return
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
 feedback="Шары в движении."

func _settle_shot()->void:
 shot_live=false
 if addressed:addressed=false;stage.cue_address(Vector2.ZERO,aim,false)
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
 if not addressed and not help.visible:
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
    addressed=false;stage.cue_address(Vector2.ZERO,aim,false)
  table.step(dt)
  rules.observe(table.events,table.balls)
  for event:Dictionary in table.events:
   if event.kind in ["ball","rail","pocket"]:
    _impact(event.kind,event.position,clampf(float(event.impulse)*1.8,.08,1.0))
  if not table.moving():_settle_shot()
 else:
  _opponent(dt)
  if addressed:
   var delta:=float(Input.is_key_pressed(KEY_E))-float(Input.is_key_pressed(KEY_Q))
   if delta!=0.0:aim=aim.rotated(delta*dt*.5)
   var row:Dictionary=table.ball(cue)
   if not row.is_empty():stage.show_cue(row.position,aim,float(power.value),true)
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
 shot_hud.visible=addressed and active
 shoot.visible=addressed and active
 shoot.disabled=not _available()
 address_button.visible=active
 address_button.disabled=not (_available() or addressed)
 address_button.text="Убрать кий" if addressed else "Прицел"
 status.text="Выбери шар, который соперник отдаст за штраф." if penalty_pending else feedback

func _gui_input(event:InputEvent)->void:
 if not focus or hold_prompt.visible or help.visible:return
 if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
  look_delta+=event.relative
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
  if dragged and not addressed:look_delta+=event.relative

func _unhandled_key_input(event:InputEvent)->void:
 if not focus or hold_prompt.visible or help.visible:return
 if event is InputEventKey and event.pressed and not event.echo:
  if event.keycode==KEY_F:_flip_address()
  elif event.keycode==KEY_SPACE:_request_shot()

func set_focused(value:bool)->void:
 focus=value;look_touch=-1;move_touch=-1;look_delta=Vector2.ZERO;move_axis=Vector2.ZERO

func cancel()->void:
 if help.visible:help.hide();return
 if hold_prompt.visible:hold_prompt.hide();return
 if active and not done:hold_prompt.show();return
 _leave()

func _leave()->void:
 held=0;active=false
 closed.emit()
