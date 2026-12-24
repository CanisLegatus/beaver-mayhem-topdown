extends Control
const FullFrame=preload("res://scripts/systems/full_frame.gd")
signal closed
const Bridge=preload("res://scripts/go/katago.gd")
const Position=preload("res://scripts/go/position.gd")
const Record=preload("res://scripts/go/record.gd")
const Stage=preload("res://scripts/go/stage.gd")
const View=preload("res://scripts/chess/view_rig.gd")
const Terms=preload("res://scripts/chess/table_terms.gd")
const Rift=preload("res://scripts/jigota/rift.gdshader")
const MILK=Color("#f4e9d7")
const GOLD=Color("#e9c989")
const RULES:='{"ko":"POSITIONAL","scoring":"AREA","tax":"NONE","suicide":false,"hasButton":false,"whiteHandicapBonus":"0","friendlyPassOk":false}'
var game
var origin:=Vector2.ZERO
var phase:="enter"
var age:=0.0
var sub:SubViewport
var stage:Stage
var surface:TextureRect
var curtain:ColorRect
var menu:Panel
var hud:Control
var board_choice:OptionButton
var rank_choice:OptionButton
var side_choice:OptionButton
var budget_choice:OptionButton
var stake:SpinBox
var status:Label
var balance:Label
var feedback:Label
var start_button:Button
var pass_button:Button
var zoom:VSlider
var height_rail:VSlider
var dialog:ConfirmationDialog
var engine:Bridge
var _opening_loader:Control
var _model_install:Bridge.ModelCache.Installer
var board:Position
var record:Record
var review_index:=-1
var review_panel:Panel
var review_header:Panel
var live_header:Panel
var review_status:Label
var review_notice:Label
var review_back:Button
var review_next:Button
var history_button:Button
var leave_button:Button
var replay_button:Button
var player:=1
var held:=0
var asked:=0
var move_token:=""
var pointer:=Vector2.INF
var camera_pan:=Vector2.ZERO

func setup(owner,start:Vector2)->void:
 game=owner
 origin=start

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 clip_contents=true
 sub=SubViewport.new();sub.own_world_3d=true;sub.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 add_child(sub)
 stage=Stage.new();sub.add_child(stage);stage.setup()
 surface=TextureRect.new();surface.texture=sub.get_texture();surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 surface.mouse_filter=Control.MOUSE_FILTER_IGNORE;surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 add_child(surface);surface.hide()
 resized.connect(_fit_view);_fit_view()
 var before:=get_children()
 _make_ui()
 FullFrame.mount_ui(self,get_children().filter(func(node):return node not in before))
 curtain=ColorRect.new();curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);curtain.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var field:=ShaderMaterial.new();field.shader=Rift;curtain.material=field;add_child(curtain)
 game.sound.play_sfx("page")

func _fit_view()->void:
 if size.x>0 and size.y>0:sub.size=Vector2i((size*minf(960.0/size.x,540.0/size.y)).round()).max(Vector2i.ONE)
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
 option.fit_to_longest_item=false
 option.custom_minimum_size=Vector2(width,48)
 for item in entries:option.add_item(item)
 option.select(default_index)
 parent.add_child(option)
 return option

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


func _make_ui()->void:
 menu=_plate(self,Rect2(24,24,356,488))
 _label(menu,"ГО  /  ДОМ БОБРА",Rect2(20,13,310,40),27,GOLD)
 _label(menu,"Китайские правила · Коми 7,5 · Без форы",Rect2(20,53,320,27),14)
 _label(menu,"Доска",Rect2(20,88,130,24),16)
 _label(menu,"Камни",Rect2(184,88,130,24),16)
 board_choice=_option(menu,20,114,145,["9 × 9","13 × 13","19 × 19"],0)
 side_choice=_option(menu,184,114,145,["Чёрные","Белые","Случайно"],0)
 _label(menu,"Уровень",Rect2(20,166,162,24),16)
 _label(menu,"Время на ход",Rect2(184,166,140,24),16)
 var ranks:=PackedStringArray()
 for rank:String in Bridge.RANKS:ranks.append("KataGo Max" if rank=="engine" else rank)
 rank_choice=_option(menu,20,192,155,ranks,0)
 budget_choice=_option(menu,184,192,145,["0,5 сек","1 сек","2 сек"],1)
 _label(menu,"Ставка · игровые $",Rect2(20,242,305,26),16)
 stake=_number(menu,Rect2(20,269,308,48),1,999999,1)
 stake.value_changed.connect(func(_v):_refresh_terms())
 balance=_label(menu,"",Rect2(20,319,325,41),15)
 balance.autowrap_mode=TextServer.AUTOWRAP_WORD
 start_button=_button(menu,"Начать партию",Rect2(20,361,308,48),start_match)
 feedback=_label(menu,"",Rect2(20,414,205,64),13)
 feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 _button(menu,"Встать",Rect2(241,429,87,48),cancel)
 menu.hide()
 board_choice.item_selected.connect(func(i):stage.rebuild([9,13,19][i],true))
 rank_choice.item_selected.connect(func(_i):stake.value=_minimum();_refresh_terms())
 hud=Control.new();hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hud.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(hud);hud.hide()
 live_header=_plate(hud,Rect2(23,17,740,40))
 status=_label(live_header,"",Rect2(12,1,717,38),18)
 pass_button=_button(hud,"Пас",Rect2(24,467,109,48),func():play_go(Vector2i(-1,-1)))
 leave_button=_button(hud,"Встать / сдаться",Rect2(146,467,164,48),cancel)
 replay_button=_button(hud,"Новая партия",Rect2(323,467,141,48),_again)
 replay_button.hide()
 history_button=_button(hud,"История",Rect2(477,467,122,48),_open_review)
 _make_review()
 height_rail=_rail(855,"ВИД")
 zoom=_rail(914,"ЗУМ")
 dialog=ConfirmationDialog.new();dialog.title="Закончить партию?"
 dialog.dialog_text="Если встать сейчас, партия будет проиграна, а ставка не вернётся."
 dialog.confirmed.connect(_leave);add_child(dialog)
 stake.value=_minimum();_refresh_terms()

