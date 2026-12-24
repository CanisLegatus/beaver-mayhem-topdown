extends Control
const FullFrame=preload("res://scripts/systems/full_frame.gd")
## The 2D house remains under this layer until the camera dive finishes.
signal closed
const Stockfish=preload("res://scripts/chess/stockfish.gd")
const Terms=preload("res://scripts/chess/table_terms.gd")
const ViewRig=preload("res://scripts/chess/view_rig.gd")
const Record=preload("res://scripts/chess/match_record.gd")
const Stage=preload("res://scripts/chess/stage.gd")
const Rift=preload("res://scripts/jigota/rift.gdshader")
const START="rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
const GOLD=Color("#e9c989")
const MINT=Color("#aecbb5")
const MILK=Color("#f4e9d7")
const LOW=Color("#998b79")
const START_ZOOM_TIME=.8
var game
var source:=Vector2(480,270)
var phase:="enter"
var age:=0.0
var stage:Stage
var sub:SubViewport
var surface:TextureRect
var transition:ColorRect
var mat:ShaderMaterial
var menu:Control
var hud:Control
var side:OptionButton
var elo_picker:SpinBox
var stake_picker:SpinBox
var wallet_label:Label
var minimum_label:Label
var pot_label:Label
var start_button:Button
var hint_button:Button
var exit_prompt:ConfirmationDialog
var configured_elo:=Terms.ELO_MIN
var pending_stake:=0
var held_stake:=0
var hint_waiting:=false
var budget:OptionButton
var time_control:OptionButton
var state_label:Label
var white_clock:Label
var black_clock:Label
var engine_label:Label
var identity:="Stockfish"
var feedback:Label
var promotion:Panel
var end_card:Panel
var end_text:Label
var concede:Button
var camera_rail:VSlider
var current_view:=0.0
var engine:Stockfish
var _opening_loader:Control
var moves:Array[String]=[]
var legal:Array[String]=[]
var choices:Array[String]=[]
var colors:="white"
var active:="w"
var selected:=""
var pending:=false
var engine_started:=false
var remaining:=[0.0,0.0]
var clock_enabled:=false
var focus_present:=true
var current_fen:=START
var seen:Dictionary={}
var base_fen:="" # empty in ordinary play; an optional FEN permits deterministic integration checks
var pass_pointer:=false
var pointer_started:=Vector2.ZERO
var pointer_id:=-1
var history_panel:Panel
var history_scroll:ScrollContainer
var history_list:VBoxContainer
var history_label:Label
var history_buttons:Dictionary={}
var history_toggle:Button
var export_button:Button
var board_flipped:=false
var record:=Record.new()
var replay_index:=-1
var pending_san:=""

func setup(owner,origin:Vector2)->void:
 game=owner
 source=origin

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 clip_contents=true
 sub=SubViewport.new()
 sub.own_world_3d=true
 sub.msaa_3d=Viewport.MSAA_2X if OS.has_feature("mobile") else Viewport.MSAA_4X
 sub.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 add_child(sub)
 stage=Stage.new()
 sub.add_child(stage)
 stage.setup("white")
 stage.set_board(START)
 surface=TextureRect.new()
 surface.texture=sub.get_texture()
 surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
 surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 surface.hide()
 add_child(surface)
 resized.connect(_fit_view)
 _fit_view()
 var before:=get_children()
 _make_ui()
 FullFrame.mount_ui(self,get_children().filter(func(node):return node not in before))
 transition=ColorRect.new()
 transition.mouse_filter=Control.MOUSE_FILTER_IGNORE
 transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mat=ShaderMaterial.new()
 mat.shader=Rift
 transition.material=mat
 add_child(transition)
 game.sound.play_sfx("page")
 _transition(0.0)

func _fit_view()->void:
 if size.x>0 and size.y>0:
  var factor:=clampf(minf(1600.0/size.x,900.0/size.y),.65,1.65)
  sub.size=Vector2i((size*factor).round()).max(Vector2i.ONE)

func _style(bg:Color,edge:Color)->StyleBoxFlat:
 var sty:=StyleBoxFlat.new()
 sty.bg_color=bg
 sty.border_color=edge
 sty.set_border_width_all(1)
 sty.set_corner_radius_all(7)
 return sty

