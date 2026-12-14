extends Control
## Opening ceremony. The parent chooses the outcome; this view only presents it.
signal confirmed(look_id: int)
signal cancelled
const TITLE_FONT = preload("res://assets/ui/front_menu/menu-bold.ttf")
const CTA_PLATE = preload("res://assets/ui/front_menu/plate_primary.png")
const DARK_PLATE = preload("res://assets/ui/front_menu/plate_dark.png")

const Looks = preload("res://scripts/systems/family_looks.gd")
const GOLD := Color("#ffd08a")
const INK := Color("#141d22")
const TIME := 4.0
const MOTOR := 5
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
	for i in range(1, Looks.COUNT + 1):
		var path := "res://assets/family/portraits/%02d.png" % i
		portraits.append(load(path) as Texture2D if ResourceLoader.exists(path) else null)
	var back_path := "res://assets/family/roulette_bg.webp"
	if ResourceLoader.exists(back_path):
		backdrop = load(back_path) as Texture2D
	for id in ["start", "tick_1", "tick_2", "tick_3", "lock", "motor"]:
		var sound := AudioStreamPlayer.new()
		var path: String = "res://assets/family/audio/%s.wav" % id
		if ResourceLoader.exists(path):
			sound.stream = load(path) as AudioStream
		sound.max_polyphony = 2 if id.begins_with("tick") else 1
		sound.volume_db = {"start": -7.0, "lock": -5.0, "motor": -12.0}.get(id, -14.0)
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
		target_notch = 2 * Looks.COUNT + clampi(winner_id, 1, Looks.COUNT) - 1
		action.disabled = true
		action.text = "Рулетка крутится…"
		_play(0)
		_play(MOTOR)
	elif stage == 2 and settle >= 0.3:
		stage = 3
		action.disabled = true
		confirmed.emit(clampi(winner_id, 1, Looks.COUNT))

func _play(i: int) -> void:
	if not mute_sfx and sounds[i].stream != null:
		sounds[i].play()