func _make_review()->void:
 review_panel=_plate(hud,Rect2(24,460,735,62))
 review_header=_plate(hud,Rect2(23,17,740,54))
 review_status=_label(review_header,"",Rect2(13,0,710,29),17,GOLD)
 review_notice=_label(review_header,"",Rect2(13,28,710,21),13,MILK)
 review_back=_button(review_panel,"‹  Ход",Rect2(13,6,101,48),func():_review_step(-1))
 review_next=_button(review_panel,"Ход  ›",Rect2(122,6,101,48),func():_review_step(1))
 _button(review_panel,"К началу",Rect2(232,6,108,48),func():_show_review(0))
 _button(review_panel,"Записать SGF",Rect2(349,6,156,48),_export_review)
 _button(review_panel,"Вернуться к партии",Rect2(514,6,207,48),_close_review)
 review_panel.hide();review_header.hide()

func _open_review()->void:
 if not phase in ["turn","result"] or record==null:return
 if is_instance_valid(dialog) and dialog.visible:return
 review_panel.show();review_header.show();live_header.hide()
 review_notice.text=""
 leave_button.hide();pass_button.hide();replay_button.hide();history_button.hide()
 _show_review(record.moves.size())
 _update_camera()

func _show_review(index:int)->void:
 if record==null or not review_panel.visible:return
 review_index=clampi(index,0,record.moves.size())
 var position:=record.view_at(review_index)
 stage.show_review_position(position)
 review_back.disabled=review_index==0
 review_next.disabled=review_index==record.moves.size()
 review_status.text="Разбор · %d / %d · %s · снято %d:%d"%[
  review_index,record.moves.size(),record.describe(review_index),position.captures[1],position.captures[2]]

func _review_step(offset:int)->void:
 if review_index>=0:_show_review(review_index+offset)

func _close_review()->void:
 if review_index<0:return
 review_index=-1
 review_panel.hide();review_header.hide();live_header.show()
 stage.show_review_position(board)
 _update_camera()
 leave_button.show();pass_button.show();history_button.show()
 replay_button.visible=phase=="result"

func _export_review()->void:
 if review_index<0 or record==null:return
 var names:=["Ты","KataGo"] if player==1 else ["KataGo","Ты"]
 var sgf:=record.sgf(names[0],names[1])
 var copied:=DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD)
 if copied:DisplayServer.clipboard_set(sgf)
 var folder:="user://go-games"
 var saved_name:=""
 if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK:
  var stamp:=Time.get_datetime_string_from_system().replace(":", "-")
  var filename:="%s-%d-%d.sgf"%[stamp,OS.get_process_id(),Time.get_ticks_usec()]
  var file:=FileAccess.open(folder.path_join(filename),FileAccess.WRITE)
  if file!=null:
   if file.store_string(sgf):saved_name=filename
   file.close()
 if not saved_name.is_empty():
  review_notice.text="go-games/%s"%saved_name
  if copied:review_notice.text+=" · скопировано"
 elif copied:review_notice.text="SGF скопирован. Записать файл не удалось."
 else:review_notice.text="Не удалось записать SGF."