func _plate(parent:Node,box:Rect2,bg:=Color("#181612f0"))->Panel:
 var block:=Panel.new()
 block.position=box.position
 block.size=box.size
 block.mouse_filter=Control.MOUSE_FILTER_IGNORE
 block.add_theme_stylebox_override("panel",_style(bg,Color("#94775c")))
 parent.add_child(block)
 return block

func _label(parent:Node,value:String,box:Rect2,px:int,hue:=MILK)->Label:
 var label:=Label.new()
 label.text=value
 label.position=box.position;label.size=box.size
 label.add_theme_font_size_override("font_size",px)
 label.add_theme_color_override("font_color",hue)
 label.mouse_filter=Control.MOUSE_FILTER_IGNORE
 parent.add_child(label)
 return label

func _button(parent:Node,value:String,box:Rect2,callback:Callable)->Button:
 var button:=Button.new()
 button.text=value
 button.position=box.position;button.size=box.size
 button.focus_mode=Control.FOCUS_NONE
 button.add_theme_stylebox_override("normal",_style(Color("#29251c"),Color("#826a49")))
 button.add_theme_stylebox_override("hover",_style(Color("#493c28"),GOLD))
 button.add_theme_stylebox_override("pressed",_style(Color("#553c25"),GOLD))
 button.add_theme_color_override("font_color",MILK)
 button.pressed.connect(callback)
 parent.add_child(button)
 return button

func _option(parent:Node,x:float,y:float,width:float,entries:PackedStringArray,default_index:int)->OptionButton:
 var option:=OptionButton.new()
 option.position=Vector2(x,y)
 option.custom_minimum_size=Vector2(width,48)
 for item in entries:option.add_item(item)
 option.select(default_index)
 parent.add_child(option)
 return option

