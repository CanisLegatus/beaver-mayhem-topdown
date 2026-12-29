extends PanelContainer
signal chosen(game:String, variant:String, mode:String)
signal book_requested(game:String)
signal close_requested
const Style = preload("res://scripts/cards/library/library_style.gd")
const COVERS := "res://assets/cards/book_covers/"
const MODES := {"random":"Случайная партия","solvable":"С подтверждённым решением","daily":"Испытание дня","replay":"По номеру расклада"}
var games: Array = []
var progress: Dictionary = {}
var selected: Dictionary = {}
var read_only := false
var deal_number := 0
var use_deal_number := false
var replay_origin := "random"
var origin_select: OptionButton
var grid: GridContainer
var mode_select: OptionButton
var variant_select: OptionButton
var number: LineEdit
var launch: Button
var controls: VBoxContainer
var query := ""
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_theme_stylebox_override("panel",Style.panel(Style.DARK,0,10))
	if not resized.is_connected(_layout):
		resized.connect(_layout)
	if get_child_count() == 0:
		_shelf()
func setup(descriptors:Array, saved:Dictionary = {}, shelf_only:bool=false) -> void:
	read_only = shelf_only
	games = descriptors.duplicate(true)
	progress = saved
	if is_node_ready():
		_shelf()
func _column() -> VBoxContainer:
	Style.clear(self)
	grid = null
	var root := VBoxContainer.new()
	add_child(root)
	return root
func _top(root: VBoxContainer, title: String, back: Callable) -> void:
	var line := HBoxContainer.new()
	root.add_child(line)
	line.add_child(Style.button("‹ Назад",back))
	var title_label := Style.label(title,22,Style.GOLD)
	title_label.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(title_label)
func _shelf() -> void:
	var root := _column()
	_top(root,"Книжная полка" if read_only else "Карточный стол",func():close_requested.emit())
	var query_field := LineEdit.new()
	query_field.placeholder_text = "Найти игру или книгу…"
	query_field.text = query
	query_field.custom_minimum_size.y = 39
	root.add_child(query_field)
	query_field.text_changed.connect(func(t):query=t;_populate())
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(sc)
	grid = GridContainer.new()
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",8)
	sc.add_child(grid)
	_populate()
	_layout()
func _layout() -> void:
	if is_instance_valid(grid):
		grid.columns = clampi(floori((size.x-28)/191.0),1,5)
func _populate() -> void:
	Style.clear(grid)
	var volumes := [{"id":"encyclopedia","title":"Энциклопедия карточных игр","description":"Колода, термины и первые ходы"}]+games
	for info in volumes:
		if not query.strip_edges().is_empty() and not (str(info.title)+" "+str(info.id)+" "+str(info.get("description",""))).to_lower().contains(query.strip_edges().to_lower()):
			continue
		var b := Style.button("",_detail.bind(info))
		b.custom_minimum_size = Vector2(158,105)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.tooltip_text = str(info.title)
		b.accessibility_name = str(info.title)
		grid.add_child(b)
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 7
		row.offset_right = -7
		row.offset_top = 7
		row.offset_bottom = -7
		row.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(row)
		_cover(row,str(info.get("book_id",info.id)),Vector2(54,73))
		var l := Style.label(str(info.title),16)
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(l)
	if grid.get_child_count()==0:
		grid.add_child(Style.label("Таких книг на этой полке нет.",18))
func _cover(parent: Control,id: String,dim: Vector2) -> void:
	var src := COVERS + id + ".svg"
	if not id.is_valid_identifier() or not ResourceLoader.exists(src):
		return
	var t := TextureRect.new()
	t.texture = load(src)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = dim
	t.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(t)
func _detail(info: Dictionary) -> void:
	selected = info
	if read_only or info.id == "encyclopedia":
		book_requested.emit(str(info.get("book_id",info.id)))
		return
	var root := _column()
	_top(root,str(info.title),_shelf)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(sc)
	controls = VBoxContainer.new()
	controls.size_flags_horizontal = SIZE_EXPAND_FILL
	sc.add_child(controls)
	var hero := HBoxContainer.new()
	controls.add_child(hero)
	_cover(hero,str(info.get("book_id",info.id)),Vector2(84,108))
	var desc := VBoxContainer.new()
	desc.size_flags_horizontal = SIZE_EXPAND_FILL
	hero.add_child(desc)
	desc.add_child(Style.label(str(info.description),17))
	desc.add_child(Style.label("Игроки: %s   ·   Сложность: %s\nОколо %s мин   ·   Влияние удачи: %s" % [_pretty(info.players),_rating(info.difficulty),_pretty(info.minutes),_rating(info.luck)],15,Style.MUTED))
	controls.add_child(Style.button("Открыть руководство",func():book_requested.emit(str(selected.get("book_id",selected.id)))))
	controls.add_child(Style.label("Правила и режим",16,Style.GOLD))
	variant_select = OptionButton.new()
	variant_select.custom_minimum_size.y = 42
	controls.add_child(variant_select)
	for v in info.variants:
		variant_select.add_item(str(v.title))
		variant_select.set_item_metadata(variant_select.item_count-1,str(v.id))
	mode_select = OptionButton.new()
	mode_select.custom_minimum_size.y = 42
	controls.add_child(mode_select)
	mode_select.item_selected.connect(func(_i):_mode_changed())
	origin_select = OptionButton.new()
	origin_select.custom_minimum_size.y = 42
	origin_select.add_item("Повтор: случайный расклад")
	origin_select.add_item("Повтор: подтверждённое решение")
	controls.add_child(origin_select)
	number = LineEdit.new()
	number.placeholder_text = "Номер: 0–2147483647"
	number.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	controls.add_child(number)
	number.text_changed.connect(func(_s):_mode_changed())
	launch = Style.button("Начать партию",_choose)
	controls.add_child(launch)
	variant_select.item_selected.connect(func(_i):_fill_modes())
	_fill_modes()
func _fill_modes() -> void:
	mode_select.clear()
	if variant_select.selected >= 0:
		var variant: Dictionary = selected.variants[variant_select.selected]
		var available: Array = variant.get("modes", selected.get("modes",["random","solvable","daily","replay"] if int(str(selected.players))==1 else ["random"]))
		for id in available:
			mode_select.add_item(MODES.get(id,str(id)))
			mode_select.set_item_metadata(mode_select.item_count-1,id)
	_mode_changed()
func _rating(value: Variant) -> String:
	return ("%d/5" % int(value)) if value is int or value is float else str(value)
func _pretty(value: Variant) -> String:
	if value is Array:
		return "–".join(value.map(func(x):return str(x)))
	return str(value)
func _mode_changed() -> void:
	var mode: String = str(mode_select.get_selected_metadata()) if mode_select.selected>=0 else ""
	number.visible = mode in ["replay","solvable"]
	origin_select.visible = mode=="replay"
	number.placeholder_text = "Номер из книги (необязательно)" if mode=="solvable" else "Номер расклада: 0–2147483647"
	var s := number.text
	var valid := s.is_valid_int() and s.length()<=10 and int(s)>=0 and int(s)<=2147483647
	launch.disabled = mode_select.selected<0 or variant_select.selected<0 or (number.visible and not valid and not (mode=="solvable" and s.is_empty()))
func _choose() -> void:
	if launch.disabled:
		return
	use_deal_number = number.visible and not number.text.is_empty()
	deal_number = int(number.text) if use_deal_number else 0
	replay_origin = "solvable" if origin_select.visible and origin_select.selected==1 else "random"
	chosen.emit(str(selected.id),str(variant_select.get_selected_metadata()),str(mode_select.get_selected_metadata()))