func _rail(x:float,title:String)->VSlider:
 _plate(hud,Rect2(x-14,123,54,286))
 _label(hud,title,Rect2(x-8,131,48,25),11)
 var rail:=VSlider.new();rail.position=Vector2(x-11,164);rail.size=Vector2(48,225)
 rail.min_value=0;rail.max_value=1;rail.step=.01
 rail.value_changed.connect(func(_v):_update_camera())
 hud.add_child(rail);return rail

func _opponent()->int:
 var rank:=rank_choice.selected
 if rank<7:return 0
 if rank<14:return 1
 if rank<20:return 2
 if rank<25:return 3
 return 4

func _minimum()->int:
 return Terms.MIN_STAKES[_opponent()]

func _refresh_terms()->void:
 stage.set_opponent(_opponent())
 balance.text="%s · от $%d\nВ кошельке $%d"%[stage.opponent_name(),_minimum(),game.money]
 start_button.disabled=phase!="menu" or int(stake.value)<_minimum() or int(stake.value)>int(game.money)

func _update_camera()->void:
 View.apply(stage.camera,height_rail.value)
 var cam:=stage.camera
 cam.fov=lerpf(cam.fov+(8.0 if review_index>=0 else 0.0),26.0,zoom.value)
 cam.position+=Vector3(camera_pan.x,0,camera_pan.y)*zoom.value

func _process(delta:float)->void:
 if phase!="enter":return
 age+=delta
 var t:=clampf(age/.76,0,1)
 var field:=curtain.material as ShaderMaterial
 field.set_shader_parameter("focus_uv",(get_global_transform_with_canvas()*origin)/get_viewport_rect().size)
 field.set_shader_parameter("surge",sin(t*PI)*.74)
 field.set_shader_parameter("tunnel",sin(t*PI)*.69)
 field.set_shader_parameter("darken",smoothstep(.20,.49,t)*(1.0-smoothstep(.57,1.0,t)))
 if t>.53 and not surface.visible:surface.show();game.home_room.hide()
 if t>=1:curtain.hide();menu.show();phase="menu";_refresh_terms()

func start_match()->void:
 if phase!="menu":return
 if stake.get_line_edit().has_focus():stake.apply()
 asked=int(stake.value)
 if asked<_minimum() or asked>int(game.money):_refresh_terms();return
 var board_size:int=[9,13,19][board_choice.selected]
 player=randi_range(1,2) if side_choice.selected==2 else side_choice.selected+1
 var rank:=rank_choice.selected
 var budget:float=[.5,1.0,2.0][budget_choice.selected]
 phase="opening";start_button.disabled=true;feedback.text="Запускаем офлайн KataGo…"
 var loader:Control=game.begin_loading("Запускаем KataGo")
 _opening_loader=loader
 for i in range(2):
  await get_tree().process_frame
  if phase!="opening" or not is_instance_valid(loader) or _opening_loader!=loader or not is_inside_tree():return
 var directory:=""
 if OS.has_feature("android"):
  _model_install=Bridge.ModelCache.Installer.new()
  while not _model_install.advance():
   await get_tree().process_frame
   if phase!="opening" or not is_instance_valid(loader) or _opening_loader!=loader or not is_inside_tree():return
  directory=_model_install.result
  _model_install=null
  if directory.is_empty():
   _void("Не удалось подготовить модели KataGo.")
   return
 _refresh_terms()
 board=Position.new(board_size)
 record=Record.new(board)
 stage.rebuild(board_size,player==1);stage.update_stones(board)
 engine=Bridge.new();add_child(engine)
 engine.answered.connect(_engine_reply);engine.failed.connect(_void)
 if not engine.start(rank,budget,directory):_void("KataGo не установлен для этой сборки.")

func _command(tag:String,cmd:String)->void:
 if is_instance_valid(engine):engine.request(tag,cmd)

func _engine_reply(tag:String,ok:bool,value:String)->void:
 if not ok:
  if tag=="play":
   phase="turn";status.text="Этот ход не разрешён. Выбери другое пересечение.";pass_button.disabled=false;history_button.disabled=false
  else:_void("KataGo отклонил настройку или команду: "+value)
  return
 match tag:
  "version":
   if value.get_slice("+",0)!="1.18.0":_void("Этой версии игры нужен KataGo 1.18.0.");return
   _command("name","name")
  "name":
   if value!="KataGo":_void("Нужен настоящий движок KataGo.");return
   _command("boardsize","boardsize %d"%board.width)
  "boardsize":_command("rules","kata-set-rules "+RULES)
  "rules":_command("komi","komi 7.5")
  "komi":_command("clear","clear_board")
  "clear":
   if int(game.money)<asked:_void("В кошельке недостаточно денег.");return
   held=asked;game.money-=held;menu.hide();hud.show();_next_turn()
  "play","generate":
   var answer:=move_token if tag=="play" else value
   if answer.to_lower()=="resign":
    _finish("Соперник сдался.","win",_color(player)+"+R")
    return
   var color:=board.turn
   var point:=board.point_from(answer)
   if answer.to_lower()=="pass":
    board.pass_turn()
   elif not board.play(point):
    _void("Позиция на столе разошлась с KataGo.");return
   record.append_move(color,point,board)
   if point!=Record.PASS:game.sound.play_sfx("wood")
   stage.update_stones(board)
   if board.consecutive_passes>=2:
    phase="score";status.text="Оба спасовали. KataGo считает очки…";_command("score","final_score")
   else:_next_turn()
  "score":
   var score:=value.to_upper()
   if score in ["0","DRAW","JIGO"]:
    _finish("Ничья.","draw","0")
   elif score.begins_with("B+") or score.begins_with("W+"):
    var won:=(score.begins_with("B+") and player==1) or (score.begins_with("W+") and player==2)
    _finish(("Победа" if won else "Поражение")+" · "+value,"win" if won else "loss",score)
   else:_void("KataGo не вернул итоговый счёт.")

