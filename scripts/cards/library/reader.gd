extends PanelContainer
## Modal layer only: never pauses the SceneTree and never changes card session state.
signal close_requested
signal progress_changed(progress: Dictionary)
const Style = preload("res://scripts/cards/library/library_style.gd")
const Book = preload("res://scripts/cards/library/book_data.gd")
var progress: Dictionary = {}
var factory: Callable
var book: Dictionary = {}
var index: Array = []
var cursor := 0
var font_px := 20
var navigation: OptionButton
var scroll: ScrollContainer
var body: VBoxContainer
var heading: Label
var footer: Label
var marks: MenuButton
var prev: Button
var next: Button
var bar: VBoxContainer
var turn_epoch := 0

func setup(saved: Dictionary,card_factory: Callable) -> void:
	progress = saved.duplicate(true)
	factory = card_factory
	font_px = clampi(int(progress.get("font_px",20)),14,32)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel",Style.panel(Style.DARK,0,9))

func open(book_id: String,chapter_id: String = "") -> bool:
	var found := Book.read(book_id)
	if found.is_empty():
		return false
	book = found
	index = Book.make_index(book)
	var saved := _record()
	cursor = Book.find_page(index, str(saved.get("chapter","")),int(saved.get("page",0)))
	if not chapter_id.is_empty():
		var jump := Book.find_page(index,chapter_id)
		if jump >= 0:
			cursor = jump
	cursor = maxi(cursor,0)
	_build()
	show()
	_paint()
	return true

func _record() -> Dictionary:
	return progress.get("books",{}).get(str(book.get("id","")),{})

func _save() -> void:
	var record := _record()
	record["chapter"] = index[cursor].chapter
	record["page"] = index[cursor].page
	var records: Dictionary = progress.get("books",{})
	records[book.id] = record
	progress["books"] = records
	progress["font_px"] = font_px
	progress_changed.emit(progress.duplicate(true))

func _build() -> void:
	Style.clear(self)
	bar = VBoxContainer.new()
	add_child(bar)
	var toolbar := HBoxContainer.new()
	bar.add_child(toolbar)
	var close := Style.button("Назад",func(): close_requested.emit())
	toolbar.add_child(close)
	navigation = OptionButton.new()
	navigation.custom_minimum_size = Vector2(76,42)
	navigation.size_flags_horizontal = SIZE_EXPAND_FILL
	navigation.fit_to_longest_item = false
	navigation.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for c in book.chapters:
		navigation.add_item(str(c.title))
	toolbar.add_child(navigation)
	navigation.item_selected.connect(func(i): goto_page(Book.find_page(index,book.chapters[i].id)))
	marks = MenuButton.new()
	marks.text = "Закладки"
	toolbar.add_child(marks)
	marks.get_popup().id_pressed.connect(_bookmark_choice)
	toolbar.add_child(Style.button("А−",func(): _change_font(-2)))
	toolbar.add_child(Style.button("А+",func(): _change_font(2)))
	var page := PanelContainer.new()
	page.add_theme_stylebox_override("panel",Style.panel(Style.PAPER,3,12))
	page.size_flags_vertical = SIZE_EXPAND_FILL
	bar.add_child(page)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	scroll.add_child(body)
	var bottom := HBoxContainer.new()
	bar.add_child(bottom)
	prev = Style.button("‹ Назад",func():goto_page(cursor-1))
	bottom.add_child(prev)
	footer = Style.label("",15)
	footer.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(footer)
	next = Style.button("Далее ›",func():goto_page(cursor+1))
	bottom.add_child(next)
	_responsive()
	if not resized.is_connected(_responsive):
		resized.connect(_responsive)

func _responsive() -> void:
	if not is_instance_valid(marks):
		return
	marks.text = "★" if size.x < 520 else "Закладки"
	marks.tooltip_text = "Сохранённые страницы"

func _change_font(delta: int) -> void:
	font_px = clampi(font_px+delta,14,32)
	_paint()

func goto_page(n: int) -> void:
	if n < 0 or n >= index.size():
		return
	cursor = n
	_paint()

func _bookmark_choice(id: int) -> void:
	if id != 0:
		goto_page(id-1)
		return
	var record := _record()
	var saved: Array = record.get("marks",[])
	var key := "%s:%d" % [index[cursor].chapter,index[cursor].page]
	if key in saved:
		saved.erase(key)
	else:
		saved.append(key)
	record["marks"] = saved
	var records: Dictionary = progress.get("books",{})
	records[book.id] = record
	progress["books"] = records
	_save()
	_mark_menu()

func _mark_menu() -> void:
	var menu := marks.get_popup()
	menu.clear()
	var saved: Array = _record().get("marks",[])
	menu.add_item("Убрать закладку" if "%s:%d" % [index[cursor].chapter,index[cursor].page] in saved else "Заложить эту страницу",0)
	if not saved.is_empty():
		menu.add_separator()
	for i in range(index.size()):
		if "%s:%d" % [index[i].chapter,index[i].page] in saved:
			menu.add_item("%d · %s" % [i+1,index[i].title],i+1)

func _paint() -> void:
	turn_epoch += 1
	Style.clear(body)
	var p: Dictionary = index[cursor]
	for n in range(book.chapters.size()):
		if book.chapters[n].id == p.chapter:
			navigation.select(n)
			break
	body.add_child(Style.label(str(book.title).to_upper(),13,Color("#78613b")))
	body.add_child(Style.label(p.title,font_px+6,Style.INK))
	body.add_child(Style.label(str(p.content.text),font_px,Style.INK))
	for ex in p.content.get("examples",[]):
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel",Style.panel(Color("#dcd8bd"),5,9))
		body.add_child(box)
		var illustration := VBoxContainer.new()
		box.add_child(illustration)
		illustration.add_child(Style.label(str(ex.title),font_px,Style.INK))
		for z in ex.zones:
			illustration.add_child(Style.label(str(z.label),font_px-2,Color("#405452")))
			var cards := HFlowContainer.new()
			illustration.add_child(cards)
			for i in range(z.cards.size()):
				if factory.is_valid():
					var face_down: bool = int(z.cards[i]) < 0 or z.get("face_down",[]).any(func(pos):return int(pos)==i)
					var visual: Control = factory.call(int(z.cards[i]),face_down)
					visual.mouse_filter = MOUSE_FILTER_IGNORE
					cards.add_child(visual)
		illustration.add_child(Style.label(str(ex.caption),font_px,Style.INK))
	if cursor == index.size()-1 and not book.get("sources",[]).is_empty():
		body.add_child(Style.label("Литература и источники",font_px+2,Style.INK))
		for src in book.sources:
			body.add_child(Style.label("%s\n%s" % [src.title,src.url],font_px-2,Color("#445758")))
	footer.text = "Страница %d из %d" % [cursor+1,index.size()]
	prev.disabled = cursor == 0
	next.disabled = cursor == index.size()-1
	_mark_menu()
	scroll.scroll_vertical = 0
	_save()

func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or book.is_empty(): return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: close_requested.emit()
			KEY_PAGEUP: goto_page(cursor-1)
			KEY_PAGEDOWN: goto_page(cursor+1)
			_: return
		get_viewport().set_input_as_handled()