func _make_ui()->void:
 menu=Control.new()
 menu.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(menu)
 var card:=_plate(menu,Rect2(24,43,338,464))
 _label(card,"ШАХМАТЫ",Rect2(22,16,288,38),29,GOLD)
 _label(card,game.home_room.chess_room_title()+"  /  STOCKFISH 19",Rect2(24,55,285,20),13,MINT)
 _label(card,"ЦВЕТ",Rect2(24,89,120,21),12,LOW)
 _label(card,"ELO СОПЕРНИКА",Rect2(157,89,148,21),12,LOW)
 side=_option(card,24,112,118,["Белые","Чёрные","Случайно"],0)
 elo_picker=_number(card,Rect2(157,112,157,48),Terms.ELO_MIN,Terms.ELO_MAX,Terms.ELO_STEP)
 _label(card,"РАСЧЁТ НА ХОД",Rect2(24,160,140,21),12,LOW)
 _label(card,"ЧАСЫ",Rect2(157,160,148,21),12,LOW)
 budget=_option(card,24,183,118,["0,25 с","0,75 с","2 с","5 с"],1)
 time_control=_option(card,157,183,157,["Без часов","5 минут","10 минут"],0)
 _label(card,"СТАВКА  /  $",Rect2(24,231,124,23),12,GOLD)
 stake_picker=_number(card,Rect2(24,255,118,48),1,100,1)
 minimum_label=_label(card,"",Rect2(157,239,158,24),14,GOLD)
 wallet_label=_label(card,"",Rect2(157,263,158,24),14,MINT)
 feedback=_label(card,"",Rect2(24,307,290,37),13,MINT)
 feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 start_button=_button(card,"Начать партию",Rect2(24,348,290,48),start_match)
 _button(card,"Вернуться в дом",Rect2(24,403,290,48),cancel)
 elo_picker.value_changed.connect(_elo_changed)
 stake_picker.value_changed.connect(func(_value:float):_sync_stake_button())
 _elo_changed(elo_picker.value)
 menu.hide()
 hud=Control.new()
 hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(hud)
 var strip:=_plate(hud,Rect2(22,16,240,125),Color("#181612e5"))
 engine_label=_label(strip,"STOCKFISH",Rect2(12,7,199,22),13,GOLD)
 state_label=_label(strip,"",Rect2(12,27,199,25),16,MILK)
 white_clock=_label(strip,"БЕЛЫЕ    —",Rect2(12,59,103,27),13,MILK)
 black_clock=_label(strip,"ЧЁРНЫЕ    —",Rect2(112,59,106,27),13,MINT)
 concede=_button(hud,"Сдаться",Rect2(805,127,134,48),_concede)
 pot_label=_label(strip,"",Rect2(12,86,216,25),13,GOLD)
 hint_button=_button(hud,"Подсказка",Rect2(805,16,134,48),_request_hint)
 _button(hud,"В дом",Rect2(805,183,134,48),cancel)
 exit_prompt=ConfirmationDialog.new()
 exit_prompt.title="Выйти из партии?"
 exit_prompt.dialog_text="Ставка не вернётся, если уйти до конца партии."
 exit_prompt.ok_button_text="Выйти и потерять ставку"
 exit_prompt.cancel_button_text="Продолжить"
 exit_prompt.confirmed.connect(_leave)
 exit_prompt.min_size=Vector2i(430,150)
 add_child(exit_prompt)
 _make_camera_rail()
 _build_history()
 _button(hud,"Развернуть",Rect2(805,72,134,48),_flip_board)
 promotion=_plate(hud,Rect2(254,151,452,210))
 promotion.mouse_filter=Control.MOUSE_FILTER_STOP
 _label(promotion,"ПРЕВРАЩЕНИЕ ПЕШКИ",Rect2(24,13,402,30),20,GOLD)
 for entry in [["Ферзь","q"],["Ладья","r"],["Слон","b"],["Конь","n"]]:
  var i:=["q","r","b","n"].find(entry[1])
  _button(promotion,entry[0],Rect2(19+i*106,62,98,54),_promote.bind(entry[1]))
 _button(promotion,"Отмена",Rect2(150,137,152,48),_cancel_promotion)
 promotion.hide()
 end_card=_plate(hud,Rect2(328,170,304,168))
 end_card.mouse_filter=Control.MOUSE_FILTER_STOP
 end_text=_label(end_card,"",Rect2(16,12,270,77),20,GOLD)
 end_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 end_text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 _button(end_card,"Новая партия",Rect2(24,104,256,48),_back_to_menu)
 end_card.hide()
 hud.hide()

func _build_history()->void:
 history_toggle=_button(hud,"Журнал",Rect2(22,150,116,48),_toggle_history)
 history_panel=_plate(hud,Rect2(22,207,235,315),Color("#151614f4"))
 history_panel.mouse_filter=Control.MOUSE_FILTER_STOP
 history_label=_label(history_panel,"",Rect2(11,5,212,37),14,GOLD)
 history_scroll=ScrollContainer.new()
 history_scroll.position=Vector2(9,43);history_scroll.size=Vector2(217,150)
 history_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 history_panel.add_child(history_scroll)
 history_list=VBoxContainer.new();history_list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 history_scroll.add_child(history_list)
 history_buttons.start=_button(history_panel,"|‹",Rect2(8,202,50,48),_review.bind(0))
 history_buttons.prev=_button(history_panel,"‹",Rect2(63,202,50,48),_step_review.bind(-1))
 history_buttons.next=_button(history_panel,"›",Rect2(118,202,50,48),_step_review.bind(1))
 history_buttons.live=_button(history_panel,"›|",Rect2(173,202,50,48),_review.bind(-1))
 history_buttons.start.tooltip_text="Начальная позиция"
 history_buttons.prev.tooltip_text="Предыдущий полуход"
 history_buttons.next.tooltip_text="Следующий полуход"
 history_buttons.live.tooltip_text="Вернуться в партию"
 export_button=_button(history_panel,"Копировать PGN",Rect2(8,257,215,48),_export_pgn)
 history_panel.hide()

func _toggle_history()->void:
 if promotion.visible:return
 history_panel.visible=not history_panel.visible
 history_toggle.text="Скрыть" if history_panel.visible else "Журнал"
 end_card.visible=phase=="done" and not history_panel.visible
 if history_panel.visible:
  _refresh_review_ui()
  await get_tree().process_frame
  if is_instance_valid(history_scroll) and replay_index<0:history_scroll.scroll_vertical=int(history_scroll.get_v_scroll_bar().max_value)
 else:_review(-1)

