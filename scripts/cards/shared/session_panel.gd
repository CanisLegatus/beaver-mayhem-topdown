extends PanelContainer
## Contextual game view. All commands go through a host-owned rules session;
## the visual subtree is disposable. Android taps and PC keyboard/buttons
## use the same legal action payload.
const Board=preload("res://scripts/cards/shared/card_board.gd")
signal close_requested
signal book_requested(game:String)
signal action_requested(action:Dictionary)
signal undo_requested
signal hint_requested
signal auto_requested
signal deadlock_requested
signal finish_requested
var board:Node
var physical_board:Node3D
func attach_spatial(surface:Node3D)->void:
 physical_board=surface
var action_scroll:ScrollContainer
var action_list:VBoxContainer
var status_label:Label
var title_label:Label
var score_label:Label
var undo_button:Button
var hint_button:Button
var auto_button:Button
var deadlock_button:Button
var settle_button:Button
var pool_button:Button
var score_popup:Control
var pool_sheet:Control
var status:Array=[]
var current:Dictionary={}
var players:=1
var _busy:=false
func _ready()->void:
 var skin:=StyleBoxFlat.new();skin.bg_color=Color("#172720f5");skin.border_color=Color("#b9a16d");skin.set_border_width_all(1);skin.set_corner_radius_all(12);skin.content_margin_left=12.;skin.content_margin_right=12.;skin.content_margin_top=8.;skin.content_margin_bottom=8.
 add_theme_stylebox_override("panel",skin)
 var outer:=VBoxContainer.new();outer.add_theme_constant_override("separation",7);add_child(outer)
 var header_row:=HBoxContainer.new();header_row.add_theme_constant_override("separation",6);outer.add_child(header_row)
 title_label=Label.new();title_label.add_theme_font_size_override("font_size",14 if is_instance_valid(physical_board) else 20);title_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header_row.add_child(title_label)
 if is_instance_valid(physical_board):title_label.hide()
 header_row.add_child(_button("Книга",func():book_requested.emit(String(current.get("game","")))))
 header_row.add_child(_button("К смене",func():close_requested.emit()))
 var top:=HFlowContainer.new();top.add_theme_constant_override("h_separation",6);top.add_theme_constant_override("v_separation",4);outer.add_child(top)
 undo_button=_button("Отмена хода",func():undo_requested.emit());top.add_child(undo_button)
 hint_button=_button("Подсказка",func():hint_requested.emit());top.add_child(hint_button)
 auto_button=_button("Собрать авто",func():auto_requested.emit());top.add_child(auto_button)
 deadlock_button=_button("Тупик?",func():deadlock_requested.emit());top.add_child(deadlock_button)
 pool_button=_button("Пуля",_open_pool);pool_button.hide();top.add_child(pool_button)
 status_label=Label.new();status_label.add_theme_color_override("font_color",Color("#d9c894"));status_label.add_theme_font_size_override("font_size",15);status_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;outer.add_child(status_label)
 var body:=HBoxContainer.new();body.size_flags_vertical=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",8);outer.add_child(body)
 if is_instance_valid(physical_board):
  board=physical_board;skin.bg_color=Color("#101b1755");skin.border_color=Color("#b9a16d44");mouse_filter=Control.MOUSE_FILTER_IGNORE;outer.mouse_filter=Control.MOUSE_FILTER_IGNORE;body.mouse_filter=Control.MOUSE_FILTER_IGNORE
 else:
  var test_board:Control=Board.new();board=test_board;test_board.size_flags_horizontal=Control.SIZE_EXPAND_FILL;test_board.size_flags_vertical=Control.SIZE_EXPAND_FILL;body.add_child(test_board)
 board.action_requested.connect(_board_action)
 board.selection_changed.connect(_board_selection)
 var side:=VBoxContainer.new();side.mouse_filter=Control.MOUSE_FILTER_IGNORE if is_instance_valid(physical_board) else Control.MOUSE_FILTER_PASS;side.custom_minimum_size.x=158. if is_instance_valid(physical_board) else 178.;side.size_flags_vertical=Control.SIZE_EXPAND_FILL;body.add_child(side)
 var header:=Label.new();header.text="ДОПУСТИМЫЕ ДЕЙСТВИЯ";header.add_theme_font_size_override("font_size",12);side.add_child(header)
 action_scroll=ScrollContainer.new();action_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;action_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;side.add_child(action_scroll)
 action_list=VBoxContainer.new();action_list.size_flags_horizontal=Control.SIZE_EXPAND_FILL;action_list.add_theme_constant_override("separation",5);action_scroll.add_child(action_list)
 score_label=Label.new();score_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;score_label.add_theme_font_size_override("font_size",12);side.add_child(score_label)
 settle_button=_button("Завершить",func():finish_requested.emit());settle_button.hide();side.add_child(settle_button)
func _board_action(action:Dictionary)->void:
 if not _busy:action_requested.emit(action)
