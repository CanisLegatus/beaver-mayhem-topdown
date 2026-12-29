extends Control
## Mount under the guard UI (above cards, below intrusion controls).
## Retained on close so the live deal survives watching the yard.
signal closed
signal round_started
signal suspicious_paw
signal action_committed(by_dog:bool,action:StringName,slot:int,advantage:bool,result:StringName,waiting_on_player:bool)

const Rules := preload("res://scripts/minigames/guard_durak_rules.gd")
const Foolfish := preload("res://scripts/minigames/guard_foolfish.gd")
const Stakes := preload("res://scripts/minigames/guard_durak_stake.gd")
const INK := Color("#281912")
const IVORY := Color("#f9e8c2")
const MUTED := Color("#dcc098")
const GOLD := Color("#ffcf77")
const GREEN := Color("#496650")
const DARK := Color("#14241e")

# Shared immutable theme resources; controls retain their own selection, focus,
# accessibility and signals. Construct once per shift, release with the panel.
var _hand_buttons: Array[Button] = []
var _hand_state: Array[int] = []
var _hand_starts: Array[Dictionary] = []
var _card_normal: Array[StyleBoxFlat] = []
var _card_disabled: Array[StyleBoxFlat] = []
var _card_hover: StyleBoxFlat
var _card_pressed: StyleBoxFlat
var _action_styles: Array[StyleBoxFlat] = []

var rules := Rules.new()
var _foolfish := Foolfish.new()
var _started := false
var _scheduled := false
var _presenting_move := false
var _ticket := 0
var _selected := -1
var _header: Label
var _status: Label
var _center: HBoxContainer
var _cards: HFlowContainer
var _actions: HBoxContainer
var _note: Label
var lab_diagnostics := false
var _move_source: Label
var _scroll: ScrollContainer
var _clock := ""
var _alert := false
var _stakes
var _stake_warning := ""

func bind_wallet(night: Dictionary, read: Callable, change: Callable) -> void:
	_stakes = Stakes.new()
	_stakes.setup(night, read, change)
	_started = _stakes.restore(rules)

func has_live_deal() -> bool:
	return _started and rules.result == "live"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_prepare_styles()
	_build()
	_prepare_hand()
	hide()
	visibility_changed.connect(_watch_visibility)

func _exit_tree() -> void:
	_foolfish.cancel()

func _watch_visibility() -> void:
	# Books and the surrounding shift screen can hide us without the close button.
	if not is_visible_in_tree():
		_foolfish.cancel()
		_ticket += 1
		_scheduled = false
	elif _started and rules.turn() == Rules.DOG:
		_schedule_dog()

func open_game(seed_value := -1) -> void:
	if not _started and _stakes == null:
		_start(seed_value if seed_value >= 0 else randi())
	if _started and _stakes != null and _stakes.on_return(rules):
		suspicious_paw.emit()
	show()
	_refresh()

func close_game() -> void:
	if not visible:
		return
	_ticket += 1
	_scheduled = false
	_presenting_move = false
	if has_live_deal() and _stakes != null:
		_stakes.mark_away()
	hide()
	closed.emit()

func hold_presented_move() -> void:
	_presenting_move = true

func release_presented_move() -> void:
	if not _presenting_move:
		return
	_presenting_move = false
	if visible:
		_refresh()

func set_shift_context(clock_text: String, alert_active: bool) -> void:
	if clock_text == _clock and alert_active == _alert:
		return
	_clock = clock_text
	_alert = alert_active
	if _header != null:
		if _started:
			_update_header()
		elif visible:
			_header.text = "Кошелёк: $%d  ·  %s%s" % [int(_stakes.balance.call()), _clock, "  ·  Двор!" if _alert else ""]

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	close_game()

func _start(seed_value: int) -> void:
	_ticket += 1
	_scheduled = false
	_selected = -1
	_foolfish.cancel()
	_started = true
	rules.begin(seed_value)
	if _move_source != null:
		_move_source.text = "Ожидание хода"
	round_started.emit()

