extends RefCounted
const INK := Color("#172728")
const PAPER := Color("#f4e9cd")
const GOLD := Color("#d6af6b")
const DARK := Color("#182b2e")
const MUTED := Color("#aab7a9")
static func panel(col: Color, radius: int = 5, padding: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(radius)
	s.content_margin_left = padding
	s.content_margin_right = padding
	s.content_margin_top = padding
	s.content_margin_bottom = padding
	return s
static func button(caption: String, fn: Callable = Callable()) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(44,42)
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_color_override("font_color",PAPER)
	b.add_theme_stylebox_override("normal",panel(Color("#314346"),5,8))
	b.add_theme_stylebox_override("hover",panel(Color("#405753"),5,8))
	b.add_theme_stylebox_override("pressed",panel(Color("#52645b"),5,8))
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = GOLD
	b.add_theme_stylebox_override("focus",focus)
	if fn.is_valid():
		b.pressed.connect(fn)
	return b
static func label(t: String, px: int, color: Color = PAPER) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
