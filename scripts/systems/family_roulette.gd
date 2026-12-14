extends Control
## Opening ceremony. The parent chooses the outcome; this view only presents it.
signal confirmed(look_id: int)
signal cancelled
const TITLE_FONT = preload("res://assets/ui/front_menu/menu-bold.ttf")
const CTA_PLATE = preload("res://assets/ui/front_menu/plate_primary.png")
const DARK_PLATE = preload("res://assets/ui/front_menu/plate_dark.png")

const NAMES := ["Пляжный", "Гламурный", "Бесёнок", "Классический", "Обрыган",
	"Кабаре", "Зэк", "Орангутанг", "Мегажирный", "Нёрд"]
const GOLD := Color("#ffd08a")
const INK := Color("#141d22")
const TIME := 3.6
var winner_id: int = 4
var mute_sfx: bool = false
var stage := 0 # ready, moving, result, confirmed
var track := 0.0
var age := 0.0
var settle := 0.0
var wheel_speed := 0.0
var previous_notch := 0
var target_notch := 0
var portraits: Array[Texture2D] = []
var sounds: Array[AudioStreamPlayer] = []
var action: Button
var back: Button
var last_tick_age := -1.0
var backdrop: Texture2D
var glow: GradientTexture2D

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0, 0.21, 0.49, 1.0])
	falloff.colors = PackedColorArray([Color(1.0, 0.75, 0.40, 0.87), Color(1.0, 0.48, 0.10, 0.56), Color(0.9, 0.23, 0.02, 0.24), Color(0.5, 0.07, 0.0, 0.0)])
	glow = GradientTexture2D.new()
	glow.gradient = falloff
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.width = 192
	glow.height = 192
	for i in range(1, 11):
		var path := "res://assets/family/portraits/%02d.png" % i
		portraits.append(load(path) as Texture2D if ResourceLoader.exists(path) else null)
	var back_path := "res://assets/family/roulette_bg.webp"
	if ResourceLoader.exists(back_path):
		backdrop = load(back_path) as Texture2D
	for id in ["start", "tick_1", "tick_2", "tick_3", "lock"]:
		var sound := AudioStreamPlayer.new()
		var path: String = "res://assets/family/audio/%s.wav" % id
		if ResourceLoader.exists(path):
			sound.stream = load(path) as AudioStream
		sound.max_polyphony = 2 if id.begins_with("tick") else 1
		sound.volume_db = -12.0 if id.begins_with("tick") else -6.0
		add_child(sound)
		sounds.append(sound)
	action = Button.new()
	action.text = "Получить бобра"
	action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(8)
		style.set_border_width_all(2)
		style.border_color = GOLD if state != "disabled" else Color("#675546")
		style.bg_color = Color("#654020") if state == "normal" else Color("#98622e")
		if state == "focus":
			style.draw_center = false
		elif state == "disabled":
			style.bg_color = Color("#302923")
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.6)
		style.shadow_size = 6
		action.add_theme_stylebox_override(state, style)
	for state in ["normal", "pressed", "hover", "disabled"]:
		var plate := StyleBoxTexture.new()
		plate.texture = DARK_PLATE if state == "disabled" else CTA_PLATE
		plate.modulate_color = Color(1.13, 1.08, 1.02) if state == "hover" else Color(0.82, 0.72, 0.62) if state == "pressed" else Color.WHITE
		action.add_theme_stylebox_override(state, plate)
	action.add_theme_font_override("font", TITLE_FONT)
	action.add_theme_color_override("font_color", Color("#fff0cf"))
	action.add_theme_color_override("font_outline_color", Color("#22160e"))
	action.add_theme_constant_override("outline_size", 4)
	action.pressed.connect(_activate)
	add_child(action)
	back = Button.new()
	back.text = "‹ Назад"
	back.flat = true
	back.pressed.connect(func():cancelled.emit())
	add_child(back)
	resized.connect(_layout)
	_layout()
	action.grab_focus()