func _style(bg: Color, edge: Color, radius: int, margin := 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	for side in [SIDE_TOP, SIDE_LEFT, SIDE_BOTTOM, SIDE_RIGHT]:
		s.set_content_margin(side, margin)
	return s

func _prepare_styles() -> void:
	for accent: Color in [Color("#a38967"), Color("#efad42")]:
		_card_normal.append(_style(IVORY, accent, 5))
		for bg: Color in [Color("#d6c6a9"), Color("#c5b08b")]:
			_card_disabled.append(_style(bg, accent, 5))
	_card_hover = _style(Color("#fff3d3"), GOLD, 5)
	_card_pressed = _style(Color("#f4ca7a"), GOLD, 5)
	for strong: bool in [false, true]:
		_action_styles.append(_style(GOLD if strong else GREEN, Color("#94794f"), 6, 9))
		_action_styles.append(_style(Color("#ffe7a7") if strong else Color("#547c61"), GOLD, 6, 9))
		_action_styles.append(_style(Color("#dbb052") if strong else Color("#344d3a"), GOLD, 6, 9))

func _label(words: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(words: String, callback: Callable, strong := false) -> Button:
	var btn := Button.new()
	btn.text = words
	btn.custom_minimum_size = Vector2(48, 44)
	btn.add_theme_font_size_override("font_size", 17)
	btn.add_theme_color_override("font_color", INK if strong else IVORY)
	btn.add_theme_color_override("font_hover_color", INK if strong else IVORY)
	btn.add_theme_color_override("font_pressed_color", INK if strong else IVORY)
	var base := 3 if strong else 0
	btn.add_theme_stylebox_override("normal", _action_styles[base])
	btn.add_theme_stylebox_override("hover", _action_styles[base + 1])
	btn.add_theme_stylebox_override("pressed", _action_styles[base + 2])
	_connect_activation(btn, callback)
	return btn

func _connect_activation(button: Button, callback: Callable, starts: Dictionary = {}) -> void:
	button.pressed.connect(callback)
	button.gui_input.connect(func(event: InputEvent) -> void:
		if Input.emulate_mouse_from_touch or button.disabled:
			return
		if event is InputEventScreenDrag and starts.has(event.index):
			if Vector2(starts[event.index]).distance_to(event.position) > 16.0:
				starts.erase(event.index)
			return
		if not event is InputEventScreenTouch:
			return
		if event.pressed:
			starts[event.index] = event.position
			return # Let the enclosing ScrollContainer see the beginning of a gesture.
		var start: Vector2 = starts.get(event.index, Vector2.INF)
		starts.erase(event.index)
		if not event.canceled and Rect2(Vector2.ZERO, button.size).has_point(event.position) and start.distance_to(event.position) <= 16.0:
			button.accept_event()
			callback.call())

func _build() -> void:
	var veil := ColorRect.new()
	veil.color = Color("#0e1410b8")
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 7)
	var shell := PanelContainer.new()
	margin.add_child(shell)
	shell.add_theme_stylebox_override("panel", _style(DARK, Color("#856c48"), 12, 4))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	shell.add_child(column)
	var bar := HBoxContainer.new()
	column.add_child(bar)
	var title := _label("Дурак с Жучкой", IVORY, 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	var back := _button("Отложить", close_game)
	back.tooltip_text = "Партию можно продолжить после проверки двора"
	bar.add_child(back)
	_header = _label("", GOLD, 17)
	_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_header)
	_status = _label("", IVORY, 16)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	if lab_diagnostics:
		_move_source = _label("Ожидание хода", MUTED, 14)
		_move_source.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(_move_source)

	var felt := PanelContainer.new()
	felt.custom_minimum_size.y = 116
	felt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	felt.add_theme_stylebox_override("panel", _style(Color("#263e2f"), Color("#627051"), 10, 4))
	column.add_child(felt)
	var table_scroll := ScrollContainer.new()
	table_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	felt.add_child(table_scroll)
	_center = HBoxContainer.new()
	_center.alignment = BoxContainer.ALIGNMENT_CENTER
	_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_center.add_theme_constant_override("separation", 4)
	table_scroll.add_child(_center)

	_note = _label("", MUTED, 15)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_note)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size.y = 62
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_scroll)
	_cards = HFlowContainer.new()
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards.alignment = FlowContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("h_separation", 5)
	_cards.add_theme_constant_override("v_separation", 4)
	_scroll.add_child(_cards)
	_actions = HBoxContainer.new()
	_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_actions)

func _update_header() -> void:
	var watch := "  ·  " + _clock if not _clock.is_empty() else ""
	_header.text = "Козырь %s  ·  Колода %d  ·  Жучка %d%s%s" % [
		Rules.name_card(rules.trump_card), rules.stock.size(), rules.hands[Rules.DOG].size(),
		watch, "  ·  Двор!" if _alert else ""]
	if _stakes != null:
		_header.text += "  ·  Ставка $%d" % _stakes.amount()
	_header.add_theme_color_override("font_color", Color("#ffac75") if _alert else GOLD)

