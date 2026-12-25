extends Control
const MenuStyle=preload("res://scripts/systems/service_menu_style.gd")
const SceneResolution=preload("res://scripts/systems/scene_resolution.gd")
const FullFrame=preload("res://scripts/systems/full_frame.gd")
signal closed
const Rules=preload("res://scripts/twenty_one/rules.gd")
const Stage=preload("res://scripts/twenty_one/stage.gd")
const Rift=preload("res://scripts/jigota/rift.gdshader")
const GOLD=Color("#e8c58f")
const PAPER=Color("#f6e7d2")
const MUTE=Color("#ba959d")
var game
var source:=Vector2.ZERO
var stage:Stage
var sub:SubViewport
var surface:TextureRect
var transition:ColorRect
var gradient:ShaderMaterial
var lobby:Control
var hud:Control
var rules_card:Panel
var picker:OptionButton
var stake:SpinBox
var funding:Label
var explanation:Label
var start_button:Button
var hit_button:Button
var stand_button:Button
var again_button:Button
var summary:Label
var bank_label:Label
var dealer_label:Label
var player_label:Label
var exit_prompt:ConfirmationDialog
var phase:="entry"
var age:=0.0
var rng:=RandomNumberGenerator.new()
var deck:Array[int]=[]
var player:Array[int]=[]
var dealer:Array[int]=[]
var held:=0
var dealer_id:=0
var dealer_visible:=false
var result:=""
var serial:=0

func setup(owner,origin:Vector2)->void:
 game=owner;source=origin

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 clip_contents=true
 rng.randomize()
 sub=SubViewport.new()
 sub.own_world_3d=true;sub.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 add_child(sub)
 stage=Stage.new();sub.add_child(stage);stage.setup()
 surface=TextureRect.new()
 surface.texture=sub.get_texture()
 surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
 surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 add_child(surface);SceneResolution.watch(surface,sub,false,Viewport.MSAA_2X);surface.hide()
 var before:=get_children()
 _ui()
 FullFrame.mount_ui(self,get_children().filter(func(node):return node not in before))
 transition=ColorRect.new()
 transition.mouse_filter=Control.MOUSE_FILTER_IGNORE
 transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 gradient=ShaderMaterial.new();gradient.shader=Rift
 transition.material=gradient;add_child(transition)
 _dive(0)
 game.sound.play_sfx("page")

func _skin(tint:Color,line:Color)->StyleBoxFlat:
 var b:=StyleBoxFlat.new()
 b.bg_color=tint;b.border_color=line
 b.set_border_width_all(1);b.set_corner_radius_all(8)
 return b

func _panel(parent:Node,box:Rect2)->Panel:
 var n:=Panel.new()
 n.position=box.position;n.size=box.size
 n.mouse_filter=Control.MOUSE_FILTER_IGNORE
 n.add_theme_stylebox_override("panel",MenuStyle.box(Color("#192725f5"),MenuStyle.EDGE))
 parent.add_child(n);return n

func _label(parent:Node,value:String,box:Rect2,px:int,tint:=PAPER)->Label:
 var l:=Label.new()
 l.position=box.position;l.size=box.size;l.text=value
 l.add_theme_font_override("font",MenuStyle.TITLE if px>=24 else MenuStyle.TEXT)
 l.add_theme_font_size_override("font_size",px)
 l.add_theme_color_override("font_color",tint)
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 parent.add_child(l);return l

func _button(parent:Node,value:String,box:Rect2,call:Callable)->Button:
 var b:=Button.new()
 b.position=box.position;b.size=box.size;b.text=value
 b.focus_mode=Control.FOCUS_NONE
 MenuStyle.action(b,value=="Сдать карты" or value=="Следующая партия")
 b.pressed.connect(call)
 parent.add_child(b);return b