func _process(delta: float) -> void:
	if stage == 1:
		age = minf(age + delta, TIME)
		var t := age / TIME
		# Kick, sustained flywheel, then braking under load. A positive final
		# derivative makes the snap to the physical latch visible, not an ease-to-zero.
		const RAMP_END := 0.19
		const BRAKE_START := 2.37 / TIME
		const BRAKE_SPAN := 1.0 - BRAKE_START
		const TERMINAL_SPEED := 0.20
		const RAMP_AREA := RAMP_END * 0.5
		const CRUISE_AREA := BRAKE_START - RAMP_END
		const TOTAL_AREA := RAMP_AREA + CRUISE_AREA + BRAKE_SPAN * (1.0 + TERMINAL_SPEED) * 0.5
		var distance := 0.0
		if t < RAMP_END:
			var u := t / RAMP_END
			distance = RAMP_AREA * u * u
			wheel_speed = u
		elif t < BRAKE_START:
			distance = RAMP_AREA + t - RAMP_END
			wheel_speed = 1.0
		else:
			var u := (t - BRAKE_START) / BRAKE_SPAN
			var braking := 1.0 - TERMINAL_SPEED
			distance = RAMP_AREA + CRUISE_AREA + BRAKE_SPAN * (u - braking * u * u * 0.5)
			wheel_speed = 1.0 - braking * u
		track = float(target_notch) * distance / TOTAL_AREA
		var notch := roundi(track)
		if notch != previous_notch:
			if age-last_tick_age>=0.045 and age<TIME-0.034:
				_play(1 + posmod(notch, 3))
				last_tick_age=age
			previous_notch = notch
		if age >= TIME:
			track = float(target_notch)
			stage = 2
			sounds[MOTOR].stop()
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
	var impact_age := settle if stage == 2 else 1.0
	var burst := maxf(0.0, 1.0 - impact_age * 2.8)
	var shake := (sin(age * 104.0) * 9.0 + sin(age * 165.0) * 3.6) * speed
	shake += burst * burst * (cos(impact_age * 79.0) * -19.0 + sin(impact_age * 117.0) * 6.0)
	var kick_y := sin(age * 82.0) * speed * 3.4 + sin(impact_age * 83.0) * burst * burst * 9.5
	var top := h * 0.22 + kick_y
	var bottom := h * 0.72 + kick_y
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
		var index := posmod(slot, Looks.COUNT)
		var texture := portraits[index] if portraits.size() == Looks.COUNT else null
		if texture != null:
			var width := minf(stride * 0.96, height * float(texture.get_width()) / float(texture.get_height()))
			height = width * float(texture.get_height()) / float(texture.get_width())
			var area := Rect2(x - width * 0.5, bottom - height - h * 0.018, width, height)
			if sliding and speed > 0.22:
				# Multiple subframe samples with smooth weight decay, rather than a ghost.
				var smear := speed * speed * 64.0
				for tap in range(7, 0, -1):
					var u := float(tap) / 7.0
					draw_texture_rect(texture, Rect2(area.position + Vector2(smear * u, 0), area.size), false, Color(1.0, 0.78, 0.50, (1.0 - u * 0.69) * speed * opacity * 0.24))
			draw_texture_rect(texture, area, false, Color(1.0, 1.0, 1.0, opacity * (1.0 - speed * 0.52)))
		else:
			draw_circle(Vector2(x, middle.y), minf(stride * 0.25, height * 0.2), Color(0.45, 0.23, 0.1, opacity))
			draw_string(get_theme_default_font(), Vector2(x - 9, middle.y + 7), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, GOLD)
	if sliding:
		for i in range(52):
			var rail_y := top if i % 2 == 0 else bottom
			var face: float = -1.0 if i % 2 == 0 else 1.0
			var t := fposmod(age * (3.0 + float(i % 7) * 0.17) + float(i) * 0.6189, 1.0)
			var origin := Vector2(w * (0.10 + 0.8 * fposmod(float(i) * 0.328, 1.0)), rail_y)
			var v := Vector2(-1.0, face * (0.12 + 0.26 * fposmod(float(i) * 0.741, 1.0)))
			var p := origin + v * (30.0 + float(i % 9) * 9.0) * t
			var bright := speed * (1.0 - t) * (1.0 - t)
			_spark(p, p + v * (8.0 + 39.0 * bright), bright)
	if burst > 0.0:
		# Two anvils at the rail / locking tooth intersection, with the
		# resulting spray moving away in all directions under gravity.
		for point in [Vector2(middle.x + shake, top), Vector2(middle.x + shake, bottom)]:
			if glow and burst > 0.0:
				var spread := Vector2(106, 61) * (1.0 + impact_age)
				draw_texture_rect(glow, Rect2(point - spread, spread * 2.0), false, Color(1.0, 1.0, 1.0, burst * burst))
			for i in range(34):
				var v := Vector2.from_angle(float(i) * 2.39996) * (150.0 + float(posmod(i * 83, 480)))
				var p: Vector2 = point + v * impact_age + Vector2(0, 390 * impact_age * impact_age)
				var bright := burst * (0.6 + float(i % 5) * 0.1)
				_spark(p, p - v.normalized() * (3.0 + 25.0 * bright), bright)
	var tip := clampf(h * 0.046, 13.0, 42.0)
	for pair in [Vector2(top, 1.0), Vector2(bottom, -1.0)]:
		var marker := Vector2(middle.x, pair.x)
		draw_colored_polygon(PackedVector2Array([marker + Vector2(-tip, -tip * pair.y), marker + Vector2(tip, -tip * pair.y), marker + Vector2(0, tip * pair.y)]), Color("#3d2318"))
		draw_colored_polygon(PackedVector2Array([marker + Vector2(-tip * 0.73, -tip * pair.y * 0.76), marker + Vector2(tip * 0.73, -tip * pair.y * 0.76), marker + Vector2(0, tip * pair.y * 0.67)]), GOLD)
	var label := "Один нажим. Один бобр."
	if sliding:
		label = "Аппарат выбирает…"
	elif stage >= 2:
		label = Looks.NAMES[clampi(winner_id, 1, Looks.COUNT) - 1]
	_caption(label, h * 0.809, int(clampf(h * 0.055, 15.0, 42.0)), GOLD)


func _spark(p: Vector2, q: Vector2, bright: float) -> void:
	draw_line(p, q, Color(1.0, 0.44, 0.11, bright * 0.72), 1.0 + bright * 3.0, true)
	if bright > 0.23:
		draw_line(p, p.lerp(q, 0.50), Color(1.0, 0.91, 0.54, bright), 1.0 + bright, true)