func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func _card(card: int, actionable: bool, selected: bool, callback: Callable) -> Button:
	var b := Button.new()
	b.text = Rules.name_card(card)
	b.custom_minimum_size = Vector2(47, 58)
	b.disabled = not actionable
	var red := Rules.suit(card) in [1, 2]
	var color := Color("#902d2f") if red else INK
	b.add_theme_font_size_override("font_size", 21)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, color)
	b.add_theme_color_override("font_disabled_color", color.darkened(0.10))
	var trump := int(Rules.suit(card) == rules.trump())
	b.add_theme_stylebox_override("normal", _card_pressed if selected else _card_normal[trump])
	b.add_theme_stylebox_override("hover", _card_hover)
	b.add_theme_stylebox_override("pressed", _card_pressed)
	b.add_theme_stylebox_override("disabled", _card_disabled[2 * trump + int(selected)])
	if actionable:
		_connect_activation(b, callback)
	return b

# Every card has a stable button AND callback. Only cards in the human hand
# are visible and active. Hidden nodes don't contribute to HFlow layout.
func _prepare_hand() -> void:
	for id in 36:
		var b := _card(id, false, false, Callable())
		var starts := {}
		_connect_activation(b, _choose_card.bind(id), starts)
		b.hide()
		_cards.add_child(b)
		b.get_combined_minimum_size()
		_hand_buttons.append(b)
		_hand_starts.append(starts)
		_hand_state.append(4 * int(Rules.suit(id) == rules.trump()))

func _show_hand(hand: Array, moves: Array[Dictionary]) -> void:
	var visible_ids := 0
	var legal_ids := 0
	for m in moves:
		if int(m.card) >= 0:
			legal_ids |= 1 << int(m.card)
	for index in hand.size():
		var id: int = hand[index]
		visible_ids |= 1 << id
		var b := _hand_buttons[id]
		var trump := int(Rules.suit(id) == rules.trump())
		var selected := int(id == _selected)
		var allowed := int((legal_ids & (1 << id)) != 0)
		var state := 4 * trump + 2 * selected + allowed
		if _hand_state[id] != state:
			var previous := _hand_state[id]
			if (previous & 1) != allowed:
				b.disabled = allowed == 0
			if (previous >> 1) != (state >> 1):
				b.begin_bulk_theme_override()
				b.add_theme_stylebox_override("normal", _card_pressed if selected else _card_normal[trump])
				b.add_theme_stylebox_override("disabled", _card_disabled[2 * trump + selected])
				b.end_bulk_theme_override()
			_hand_state[id] = state
		if not b.visible: b.show()
		if b.get_index() != index: _cards.move_child(b, index)
	for id in 36:
		# The old hand was replaced on refresh: a touch which starts before a
		# state transition must not commit an action in the new state.
		_hand_starts[id].clear()
		var b := _hand_buttons[id]
		if b.has_focus(): b.release_focus()
		if b.visible and (visible_ids & (1 << id)) == 0:
			b.hide()
			b.disabled = true
			_hand_state[id] = _hand_state[id] & ~1

