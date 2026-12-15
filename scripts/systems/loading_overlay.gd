extends Control
## Shared transition card. The caller owns readiness/errors and removes it when done.

const Looks = preload("res://scripts/systems/family_looks.gd")
const Blur = preload("res://scripts/systems/loading_blur.gdshader")
const TextFont = preload("res://assets/ui/front_menu/menu-text.ttf")
const TitleFont = preload("res://assets/ui/front_menu/menu-bold.ttf")
const RUN_FRAMES = [preload("res://assets/player_1.png"), preload("res://assets/player_2.png")]
const CARD := Vector2(448.0, 226.0)
const GOLD := Color("#e6bc7e")
const PAPER := Color("#fff1da")
const FADE := Color("#bca995")
const TRACK := Color("#3d2c2d")

var detail := ""
var elapsed := 0.0
var _look: Texture2D
var _panel: StyleBoxFlat
var _track: StyleBoxFlat
var _status: Label
var _title: Label

func setup(next_detail: String, look_id: int = 0) -> void:
 set_detail(next_detail)
 _look = null
 if Looks.valid_id(look_id) and look_id != Looks.CLASSIC:
  _look = load("res://assets/family/sprites/%02d.png" % look_id) as Texture2D

func set_detail(next_detail: String) -> void:
 detail = next_detail.strip_edges()
 if _status:
  _status.text = detail

func _ready() -> void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 process_mode = Node.PROCESS_MODE_ALWAYS
 mouse_filter = Control.MOUSE_FILTER_STOP
 mouse_force_pass_scroll_events = false
 z_index = 100
 # Capture the room now, even when an earlier shader already read the screen.
 var copy := BackBufferCopy.new()
 copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
 copy.show_behind_parent = true
 add_child(copy)
 var backdrop := ColorRect.new()
 backdrop.show_behind_parent = true
 backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
 backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var shade := ShaderMaterial.new()
 shade.shader = Blur
 backdrop.material = shade
 add_child(backdrop)

 _panel = _box(Color("#211b20"), Color("#76544a"), 18, 1)
 _panel.shadow_color = Color(0.06, 0.025, 0.026, 0.50)
 _panel.shadow_size = 13
 _panel.shadow_offset = Vector2(0, 8)
 _track = _box(Color("#151217"), TRACK, 10, 1)

 _title = _label("Загрузка", TitleFont, PAPER)
 _status = _label(detail, TextFont, FADE)
 _status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
 _layout()
 resized.connect(_layout)

func _box(fill: Color, outline: Color, radius: int, border: int) -> StyleBoxFlat:
 var box := StyleBoxFlat.new()
 box.bg_color = fill
 box.border_color = outline
 box.set_corner_radius_all(radius)
 box.set_border_width_all(border)
 return box

func _label(words: String, typeface: Font, ink: Color) -> Label:
 var label := Label.new()
 label.text = words
 label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 label.mouse_filter = Control.MOUSE_FILTER_IGNORE
 label.add_theme_font_override("font", typeface)
 label.add_theme_color_override("font_color", ink)
 add_child(label)
 return label

func _card_scale() -> float:
 return maxf(0.05, minf(1.0, minf((size.x - 24.0) / CARD.x, (size.y - 24.0) / CARD.y)))

func _card_origin() -> Vector2:
 return (size - CARD * _card_scale()) * 0.5

func _layout() -> void:
 if not _title or not _status:
  return
 var s := _card_scale()
 var origin := _card_origin()
 _title.add_theme_font_size_override("font_size", maxi(1, roundi(40.0 * s)))
 _status.add_theme_font_size_override("font_size", maxi(1, roundi(18.0 * s)))
 _title.size = Vector2(CARD.x, 62) * s
 _title.position = origin + Vector2(0, 31) * s
 _status.size = Vector2(CARD.x - 58.0, 36) * s
 _status.position = origin + Vector2(29, 90) * s
 queue_redraw()

func _process(delta: float) -> void:
 elapsed = fmod(elapsed + delta, 900.0)
 queue_redraw()