func _board_selection(_zone:String,_card:int)->void:_actions()
func _exit_tree()->void:
 if is_instance_valid(board):
  if board.action_requested.is_connected(_board_action):board.action_requested.disconnect(_board_action)
  if board.selection_changed.is_connected(_board_selection):board.selection_changed.disconnect(_board_selection)
func _button(label:String,callback:Callable)->Button:
 var b:=Button.new();b.text=label;b.custom_minimum_size.y=30. if is_instance_valid(physical_board) else 36.;b.add_theme_font_size_override("font_size",13 if is_instance_valid(physical_board) else 14);b.pressed.connect(callback);return b
func update_view(view:Dictionary,descriptor:Dictionary,can_undo:bool,deal:=false,has_hint:=true,has_auto:=false,has_deadlock:=false)->void:
 current=view.duplicate(true);players=int(descriptor.get("players",1));title_label.text=String(descriptor.get("title",view.get("game","")))
 status_label.text=String(view.get("message",""));score_label.text=_score_text(view.get("score",{}))
 undo_button.visible=players==1;undo_button.disabled=not can_undo
 hint_button.visible=players==1 and has_hint;auto_button.visible=players==1 and has_auto;deadlock_button.visible=players==1 and has_deadlock
 pool_button.visible=view.get("game")=="preferans" and view.get("extra",{}).has("score_table")
 pool_button.get_parent().visible=players==1 or pool_button.visible
 if is_instance_valid(pool_sheet) and pool_button.visible:pool_sheet.set_table(view.extra.score_table)
 settle_button.visible=String(view.get("status","playing"))!="playing"
 board.show_view(view,deal);_actions()
func set_busy(value:bool,message:="")->void:
 _busy=value
 if not message.is_empty():status_label.text=message
 elif not value:status_label.text=String(current.get("message",""))
 _actions()
func notice(message:String)->void:status_label.text=message
func _score_text(value:Variant)->String:
 if value is int or value is float:return "Счёт: %s"%str(value)
 if value is Dictionary:
  var parts:Array[String]=[]
  for key in ["cards_left","moves","points","games","line","pool","hill","net_thirds","stack","pot","stacks"]:
   if value.has(key):parts.append("%s: %s"%[{"cards_left":"Осталось","moves":"Ходы","points":"Очки","games":"Игры","line":"Запись","pool":"Пуля","hill":"Гора","net_thirds":"Баланс (⅓ виста)","stack":"Фишки","stacks":"Фишки","pot":"Банк"}[key],str(value[key])])
  return "\n".join(parts)
 return ""
func _actions()->void:
 if not is_instance_valid(action_list):return
 for child in action_list.get_children():action_list.remove_child(child);child.queue_free()
 if _busy:return
 var possible:Array=board.available_actions()
 # Avoid hundreds of Controls in large solitaires. The player can select
 # any source to get its full destination list. Always show command actions.
 if is_instance_valid(physical_board) and board.selected_zone.is_empty():
  var commands:Array=[]
  for a:Dictionary in possible:
   if String(a.get("from","")) in ["","stock"] or String(a.get("type","")) in ["draw","pass","fold","call","check","raise","all_in","bid","double","redouble","take"]:commands.append(a)
  possible=commands
 elif players==1 and board.selected_zone.is_empty():
  var commands:Array=[];var moves:Array=[]
  for a:Dictionary in possible:
   if String(a.get("from","")) in ["","stock"] or String(a.get("type",""))!="move":commands.append(a)
   else:moves.append(a)
  possible=commands+moves.slice(0,20)
 for a:Dictionary in possible:
  var label:=String(a.get("label",a.get("id","Ход")))
  # A variable legal raise is not expanded into thousands of buttons.
  if a.has("min") and a.has("max"):
   var row:=HBoxContainer.new();action_list.add_child(row)
   var amount:=SpinBox.new();amount.min_value=float(a.min);amount.max_value=float(a.max);amount.step=1.;amount.value=amount.min_value;amount.custom_minimum_size.x=90.;row.add_child(amount)
   var b:=_button(label,func():var chosen:=a.duplicate(true);chosen.amount=int(amount.value);action_requested.emit(chosen));row.add_child(b)
  else:
   var btn:=_button(label,func():action_requested.emit(a.duplicate(true)));btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL;btn.tooltip_text=label;action_list.add_child(btn)

func _open_pool()->void:
 if is_instance_valid(score_popup):score_popup.queue_free();score_popup=null;return
 var path:="res://scripts/cards/preferans/score_table.gd"
 if not ResourceLoader.exists(path):return
 var sheet:Control=load(path).new();pool_sheet=sheet
 var popup:=Panel.new();score_popup=popup;add_child(popup);popup.z_index=80;popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var outer:=VBoxContainer.new();popup.add_child(outer);outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);outer.add_child(_button("Закрыть пулю",func():popup.queue_free();score_popup=null))
 sheet.size_flags_vertical=Control.SIZE_EXPAND_FILL;outer.add_child(sheet);sheet.set_table(current.extra.score_table)