func _refresh_history(reset:=false)->void:
 # Append one row per confirmed half-move; review is deliberately separate from authoritative game state.
 if reset:
  history_toggle.text="Журнал"
  for old in history_list.get_children():history_list.remove_child(old);old.queue_free()
 while history_list.get_child_count()<record.rows.size():
  var i:=history_list.get_child_count()
  var line:Dictionary=record.rows[i]
  var prefix:=str(line.number)+(". " if line.color=="w" else "… ")
  var row:=_button(history_list,prefix+str(line.san),Rect2(0,0,180,48),_review.bind(i+1))
  row.custom_minimum_size.y=48;row.alignment=HORIZONTAL_ALIGNMENT_LEFT
 _refresh_review_ui()
 if history_panel.visible and replay_index<0:
  await get_tree().process_frame
  if is_instance_valid(history_scroll) and replay_index<0:history_scroll.scroll_vertical=int(history_scroll.get_v_scroll_bar().max_value)

func _refresh_review_ui()->void:
 var count:=record.rows.size()
 history_label.text=("Начальная позиция" if replay_index==0 else "Просмотр: %d / %d"%[replay_index,count]) if replay_index>=0 else ("В партии · %d полуходов"%count if count>0 else "Ходов пока нет")
 history_label.tooltip_text="Часы продолжают идти во время просмотра" if clock_enabled and phase=="game" else "Просмотр не меняет партию"
 history_buttons.start.disabled=replay_index==0 or count==0
 history_buttons.prev.disabled=replay_index==0 or count==0
 history_buttons.next.disabled=replay_index<0
 history_buttons.live.disabled=replay_index<0
 export_button.disabled=count==0
 for row in history_list.get_children():
  row.modulate=GOLD if row.get_index()+1==replay_index else Color.WHITE

func _review(index:int)->void:
 if index>=0 and not history_panel.visible:return
 if index>record.rows.size():index=-1
 if replay_index==index:return
 replay_index=index
 selected="";stage.mark("",[])
 var count:=record.rows.size()
 var row:Dictionary=record.rows[index-1] if index>0 else (record.rows[count-1] if index<0 and count>0 else {})
 var position:String=current_fen if index<0 else str(row.get("fen",record.initial))
 stage.set_board(position,"",str(row.get("move","")))
 _refresh_review_ui()

func _step_review(delta:int)->void:
 var count:=record.rows.size()
 var from:=count if replay_index<0 else replay_index
 _review(-1 if replay_index>=0 and from+delta>count else clampi(from+delta,0,count))

func _flip_board()->void:
 if promotion.visible:return
 board_flipped=not board_flipped
 stage.set_side(("black" if colors=="white" else "white") if board_flipped else colors)
 var row:Dictionary=record.rows[replay_index-1] if replay_index>0 else (record.rows[-1] if replay_index<0 and not record.rows.is_empty() else {})
 stage.set_board(current_fen if replay_index<0 else str(row.get("fen",record.initial)),"",str(row.get("move","")))
 selected=""

func _export_pgn()->void:
 if record.rows.is_empty():return
 var opponent:=stage.opponent_name()+" (Stockfish)"
 var pgn:=record.as_pgn("Игрок" if colors=="white" else opponent,opponent if colors=="white" else "Игрок")
 DisplayServer.clipboard_set(pgn)
 history_label.text="PGN скопирован"

func _unhandled_key_input(event:InputEvent)->void:
 if not event is InputEventKey or not event.pressed or event.echo or not hud.visible:return
 if promotion.visible or exit_prompt.visible:return
 match event.keycode:
  KEY_LEFT,KEY_RIGHT:
   if not history_panel.visible:_toggle_history()
   _step_review(-1 if event.keycode==KEY_LEFT else 1)
  KEY_F:_flip_board()
  _:return
 get_viewport().set_input_as_handled()