func _ui()->void:
 lobby=Control.new();lobby.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(lobby);lobby.hide()
 var card:=_panel(lobby,Rect2(24,43,333,455))
 _label(card,"САЛОН XXI",Rect2(20,15,295,36),31,GOLD)
 _label(card,"ОЧКО  /  %s"%game.home_room.twenty_one_room_title(),Rect2(21,54,290,22),13,MUTE)
 _label(card,"КРУПЬЕ",Rect2(21,96,290,18),12,GOLD)
 picker=OptionButton.new()
 picker.position=Vector2(21,119);picker.custom_minimum_size=Vector2(290,48)
 for row in Rules.DEALERS:picker.add_item(row.name)
 MenuStyle.action(picker)
 picker.get_popup().add_theme_constant_override("v_separation",24)
 card.add_child(picker)
 _label(card,"СТАВКА ИЗ ИГРОВОГО КОШЕЛЬКА",Rect2(21,177,290,18),12,GOLD)
 stake=SpinBox.new();stake.position=Vector2(21,202)
 stake.custom_minimum_size=Vector2(111,48);stake.min_value=1;stake.step=1
 card.add_child(stake)
 funding=_label(card,"",Rect2(146,199,163,42),14,PAPER)
 explanation=_label(card,"",Rect2(21,254,290,47),13,MUTE)
 explanation.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 start_button=_button(card,"Сдать карты",Rect2(21,311,290,50),start)
 _button(card,"Правила стола",Rect2(21,367,141,48),_show_rules)
 _button(card,"В дом",Rect2(170,367,141,48),cancel)
 _label(card,"36 КАРТ  ·  БЕЗ РЕАЛЬНЫХ ДЕНЕГ",Rect2(21,426,290,17),11,MUTE)
 picker.item_selected.connect(_dealer_changed)
 stake.value_changed.connect(func(_v:float):_funds())
 hud=Control.new();hud.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(hud);hud.hide()
 var strip:=_panel(hud,Rect2(18,15,225,107))
 dealer_label=_label(strip,"",Rect2(11,7,202,22),13,GOLD)
 player_label=_label(strip,"",Rect2(11,35,202,28),19,PAPER)
 bank_label=_label(strip,"",Rect2(11,69,202,22),13,MUTE)
 _button(hud,"В дом",Rect2(824,15,118,48),cancel)
 var footer:=_panel(hud,Rect2(245,432,470,97))
 summary=_label(footer,"",Rect2(12,4,446,37),16,GOLD)
 summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 hit_button=_button(footer,"Ещё карту",Rect2(52,44,172,48),hit)
 stand_button=_button(footer,"Пас",Rect2(242,44,172,48),stand)
 again_button=_button(footer,"Следующая партия",Rect2(106,44,258,48),_return_to_lobby)
 again_button.hide()
 rules_card=_panel(self,Rect2(153,94,655,352))
 rules_card.mouse_filter=Control.MOUSE_FILTER_STOP
 _label(rules_card,"ПРАВИЛА САЛОНА",Rect2(24,18,606,40),26,GOLD)
 var text:=_label(rules_card,Rules.HELP+"\nПобеда приносит чистый выигрыш в размер ставки. Игра только на игровые деньги.",Rect2(24,75,603,187),17,PAPER)
 text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 _button(rules_card,"За стол",Rect2(24,279,605,48),func():rules_card.hide())
 rules_card.hide()
 exit_prompt=ConfirmationDialog.new()
 exit_prompt.title="Покинуть стол?"
 exit_prompt.dialog_text="Если уйти сейчас, ставка останется в салоне."
 exit_prompt.ok_button_text="Выйти и потерять ставку"
 exit_prompt.cancel_button_text="Остаться"
 exit_prompt.confirmed.connect(_leave)
 exit_prompt.min_size=Vector2i(440,150)
 add_child(exit_prompt)
 exit_prompt.get_ok_button().custom_minimum_size.y=48.0
 exit_prompt.get_cancel_button().custom_minimum_size.y=48.0
 _dealer_changed(0)

func _show_rules()->void:
 rules_card.show()

func _dealer_changed(which:int)->void:
 dealer_id=which;stage.set_dealer(which)
 var minimum:=int(Rules.DEALERS[which].minimum)
 stake.set_block_signals(true)
 stake.min_value=minimum;stake.max_value=maxi(minimum,int(game.money));stake.value=minimum
 stake.set_block_signals(false)
 _funds()

func _funds()->void:
 var row:Dictionary=Rules.DEALERS[dealer_id]
 funding.text="Минимум $%d\nКошелёк $%d"%[row.minimum,game.money]
 explanation.text="%s берёт карты, пока у него меньше %d очков."%[row.name,row.stand]
 start_button.disabled=not Rules.valid_wager(int(stake.value),int(game.money),dealer_id)

func _dive(elapsed:float)->void:
 var f:=clampf(elapsed/.78,0.0,1.0)
 var focus:Vector2=(get_global_transform_with_canvas()*source)/get_viewport_rect().size
 gradient.set_shader_parameter("focus_uv",focus)
 gradient.set_shader_parameter("surge",sin(f*PI)*.78)
 gradient.set_shader_parameter("tunnel",.86*pow(smoothstep(0,.62,f),2.0) if f<=.62 else .17*(1.0-f))
 gradient.set_shader_parameter("darken",smoothstep(.22,.49,f)*(1.0-smoothstep(.57,1.0,f)))
 if f>=.54 and not surface.visible:
  surface.show();game.home_room.hide()
 if f>=1.0:
  phase="lobby";transition.hide();lobby.show()