func _layout() -> void:
	var width := minf(size.x * 0.67, size.y * 1.05)
	var height := clampf(size.y * 0.115, 42.0, 88.0)
	action.position = Vector2((size.x - width) * 0.5, size.y * 0.845)
	action.size = Vector2(width, height)
	action.add_theme_font_size_override("font_size", int(clampf(height * 0.43, 16.0, 36.0)))
	back.position = Vector2(18, 19)
	back.size = Vector2(105, 46)
	back.add_theme_font_size_override("font_size", 19)
	queue_redraw()

func _activate() -> void:
	if stage == 0:
		stage = 1
		target_notch = 30 + clampi(winner_id, 1, 10) - 1
		action.disabled = true
		action.text = "Рулетка крутится…"
		_play(0)
	elif stage == 2 and settle >= 0.3:
		stage = 3
		action.disabled = true
		confirmed.emit(clampi(winner_id, 1, 10))

func _play(i: int) -> void:
	if not mute_sfx and sounds[i].stream != null:
		sounds[i].play()

func _process(delta: float) -> void:
	if stage == 1:
		age = minf(age + delta, TIME)
		var t := age / TIME
		# Ease in for the first half-second, then coast into a long mechanical brake.
		const RAMP := 0.15
		var brake := (1.0 - t) / (1.0 - RAMP)
		var eased := t * t / RAMP if t < RAMP else 1.0 - (1.0 - RAMP) * brake * brake
		wheel_speed = t / RAMP if t < RAMP else brake
		track = float(target_notch) * eased
		var notch := roundi(track)
		if notch != previous_notch:
			if age-last_tick_age>=0.045 and age<TIME-0.034:
				_play(1 + posmod(notch, 3))
				last_tick_age=age
			previous_notch = notch
		if age >= TIME:
			track = float(target_notch)
			stage = 2
			_play(4)
		queue_redraw()
	elif stage == 2 and settle < 0.75:
		settle += delta
		if settle >= 0.3 and action.disabled:
			action.disabled = false
			action.text = "Начать игру"
			action.grab_focus()
		queue_redraw()

func _caption(value: String, y: float, pixels: int, color: Color) -> void:
	var font := TITLE_FONT
	var x := (size.x - font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x) * 0.5
	draw_string_outline(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 5, Color("#241710"))
	draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)