func _number(parent:Node,box:Rect2,minimum:int,maximum:int,increment:int)->SpinBox:
 var picker:=SpinBox.new()
 picker.position=box.position
 picker.custom_minimum_size=box.size
 picker.min_value=minimum
 picker.max_value=maximum
 picker.step=increment
 picker.get_line_edit().context_menu_enabled=false
 parent.add_child(picker)
 return picker

func _elo_changed(value:float)->void:
 configured_elo=clampi(int(value),Terms.ELO_MIN,Terms.ELO_MAX)
 stage.set_opponent(Terms.opponent_index(configured_elo))
 var floor:=Terms.minimum(configured_elo)
 var carried:=int(stake_picker.value) if stake_picker.value>stake_picker.min_value else floor
 stake_picker.set_block_signals(true)
 stake_picker.min_value=floor
 stake_picker.max_value=maxi(floor,int(game.money))
 stake_picker.value=clampi(carried,floor,int(stake_picker.max_value))
 stake_picker.set_block_signals(false)
 _sync_stake_button()

func _sync_stake_button()->void:
 if not is_instance_valid(start_button):return
 var floor:=Terms.minimum(configured_elo)
 var wallet:=int(game.money)
 minimum_label.text="Минимум: $%d"%floor
 wallet_label.text="Кошелёк: $%d"%wallet
 start_button.disabled=not Terms.valid(configured_elo,int(stake_picker.value),wallet)
 if wallet<floor:
  feedback.text="%s · нужно ещё $%d"%[stage.opponent_name(),floor-wallet]
 else:
  feedback.text="%s · чистый выигрыш $%d"%[stage.opponent_name(),int(stake_picker.value)]

func _knob(color:Color)->ImageTexture:
 var image:=Image.create_empty(30,30,false,Image.FORMAT_RGBA8)
 for y in range(30):
  for x in range(30):
   var d:=Vector2(x,y).distance_to(Vector2(14.5,14.5))
   var fill:=color.lerp(Color("#ece0ca"),.4 if d>10.9 else 0.0)
   if d<14.5:image.set_pixel(x,y,Color(fill,1.0-smoothstep(13.5,14.5,d)))
 return ImageTexture.create_from_image(image)

func _make_camera_rail()->void:
 var rail_box:=_plate(hud,Rect2(860,241,80,281),Color("#181612e5"))
 var a:=_label(rail_box,"Сверху",Rect2(0,10,80,22),13,GOLD)
 var b:=_label(rail_box,"За столом",Rect2(0,248,80,22),13,MINT)
 a.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 b.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 camera_rail=VSlider.new()
 camera_rail.position=Vector2(12,40)
 camera_rail.size=Vector2(56,198)
 camera_rail.min_value=0.0
 camera_rail.max_value=1.0
 camera_rail.step=.01
 camera_rail.tooltip_text="Высота камеры"
 camera_rail.scrollable=false
 var groove:=_style(Color("#342e24"),Color("#826a49"))
 groove.content_margin_left=3.0
 groove.content_margin_right=3.0
 var filled:=_style(Color("#b8975e"),Color("#cba967"))
 camera_rail.add_theme_stylebox_override("slider",groove)
 camera_rail.add_theme_stylebox_override("grabber_area",filled)
 camera_rail.add_theme_stylebox_override("grabber_area_highlight",filled)
 camera_rail.add_theme_icon_override("grabber",_knob(GOLD))
 camera_rail.add_theme_icon_override("grabber_highlight",_knob(Color("#fff0b5")))
 rail_box.add_child(camera_rail)

func _transition(at:float)->void:
 var x:=clampf(at/START_ZOOM_TIME,0.0,1.0)
 var blink:=smoothstep(.20,.49,x)*(1.0-smoothstep(.57,1.0,x))
 var focus:Vector2=(get_global_transform_with_canvas()*source)/get_viewport_rect().size
 mat.set_shader_parameter("focus_uv",focus)
 mat.set_shader_parameter("surge",sin(x*PI)*.74)
 mat.set_shader_parameter("tunnel",.84*pow(smoothstep(0,.64,x),2.0) if x<=.64 else .17*(1.0-x))
 mat.set_shader_parameter("darken",blink)
 if x>=.54 and not surface.visible:
  surface.show()
  game.home_room.hide()
 if x>=1.0:
  phase="menu"
  transition.hide()
  menu.show()