func _process(dt:float)->void:
 if phase=="entry":
  age+=dt;_dive(age)

func start()->void:
 if phase!="lobby" or rules_card.visible:return
 if stake.get_line_edit().has_focus():stake.apply()
 var requested:=int(stake.value)
 if not Rules.valid_wager(requested,int(game.money),dealer_id):
  _funds();return
 game.money-=requested;held=requested
 serial+=1
 var ticket:=serial
 deck=Rules.shuffled(rng)
 player.clear();dealer.clear();result=""
 stage.clear_cards();stage.set_bank(requested)
 dealer_visible=false
 phase="dealing";lobby.hide();hud.show()
 _hud("Крупье сдаёт карты…")
 for to_dealer:bool in [false,true,false,true]:
  if not _deal(to_dealer,to_dealer and dealer.size()==1):return
  await get_tree().create_timer(.26).timeout
  if not _same(ticket):return
 phase="player";_hud("Твой ход")

func _same(ticket:int)->bool:
 return serial==ticket and phase!="closed" and is_inside_tree()

func _deal(to_dealer:bool,covered:bool)->bool:
 if deck.is_empty():
  _settle("void");return false
 var card:int=deck.pop_back()
 var hand:=dealer if to_dealer else player
 hand.append(card)
 stage.deal(card,to_dealer,covered)
 game.sound.play_sfx("page")
 return true

func _hud(message:String)->void:
 var row:Dictionary=Rules.DEALERS[dealer_id]
 dealer_label.text="%s  /  %s"%[row.name,str(Rules.total(dealer)) if dealer_visible else "••"]
 player_label.text="Твои очки: %d"%Rules.total(player)
 bank_label.text="Ставка $%d  ·  банк $%d"%[held,held*2] if held>0 else "Кошелёк $%d"%game.money
 summary.text=message
 var choosing:=phase=="player"
 hit_button.disabled=not choosing or Rules.total(player)>=21
 stand_button.disabled=not choosing
 again_button.visible=phase=="done"
 hit_button.visible=phase!="done";stand_button.visible=phase!="done"

func hit()->void:
 if phase!="player" or Rules.total(player)>=21:return
 var ticket:=serial
 phase="dealing"
 if not _deal(false,false):return
 _hud("Тебе ещё одну…")
 await get_tree().create_timer(.26).timeout
 if not _same(ticket):return
 if Rules.total(player)>21:
  _settle("loss","Перебор")
 else:
  phase="player";_hud("У тебя 21. Скажи пас." if Rules.total(player)==21 else "Твой ход")

func stand()->void:
 if phase!="player":return
 var ticket:=serial
 phase="dealer";dealer_visible=true
 stage.reveal(dealer[1],1)
 _hud("Крупье раскрывает руку…")
 await get_tree().create_timer(.38).timeout
 if not _same(ticket):return
 var minimum:=int(Rules.DEALERS[dealer_id].stand)
 while Rules.total(dealer)<minimum:
  if not _deal(true,false):return
  _hud("Крупье берёт карту")
  await get_tree().create_timer(.4).timeout
  if not _same(ticket):return
 _settle(Rules.outcome(player,dealer))

func _settle(value:String,reason:="")->void:
 if held<=0:return
 var amount:=held
 held=0
 if value=="win":game.money+=amount*2
 elif value in ["draw","void"]:game.money+=amount
 result=value;phase="done"
 var display:=""
 match value:
  "win":display="Выигрыш: +$%d"%amount
  "draw":display="Ровно. Ставка возвращена"
  "void":display="Раздача отменена. Ставка возвращена"
  _:display="Проигрыш: −$%d"%amount
 if not reason.is_empty():display=reason+"  ·  "+display
 _hud(display)
 stage.set_bank(0)

func _return_to_lobby()->void:
 if phase!="done":return
 stage.clear_cards()
 phase="lobby";hud.hide();lobby.show()
 _dealer_changed(picker.selected)

func cancel()->void:
 if phase=="closed":return
 if rules_card.visible:
  rules_card.hide();return
 if held>0:
  if exit_prompt.visible:exit_prompt.hide()
  else:exit_prompt.popup_centered()
  return
 _leave()

func _leave()->void:
 if phase=="closed":return
 held=0;serial+=1;phase="closed"
 closed.emit()