func _next_turn()->void:
 var mine:=board.turn==player
 phase="turn" if mine else "reply"
 pass_button.disabled=not mine
 history_button.disabled=not mine
 status.text=("%s · %d×%d · ставка $%d · снято %d:%d"%["Твой ход" if mine else "Соперник думает…",board.width,board.width,held,board.captures[1],board.captures[2]])
 if not record.moves.is_empty():
  status.text+=" · #%d %s"%[record.moves.size(),record.moves.back().coordinate]
 if mine:_end_opening_loading()
 else:_command("generate","genmove "+_color(board.turn))

func _color(turn:int)->String:
 return "B" if turn==1 else "W"

func play_go(point:Vector2i)->void:
 if phase!="turn" or review_index>=0:return
 var pass_:=point==Vector2i(-1,-1)
 if not pass_ and board.candidate(point).is_empty():return
 move_token=board.coordinate(point)
 phase="reply";pass_button.disabled=true;history_button.disabled=true
 _command("play","play %s %s"%[_color(player),move_token])

func _gui_input(event:InputEvent)->void:
 if not phase in ["turn","result"]:return
 var down:=false
 var up:=false
 var p:=Vector2.ZERO
 if event is InputEventScreenTouch and event.index==0:
  if event.canceled:pointer=Vector2.INF;accept_event();return
  down=event.pressed;up=not event.pressed;p=event.position
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION:
  down=event.pressed;up=not event.pressed;p=event.position
 if down:pointer=p;accept_event()
 if up:
  var distance:=pointer.distance_to(p)
  if distance<16 and review_index<0 and phase=="turn":
   var point:=stage.pick(p*Vector2(sub.size)/size)
   if board.inside(point):play_go(point)
  elif distance>=16 and distance<INF:
   camera_pan=(camera_pan+(pointer-p)*.0037).clamp(Vector2(-.65,-.65),Vector2(.65,.65))
   _update_camera()
  pointer=Vector2.INF;accept_event()

func _settle(outcome:String)->void:
 game.money+=Terms.payout(held,outcome)
 held=0;asked=0

func _end_opening_loading()->void:
 if is_instance_valid(_opening_loader) and is_instance_valid(game):
  game.end_loading(_opening_loader)
 _opening_loader=null

func _stop()->void:
 _end_opening_loading()
 if _model_install!=null:
  _model_install.cancel()
  _model_install=null
 if is_instance_valid(engine):engine.stop();engine.queue_free()
 engine=null

func _finish(message:String,outcome:String,result_sgf:String)->void:
 record.result=result_sgf
 var settled:=held
 _settle(outcome);_stop();phase="result";pass_button.disabled=true
 status.text=message+(" · выигрыш +$%d"%settled if outcome=="win" else (" · ставка возвращена" if outcome=="draw" else " · проигрыш −$%d"%settled))
 replay_button.show()
 history_button.disabled=false

func _again()->void:
 replay_button.hide()
 hud.hide();menu.show();phase="menu";feedback.text="";_refresh_terms()

func _void(reason:String)->void:
 if not reason.is_empty():print("Go: ",reason)
 var refund:=held>0
 _settle("void");_stop();phase="menu"
 menu.show();hud.hide()
 feedback.text=reason.get_slice("\n",0).left(120)+(" Ставка возвращена." if refund else "")
 _refresh_terms()

func cancel()->void:
 if review_index>=0:
  _close_review()
  return
 if is_instance_valid(_opening_loader):
  _settle("void")
  _leave()
  return
 if held>0:dialog.popup_centered()
 else:_leave()

func _leave()->void:
 if phase=="closed":return
 _settle("loss");_stop();phase="closed";closed.emit()

func _exit_tree()->void:
 if held>0:_settle("void")
 _stop()