func start_match()->void:
 if phase!="menu":return
 if elo_picker.get_line_edit().has_focus():elo_picker.apply()
 if stake_picker.get_line_edit().has_focus():stake_picker.apply()
 configured_elo=int(elo_picker.value)
 pending_stake=int(stake_picker.value)
 if not Terms.valid(configured_elo,pending_stake,int(game.money)):
  _sync_stake_button()
  return
 held_stake=0;hint_waiting=false
 _stop_engine()
 phase="game";pending=true;engine_started=false
 var loader:Control=game.begin_loading("Запускаем Stockfish")
 _opening_loader=loader
 # process_frame is emitted before drawing; give the overlay a rendered frame.
 for i in range(2):
  await get_tree().process_frame
  if phase!="game" or not is_instance_valid(loader) or _opening_loader!=loader or not is_inside_tree():return
 colors=["white","black"][randi()%2] if side.selected==2 else ("black" if side.selected==1 else "white")
 stage.set_side(colors)
 stage.set_opponent(Terms.opponent_index(configured_elo))
 _set_round_view()
 moves.clear();legal.clear();choices.clear();seen.clear()
 current_fen=START if base_fen.is_empty() else base_fen
 record.begin(current_fen,not base_fen.is_empty())
 pending_san="";board_flipped=false
 replay_index=-1
 history_panel.hide();_refresh_history(true)
 stage.set_board(current_fen)
 selected="";stage.mark(selected,[])
 pending=true;engine_started=false
 active=current_fen.get_slice(" ",1)
 var seconds:float=[0.0,300.0,600.0][time_control.selected]
 remaining=[seconds,seconds];clock_enabled=seconds>0
 phase="game";concede.disabled=false
 end_card.hide();promotion.hide();menu.hide();hud.show()
 state_label.text="Запускаю Stockfish…"
 pot_label.text="Ставка: $%d"%pending_stake
 engine=Stockfish.new()
 add_child(engine)
 engine.ready_for_play.connect(_engine_ready)
 engine.position_received.connect(_position_received)
 engine.best_move.connect(_best_move)
 engine.hint_move.connect(_hint_move)
 engine.failed.connect(_engine_failed)
 if not engine.start({"elo":configured_elo,"time_ms":[250,750,2000,5000][budget.selected],"threads":1,"hash":32}):
  if phase=="game":_engine_failed("Не удалось запустить Stockfish")

func _set_round_view()->void:
 camera_rail.set_value_no_signal(0.0)
 current_view=0.0
 ViewRig.apply(stage.camera,current_view)

func _engine_ready(name_:String)->void:
 if phase!="game":return
 identity=name_
 engine_label.text="%s  /  Elo %d"%[stage.opponent_name(),configured_elo]
 engine_started=true
 _refresh_position()

func _refresh_position()->void:
 pending=true
 if not engine.request_position(moves,base_fen):_engine_failed("Не удалось получить позицию")

func _player_turn()->bool:
 return active==("w" if colors=="white" else "b")

func _position_received(fen:String,valid:Array[String],in_check:bool)->void:
 if phase!="game":return
 if held_stake==0:
  if not Terms.valid(configured_elo,pending_stake,int(game.money)):
   _engine_failed("Не хватает денег на ставку.")
   return
  game.money-=pending_stake
  held_stake=pending_stake
  pot_label.text="Ставка: $%d     Банк: $%d"%[held_stake,held_stake*2]
 current_fen=fen
 active=fen.get_slice(" ",1)
 legal=valid
 var last:="" if moves.is_empty() else moves[-1]
 var have_new_move:bool=record.rows.size()<moves.size()
 if have_new_move:
  record.append(last,pending_san,fen,in_check,valid.is_empty())
  _refresh_history()
 elif moves.is_empty():record.initial=fen
 if replay_index<0:stage.set_board(fen,last if have_new_move else "",last)
 selected="";stage.mark(selected,[])
 var key:=" ".join(fen.split(" ",false).slice(0,4))
 seen[key]=int(seen.get(key,0))+1
 if legal.is_empty():
  _end(("Мат. Ты проиграл" if _player_turn() else "Мат. Ты выиграл") if in_check else "Ничья: пат",("loss" if _player_turn() else "win") if in_check else "draw")
  return
 if int(seen[key])>=5 or int(fen.get_slice(" ",4))>=150 or _dead_position(fen):
  _end("Ничья");return
 if _player_turn():
  pending=false
  _end_opening_loading()
  state_label.text="Твой ход · шах!" if in_check else "Твой ход"
 else:
  pending=true
  state_label.text="Бобр думает…"
  if not engine.request_best(moves,base_fen):_engine_failed("Stockfish не начал расчёт")