func _input(event: InputEvent) -> void:
 if not is_visible_in_tree():
  return
 # Bypass any stale keyboard/joypad focus in the scene we are covering.
 if _is_cancel(event):
  return
 if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
  get_viewport().set_input_as_handled()

func _gui_input(_event: InputEvent) -> void:
 accept_event()

func _unhandled_input(_event: InputEvent) -> void:
 if is_visible_in_tree() and not _is_cancel(_event):
  get_viewport().set_input_as_handled()

func _is_cancel(event: InputEvent) -> bool:
 return event is InputEventKey and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE)

func _draw() -> void:
 if not _panel or not _track:
  return
 var s := _card_scale()
 var origin := _card_origin()
 draw_set_transform(origin, 0.0, Vector2.ONE * s)
 draw_style_box(_panel, Rect2(Vector2.ZERO, CARD))
 draw_line(Vector2(24, 22), Vector2(168, 22), TRACK, 1.0, true)
 draw_line(Vector2(280, 22), Vector2(424, 22), TRACK, 1.0, true)
 _diamond(Vector2(224, 22), 5, GOLD)
 for i in [-1, 1]:
  _diamond(Vector2(224 + i * 19, 22), 2, Color("#80594c"))

 draw_style_box(_track, Rect2(26, 132, 396, 69))
 draw_line(Vector2(41, 183), Vector2(407, 183), TRACK, 1.0, true)
 # Constant loop, deliberately independent of loading progress. Fast floor marks and
 # a softer far track keep motion legible without flashing or fabricating a percent.
 for i in range(12):
  var near_x := 44.0 + fposmod(float(i) * 29.0 - elapsed * 184.0, 348.0)
  var far_x := 44.0 + fposmod(float(i) * 29.0 - elapsed * 72.0, 348.0)
  var near_alpha := 0.112 * _fade_track(near_x)
  var far_alpha := 0.105 * _fade_track(far_x)
  draw_line(Vector2(near_x, 188), Vector2(near_x + 13, 188), Color(GOLD, near_alpha), 1.0, true)
  draw_line(Vector2(far_x, 150), Vector2(far_x + 7, 150), Color(GOLD, far_alpha), 1.0, true)

 var x := 223.0 + 5.0 * sin(elapsed * 3.1)
 var bounce := absf(sin(elapsed * 22.0))
 draw_set_transform(origin + Vector2(x, 183) * s, 0.0, Vector2(1.0, 0.235) * s)
 draw_circle(Vector2.ZERO, 34, Color(0.04, 0.024, 0.03, 0.72), true, -1.0, true)
 draw_set_transform(origin, 0.0, Vector2.ONE * s)
 for i in range(8):
  var t := fposmod(elapsed * 2.8 + float(i) / 8.0, 1.0)
  var dot := Vector2(x - 28.0 - t * (44.0 + float(i) * 8.0), 176.0 - t * (11.0 + float(i % 3) * 5.0))
  draw_circle(dot, lerpf(1.7, 0.5, t), Color(GOLD, 0.58 * (1.0 - t)), true, -1.0, true)
 var frame: Texture2D = _look if _look else RUN_FRAMES[int(elapsed * 13.0) % RUN_FRAMES.size()]
 var sprite_extent := frame.get_size() * (70.0 / maxf(frame.get_width(), frame.get_height()))
 var stride := sin(elapsed * 22.0) * 0.06
 # Top-down art faces down by default, just as on the home map.
 draw_set_transform(
  origin + Vector2(x, 164.0 - 4.0 * bounce) * s,
  -PI * 0.5 + stride,
  Vector2(1.0 - stride, 1.0 + stride) * s)
 draw_texture_rect(frame, Rect2(-sprite_extent * 0.5, sprite_extent), false)
 draw_set_transform_matrix(Transform2D.IDENTITY)

func _fade_track(x: float) -> float:
 return smoothstep(44.0, 82.0, x) * (1.0 - smoothstep(354.0, 392.0, x))

func _diamond(center: Vector2, radius: float, color: Color) -> void:
 draw_colored_polygon(PackedVector2Array([
  center - Vector2(0, radius), center + Vector2(radius, 0),
  center + Vector2(0, radius), center - Vector2(radius, 0),
 ]), color)