func _refresh() -> void:
	if not _started:
		if _stakes != null:
			_clear(_center)
			_show_hand([], [])
			_clear(_actions)
			_header.text = "Кошелёк: $%d" % int(_stakes.balance.call())
			if not _clock.is_empty():
				_header.text += "  ·  " + _clock
			if _alert:
				_header.text += "  ·  Двор!"
			_status.text = "Выбери ставку"
			_center.add_child(_label("Жучка ждёт раздачи", IVORY, 20))
			_note.text = _stake_warning if not _stake_warning.is_empty() else ("Не хватает игровых денег." if not _stakes.available(Stakes.AMOUNTS[0]) else "Победа: ставка и столько же сверху. Ничья: возврат.
Незаконченная партия к концу смены: ставка сгорает.")
			for amount: int in Stakes.AMOUNTS:
				var button := _button("Играть за $%d" % amount, _start_paid.bind(amount), true)
				button.disabled = not _stakes.available(amount)
				_actions.add_child(button)
		return
	_update_header()
	var scroll_before := _scroll.scroll_vertical
	_clear(_center)
	_clear(_actions)
	var moves: Array[Dictionary] = []
	if not _presenting_move:
		moves = rules.legal(Rules.HUMAN)
	for i in range(rules.table.size()):
		var pair: Array = rules.table[i]
		var pile := VBoxContainer.new()
		pile.add_theme_constant_override("separation", 2)
		_center.add_child(pile)
		var selectable: bool = pair[1] == Rules.NONE and _selected >= 0 and {"kind": "defend", "card": _selected, "slot": i} in moves
		pile.add_child(_card(pair[0], selectable, selectable, _target.bind(i)))
		if pair[1] != Rules.NONE:
			pile.add_child(_card(pair[1], false, false, Callable()))
		else:
			var down := _label("↳", MUTED, 15)
			down.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pile.add_child(down)
	if rules.table.is_empty():
		_center.add_child(_label("Стол пока пуст", MUTED, 17))
	var hand: Array = rules.hands[Rules.HUMAN].duplicate()
	hand.sort_custom(func(a: int, b: int) -> bool:
		if (Rules.suit(a) == rules.trump()) != (Rules.suit(b) == rules.trump()):
			return Rules.suit(b) == rules.trump()
		return a < b)
	_show_hand(hand, moves)
	if _presenting_move:
		_status.text = "Жучка двигает карту…"
		_note.text = rules.last
	elif rules.result != "live":
		_status.text = {"win": "Ты выиграл. Жучка требует реванш!", "loss": "Жучка победила!", "draw": "Ничья. Никто не остался с картами."}[rules.result]
		_note.text = "Можно сыграть ещё. Смена идёт."
		if _stakes != null:
			var amount: int = _stakes.amount()
			_note.text = {"win": "Получено $%d (из них $%d — выигрыш)." % [2 * amount, amount], "loss": "Ставка $%d проиграна." % amount, "draw": "Ставка $%d возвращена." % amount}[rules.result]
		_actions.add_child(_button("Новая раздача", _restart, true))
	elif rules.turn() == Rules.DOG:
		_status.text = "Жучка думает…"
		_note.text = rules.last
		_schedule_dog()
	elif rules.attacker == Rules.HUMAN:
		_status.text = "Твой ход" if rules.table.is_empty() else ("Жучка берёт. Подкинешь?" if rules.taking else "Подкинь карту или объяви «Бито»")
		_note.text = rules.last if not rules.last.is_empty() else "Подкидывай только совпадающие достоинства."
	else:
		_status.text = "Твоя защита"
		_note.text = "Выбери, какую карту на столе побить." if _selected >= 0 else "Бей старшей той же масти или козырем."
	for m in moves:
		if m.kind == "take":
			_actions.add_child(_button("Взять карты", _perform.bind(m), true))
		elif m.kind == "end":
			_actions.add_child(_button("Закончить подкидывать" if rules.taking else "Бито", _perform.bind(m), true))
	_scroll.set_deferred("scroll_vertical", scroll_before)

func _start_paid(amount: int) -> void:
	if _started or _stakes == null:
		return
	var seed := randi()
	if not _stakes.begin(amount, seed):
		_stake_warning = "Ставка недоступна."
		_refresh()
		return
	_stake_warning = ""
	_start(seed)
	_refresh()

func _restart() -> void:
	if has_live_deal():
		return
	if _stakes == null:
		_start(randi())
	else:
		_started = false
	_refresh()

func _choose_card(card: int) -> void:
	var choices: Array[Dictionary] = []
	for m in rules.legal(Rules.HUMAN):
		if m.card == card:
			choices.append(m)
	if choices.size() == 1:
		_perform(choices[0])
	elif choices.size() > 1:
		_selected = card if _selected != card else Rules.NONE
		_refresh()

func _target(index: int) -> void:
	if _selected != Rules.NONE:
		_perform({"kind": "defend", "card": _selected, "slot": index})

func _perform(move: Dictionary) -> void:
	if not _presenting_move and rules.play(Rules.HUMAN, move.kind, move.card, move.slot):
		_emit_committed(false,move)
		_selected = -1
		_refresh()

func _schedule_dog() -> void:
	if _scheduled or _presenting_move or not is_visible_in_tree():
		return
	_scheduled = true
	var ticket := _ticket
	var searching := _foolfish.start(rules)
	await get_tree().create_timer(0.50, false).timeout
	if not is_inside_tree() or ticket != _ticket:
		return
	_scheduled = false
	if not is_visible_in_tree() or _presenting_move or rules.turn() != Rules.DOG:
		_foolfish.cancel()
		return
	var move := _foolfish.finish(rules) if searching else {}
	var source := "FoolFish: ход принят" if _move_source != null and not move.is_empty() else ""
	if move.is_empty():
		if _move_source != null:
			source = "Вынужденный ход" if rules.legal(Rules.DOG).size() == 1 else "Локальные правила: резерв"
		move = rules.dog_move()
	if not move.is_empty() and rules.play(Rules.DOG, move.kind, move.card, move.slot):
		# A running worker or even a response isn't proof: only a committed move is.
		if _move_source != null:
			_move_source.text = source
		_emit_committed(true,move)
		_refresh()

func _emit_committed(by_dog:bool,move:Dictionary)->void:
	if _stakes != null:
		_stakes.committed(rules, Rules.DOG if by_dog else Rules.HUMAN, move)
	var kind:=StringName(move.kind)
	var slot:int=int(move.slot) if kind==&"defend" else rules.table.size()-1 if kind==&"attack" else -1
	var advantage:bool=kind==&"defend" or (kind==&"attack" and slot>0 and rules.taking)
	action_committed.emit(by_dog,kind,slot,advantage,StringName(rules.result),rules.turn()==Rules.HUMAN)