func _dead_position(fen:String)->bool:
 var minor:=""
 var colors_seen:Dictionary={}
 var index:=0
 for p in fen.get_slice(" ",0):
  if p=="/":continue
  if p.is_valid_int():index+=int(p);continue
  if p.to_lower() in ["p","r","q"]:return false
  if p.to_lower() in ["n","b"]:
   minor+=p.to_lower()
   if p.to_lower()=="b":colors_seen[(index%8+floori(index/8.0))%2]=true
  index+=1
 return minor.length()<=1 or (not minor.contains("n") and colors_seen.size()==1)

func _best_move(move:String)->void:
 if phase!="game" or _player_turn():return
 if not move in legal:
  _engine_failed("Stockfish вернул неожиданный ход");return
 _play(move)

func _play(move:String)->void:
 pending_san=Record.san_before_move(current_fen,move,legal)
 moves.append(move)
 selected="";stage.mark(selected,[])
 game.sound.play_sfx("latch")
 _refresh_position()

func select_square(square:String)->void:
 if phase!="game" or pending or not _player_turn() or promotion.visible or replay_index>=0:return
 if square.is_empty():return
 if not selected.is_empty():
  var possible:Array[String]=[]
  for move in legal:
   if move.begins_with(selected+square):possible.append(move)
  if possible.size()==1:
   _play(possible[0]);return
  if possible.size()>1:
   choices=possible;promotion.show();return
 var targets:Array[String]=[]
 for move in legal:
  if move.begins_with(square):
   var dest:=move.substr(2,2)
   if not dest in targets:targets.append(dest)
 selected=square if not targets.is_empty() else ""
 stage.mark(selected,targets)

func _cancel_promotion()->void:
 promotion.hide();choices.clear()

func _promote(kind:String)->void:
 if not promotion.visible:return
 for move in choices:
  if move.ends_with(kind):
   promotion.hide()
   _play(move)
   return

func _request_hint()->void:
 if phase!="game" or pending or not _player_turn() or promotion.visible or replay_index>=0:return
 pending=true;hint_waiting=true
 state_label.text="Stockfish ищет ход…"
 if not engine.request_hint(moves,base_fen):_engine_failed("Движок не начал расчёт подсказки.")

func _hint_move(move:String)->void:
 if not hint_waiting or phase!="game":return
 hint_waiting=false;pending=false
 if move in legal:
  state_label.text="Подсказка: %s → %s"%[move.substr(0,2),move.substr(2,2)]
  selected=move.substr(0,2)
  var targets:Array[String]=[move.substr(2,2)]
  stage.mark(selected,targets)
 else:state_label.text="Твой ход"

func _concede()->void:
 if phase=="game" and held_stake>0:_end("Ты сдал партию","loss")

func _settle(result:String)->int:
 var payout:=Terms.payout(held_stake,result)
 game.money+=payout
 held_stake=0
 pending_stake=0
 return payout

func _end(message:String,result:String="draw")->void:
 var amount:=held_stake
 _settle(result)
 record.result="1/2-1/2" if result=="draw" else ("1-0" if (result=="win")== (colors=="white") else "0-1")
 phase="done";pending=true
 concede.disabled=true
 state_label.text="Партия завершена"
 stage.mark("",[])
 var money_result:="Ставка возвращена" if result=="draw" else ("Выигрыш: +$%d"%amount if result=="win" else "Проигрыш: −$%d"%amount)
 end_text.text=message+"\n"+money_result;end_card.visible=not history_panel.visible;promotion.hide()
 _refresh_history()
 _stop_engine()