func _draw() -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	var h := size.y
	var w := size.x
	var middle := Vector2(w * 0.5, h * 0.50)
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	if backdrop != null:
		var ratio := maxf(w / backdrop.get_width(), h / backdrop.get_height())
		var extent := backdrop.get_size() * ratio
		draw_texture_rect(backdrop, Rect2((size - extent) * 0.5, extent), false)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.38))
	# Layered, low-contrast wash and two warm guide rails.
	var sliding := stage == 1
	var speed := wheel_speed if sliding else 0.0
	var shake := sin(age * 136.0) * speed * 4.1
	var burst := maxf(0.0, 1.0 - settle * 3.7) if stage == 2 else 0.0
	shake += sin(settle * 88.0) * burst * 10.0
	var top := h * 0.22
	var bottom := h * 0.72
	if glow:
		var spread := Vector2(w * 0.32, h * 0.33) * (1.0 + burst * 0.46)
		draw_texture_rect(glow, Rect2(middle - spread, spread * 2.0), false, Color(1.0, 1.0, 1.0, 0.34 + 0.31 * speed + 0.35 * burst))
	draw_rect(Rect2(0, top, w, bottom - top), Color(0.04, 0.045, 0.04, 0.46))
	for y in [top, bottom]:
		draw_line(Vector2(0, y), Vector2(w, y), Color(0.96, 0.54, 0.16, 0.2), 8)
		draw_line(Vector2(0, y), Vector2(w, y), Color("#b17a44"), 2)
		if sliding or burst > 0.0:
			var width := w * (0.25 + 0.22 * speed + 0.19 * burst)
			draw_line(Vector2(middle.x-width, y), Vector2(middle.x+width, y), Color(1.0, 0.69, 0.28, 0.57 * maxf(speed, burst)), 3.2, true)
	_caption("BEAVER MAYHEM", h * 0.102, int(clampf(h * 0.076, 19.0, 60.0)), GOLD)
	_caption("FAMILY LIFE", h * 0.163, int(clampf(h * 0.036, 13.0, 26.0)), Color("#bdb9ac"))
	var stride := minf(w * 0.233, h * 0.51)
	var center := roundi(track)
	for offset in [-3, 3, -2, 2, -1, 1, 0]:
		var slot: int = center + offset
		var x := middle.x + (float(slot) - track) * stride + shake
		var distance := absf(float(slot) - track)
		var emphasis := clampf(1.0 - distance, 0.0, 1.0)
		var height := h * (0.37 + 0.094 * emphasis)
		var opacity := clampf(1.0 - distance * 0.22, 0.16, 1.0)
		var index := posmod(slot, 10)
		var texture := portraits[index] if portraits.size() == 10 else null
		if texture != null:
			var width := minf(stride * 0.96, height * float(texture.get_width()) / float(texture.get_height()))
			height = width * float(texture.get_height()) / float(texture.get_width())
			var area := Rect2(x - width * 0.5, bottom - height - h * 0.018, width, height)
			if speed > 0.27:
				draw_texture_rect(texture, Rect2(area.position + Vector2(18.0 * speed, 0), area.size), false, Color(1.0, 0.73, 0.42, 0.15 * speed))
			draw_texture_rect(texture, area, false, Color(1.0, 1.0, 1.0, opacity))
		else:
			draw_circle(Vector2(x, middle.y), minf(stride * 0.25, height * 0.2), Color(0.45, 0.23, 0.1, opacity))
			draw_string(get_theme_default_font(), Vector2(x - 9, middle.y + 7), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, GOLD)
	if sliding or burst > 0.0:
		for i in range(64):
			var phase := fposmod(float(i) * 0.6189 + age * (0.8 if sliding else 0.0) + settle * 2.3, 1.0)
			var direction := Vector2.from_angle(float(i) * 2.39996)
			var point := middle + direction * phase * Vector2(w * 0.49, h * 0.26)
			var intensity := (1.0 - phase) * maxf(speed, burst)
			var trail := (Vector2(1.0, direction.y * 0.25) if sliding else direction) * (4.0 + 64.0 * intensity)
			draw_line(point, point + trail, Color(1.0, 0.54, 0.23, intensity), 1.0 + intensity * 3.0, true)
			if intensity > 0.38:draw_line(point, point + trail * 0.48, Color(1.0, 0.89, 0.62, intensity), 1.4, true)
	if burst > 0.0:
		draw_line(Vector2(middle.x, top), Vector2(middle.x, bottom), Color(1.0, 0.8, 0.35, 0.21 * burst), stride * 0.73)
	var tip := clampf(h * 0.046, 13.0, 42.0)
	for pair in [Vector2(top, 1.0), Vector2(bottom, -1.0)]:
		var marker := Vector2(middle.x, pair.x)
		draw_colored_polygon(PackedVector2Array([marker + Vector2(-tip, -tip * pair.y), marker + Vector2(tip, -tip * pair.y), marker + Vector2(0, tip * pair.y)]), Color("#3d2318"))
		draw_colored_polygon(PackedVector2Array([marker + Vector2(-tip * 0.73, -tip * pair.y * 0.76), marker + Vector2(tip * 0.73, -tip * pair.y * 0.76), marker + Vector2(0, tip * pair.y * 0.67)]), GOLD)
	var label := "Один нажим. Один бобр."
	if sliding:
		label = "Аппарат выбирает…"
	elif stage >= 2:
		label = NAMES[clampi(winner_id, 1, 10) - 1]
	_caption(label, h * 0.809, int(clampf(h * 0.055, 15.0, 42.0)), GOLD)