func _engine_failed(reason:String)->void:
 var returned:=_settle("void")
 phase="done"
 _back_to_menu()
 feedback.text=reason+(" Ставка возвращена." if returned>0 else "")

func _back_to_menu()->void:
 if held_stake>0:return
 phase="menu"
 _stop_engine()
 hud.hide();menu.show()
 _elo_changed(elo_picker.value)

func _end_opening_loading()->void:
 if is_instance_valid(_opening_loader) and is_instance_valid(game):
  game.end_loading(_opening_loader)
 _opening_loader=null

func _stop_engine()->void:
 _end_opening_loading()
 if is_instance_valid(engine):
  engine.stop()
  engine.queue_free()
 engine=null

func _clock(value:float)->String:
 var seconds:=ceili(value)
 return "%02d:%02d"%[floori(seconds/60.0),seconds%60]

func _process(dt:float)->void:
 if is_instance_valid(stage):stage.effects_muted=game.sound.muted
 if phase=="enter":
  age+=dt;_transition(age)
 if not hud.visible:return
 if not is_equal_approx(current_view,camera_rail.value):
  current_view=lerpf(current_view,camera_rail.value,1.0-exp(-16.0*dt))
  if absf(current_view-camera_rail.value)<.001:current_view=camera_rail.value
  ViewRig.apply(stage.camera,current_view)
 var frame:=smoothstep(0.0,1.0,current_view)
 stage.camera.fov=lerpf(49.0,44.0,frame)+(5.5 if history_panel.visible else .0)
 stage.composition_pan=-.09 if history_panel.visible else .0
 hint_button.disabled=phase!="game" or pending or not _player_turn() or promotion.visible or replay_index>=0
 concede.disabled=phase!="game" or held_stake<=0
 if clock_enabled and held_stake>0 and _opening_loader==null and phase=="game" and focus_present and not exit_prompt.visible:
  var color:=int(active=="b")
  remaining[color]=maxf(0.0,remaining[color]-dt)
  if remaining[color]<=0.0:_end("Время вышло. "+("Ты проиграл" if _player_turn() else "Ты выиграл"),"loss" if _player_turn() else "win")
 white_clock.text="БЕЛЫЕ   "+(_clock(remaining[0]) if clock_enabled else "—")
 black_clock.text="ЧЁРНЫЕ  "+(_clock(remaining[1]) if clock_enabled else "—")
 white_clock.modulate.a=1.0 if active=="w" else .62
 black_clock.modulate.a=1.0 if active=="b" else .62

func _gui_input(event:InputEvent)->void:
 if not surface.visible or phase!="game" or exit_prompt.visible or replay_index>=0:return
 if event is InputEventMouse:
  if event.device==InputEvent.DEVICE_ID_EMULATION:return
  if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
   select_square(stage.square_at(event.position*Vector2(sub.size)/size))
   accept_event()
 elif event is InputEventScreenTouch:
  if event.pressed and pointer_id<0:
   pointer_started=event.position
   pointer_id=event.index;pass_pointer=true
  elif pass_pointer and pointer_id==event.index:
   pointer_id=-1;pass_pointer=false
   if not event.canceled and pointer_started.distance_to(event.position)<18.0:
    select_square(stage.square_at(event.position*Vector2(sub.size)/size))
  accept_event()

func set_focused(value:bool)->void:
 focus_present=value
 if not value:pass_pointer=false;pointer_id=-1

func cancel()->void:
 if phase=="closed":return
 if is_instance_valid(history_panel) and history_panel.visible:
  _toggle_history();return
 if promotion.visible:
  _cancel_promotion();return
 if is_instance_valid(_opening_loader):
  _settle("void")
  _leave()
  return
 if phase=="game" and held_stake>0:
  if exit_prompt.visible:
   exit_prompt.hide()
  else:exit_prompt.popup_centered()
  return
 _leave()

func _leave()->void:
 if phase=="closed":return
 _settle("loss")
 phase="closed"
 _stop_engine()
 closed.emit()

func _exit_tree()->void:
 _stop_engine()
