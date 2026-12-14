extends Control
## A disposable 3D world. Only the successful/aborted result crosses into the house.
signal arena_reached
signal back_at_house
signal throw_pressed(origin: Vector3, direction: Vector3)

const GRID := 5
const CELL := 2.45
const WALL_HEIGHT := 2.65
const WALL_THICKNESS := 0.18
const EYE := 1.55
const STEP_SPEED := 3.25
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]

var viewport_3d: SubViewport
var camera: Camera3D
var avatar: CharacterBody3D
var arena_root: Node3D
var entry_path: Array[Vector3] = []
var navigation_path: Array[Vector3] = []
var map_signature := ""
var input_enabled := true
var in_arena := false
var reversing := false

var _seed := 0
var _rng := RandomNumberGenerator.new()
var _world: Node3D
var _wall_material: ShaderMaterial
var _slab_material: ShaderMaterial
var _trail: Array[Vector4] = []
var _reverse_index := 0
var _reverse_clock := 0.0
var _playback := false
var _playback_speed := STEP_SPEED
var _playback_index := 0
var _move_touch := -1
var _look_touch := -1
var _move_origin := Vector2.ZERO
var _stick := Vector2.ZERO
var _mouse_owned := false
var _pitch := 0.0
var _bob := 0.0
var _exit_z := 0.0

func setup(seed_value: int) -> void:
	_seed = seed_value

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_rng.seed = _seed
	viewport_3d = SubViewport.new()
	viewport_3d.size = Vector2i(960, 540)
	viewport_3d.own_world_3d = true
	viewport_3d.msaa_3d = Viewport.MSAA_DISABLED
	viewport_3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport_3d)
	resized.connect(_sync_viewport_size)
	_sync_viewport_size()
	var surface := TextureRect.new()
	surface.texture = viewport_3d.get_texture()
	surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(surface)
	_world = Node3D.new()
	viewport_3d.add_child(_world)
	_make_materials()
	_make_maze()
	_make_player()
	grab_focus()

func _sync_viewport_size() -> void:
	if viewport_3d != null and size.x > 0.0 and size.y > 0.0:
		var ratio := minf(960.0 / size.x, 540.0 / size.y)
		viewport_3d.size = Vector2i((size * ratio).round())

func _exit_tree() -> void:
	if _mouse_owned and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _center(cell_pos: Vector2i) -> Vector3:
	return Vector3(float(cell_pos.x) * CELL, 0.0, float(cell_pos.y) * CELL)

func _key(point: Vector2i) -> int:
	return point.x + point.y * GRID

func _open_key(a: Vector2i, b: Vector2i) -> int:
	var first := _key(a)
	var second := _key(b)
	return mini(first, second) * GRID * GRID + maxi(first, second)

func _make_maze() -> void:
	var start := Vector2i(_rng.randi_range(0, GRID - 1), GRID - 1)
	var visited := {_key(start): true}
	var parents := {}
	var depth := {_key(start): 0}
	var removed := {}
	var stack: Array[Vector2i] = [start]
	var finish := start
	while not stack.is_empty():
		var current: Vector2i = stack.back()
		if current.y == 0 and int(depth[_key(current)]) > int(depth[_key(finish)]):
			finish = current
		var choices: Array[Vector2i] = []
		for facing in DIRS:
			var candidate := current + facing
			if candidate.x >= 0 and candidate.x < GRID and candidate.y >= 0 and candidate.y < GRID and not visited.has(_key(candidate)):
				choices.append(candidate)
		if choices.is_empty():
			stack.pop_back()
			continue
		var next: Vector2i = choices[_rng.randi_range(0, choices.size() - 1)]
		removed[_open_key(current, next)] = true
		visited[_key(next)] = true
		parents[_key(next)] = current
		depth[_key(next)] = int(depth[_key(current)]) + 1
		stack.append(next)
	var cursor := finish
	entry_path.append(_center(cursor))
	while cursor != start:
		cursor = parents[_key(cursor)]
		entry_path.append(_center(cursor))
	entry_path.reverse()
	var edge_keys := removed.keys()
	edge_keys.sort()
	map_signature = str(edge_keys) + "/" + str(start) + "/" + str(finish)
	var architecture := StaticBody3D.new()
	_world.add_child(architecture)
	var span := GRID * CELL
	var midpoint := float(GRID - 1) * CELL * 0.5
	_box(architecture, Vector3(midpoint, -0.10, midpoint), Vector3(span, 0.20, span), _slab_material)
	_box(architecture, Vector3(midpoint, WALL_HEIGHT + 0.10, midpoint), Vector3(span, 0.20, span), _slab_material)
	for y in range(GRID):
		for x in range(GRID):
			var cell_pos := Vector2i(x, y)
			var center := _center(cell_pos) + Vector3.UP * WALL_HEIGHT * 0.5
			if x == 0:
				_box(architecture, center - Vector3.RIGHT * CELL * 0.5, Vector3(WALL_THICKNESS, WALL_HEIGHT, CELL + WALL_THICKNESS), _wall_material)
			if y == 0 and cell_pos != finish:
				_box(architecture, center - Vector3.BACK * CELL * 0.5, Vector3(CELL + WALL_THICKNESS, WALL_HEIGHT, WALL_THICKNESS), _wall_material)
			if x == GRID - 1 or not removed.has(_open_key(cell_pos, cell_pos + Vector2i.RIGHT)):
				_box(architecture, center + Vector3.RIGHT * CELL * 0.5, Vector3(WALL_THICKNESS, WALL_HEIGHT, CELL + WALL_THICKNESS), _wall_material)
			if y == GRID - 1 or not removed.has(_open_key(cell_pos, cell_pos + Vector2i.DOWN)):
				_box(architecture, center + Vector3.BACK * CELL * 0.5, Vector3(CELL + WALL_THICKNESS, WALL_HEIGHT, WALL_THICKNESS), _wall_material)
	var finish_center := _center(finish)
	var corridor_length := 3.25
	var corridor_z := -CELL * 0.5 - corridor_length * 0.5
	var corridor_center := Vector3(finish_center.x, 0.0, corridor_z)
	_exit_z = -CELL * 0.5 - corridor_length
	_box(architecture, corridor_center + Vector3.DOWN * 0.10, Vector3(CELL, 0.20, corridor_length + 0.04), _slab_material)
	_box(architecture, corridor_center + Vector3.UP * (WALL_HEIGHT + 0.10), Vector3(CELL, 0.20, corridor_length + 0.04), _slab_material)
	for sign_x in [-1, 1]:
		_box(architecture, corridor_center + Vector3(float(sign_x) * CELL * 0.5, WALL_HEIGHT * 0.5, 0.0), Vector3(WALL_THICKNESS, WALL_HEIGHT, corridor_length + 0.04), _wall_material)
	arena_root = Node3D.new()
	arena_root.name = "LakeThreshold"
	_world.add_child(arena_root)
	arena_root.position = Vector3(finish_center.x, 0.0, _exit_z)
	entry_path.append(arena_root.position + Vector3.BACK * 0.85)
	navigation_path = entry_path.duplicate()
	# Keep the capsule on the shallow stone shore, not falling through water.
	_box(architecture, arena_root.position + Vector3(0, 0.9, -0.46), Vector3(7.7, 1.8, 0.12), null)
	for side in [-1, 1]:
		_box(architecture, arena_root.position + Vector3(float(side) * 3.72, 0.9, 0.51), Vector3(0.14, 1.8, 1.97), null)
		# The shore's rear edges border the opaque maze exterior on both sides.
		_box(architecture, arena_root.position + Vector3(float(side) * 2.46, 0.9, 1.53), Vector3(2.55, 1.8, 0.14), null)

func _box(body: StaticBody3D, at: Vector3, dims: Vector3, mat: Material) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dims
	collider.shape = shape
	collider.position = at
	body.add_child(collider)
	if mat == null:
		return
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dims
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(instance)

func _make_materials() -> void:
	var brick := Shader.new()
	brick.code = """
shader_type spatial;
render_mode unshaded;
uniform vec3 eye;
uniform bool slab = false;
uniform float sight = 2.85;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
float noise(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 plane = abs(wn.y) > 0.5 ? wp.xz : vec2(abs(wn.x) > 0.5 ? wp.z : wp.x, wp.y);
	vec2 grid = plane / vec2(0.61, slab ? 0.61 : 0.285);
	if (!slab) { grid.x += mod(floor(grid.y), 2.0) * 0.5; }
	vec2 brick_uv = fract(grid);
	vec2 border = min(brick_uv, 1.0 - brick_uv);
	float edge = min(border.x, border.y);
	float tile = smoothstep(0.022, 0.042, edge);
	float bevel = smoothstep(0.04, 0.10, edge);
	float n = noise(floor(grid));
	float grain = noise(floor(plane * 83.0));
	vec3 baked = mix(vec3(0.045, 0.046, 0.048), slab ? vec3(0.17, 0.16, 0.13) : vec3(0.42, 0.20, 0.125), tile);
	baked *= (0.76 + 0.34*n + 0.15*bevel + 0.10*grain);
	baked += tile * (1.0 - smoothstep(0.03, 0.085, brick_uv.y)) * vec3(0.052, 0.029, 0.016);
	float dist = distance(wp, eye);
	float halo = 1.0 - smoothstep(0.75, sight, dist);
	float incidence = max(0.0, dot(normalize(eye - wp), wn));
	ALBEDO = baked * halo * (0.65 + 0.35*incidence);
}
"""
	_wall_material = ShaderMaterial.new()
	_wall_material.shader = brick
	_slab_material = ShaderMaterial.new()
	_slab_material.shader = brick
	_slab_material.set_shader_parameter("slab", true)

func _make_player() -> void:
	avatar = CharacterBody3D.new()
	avatar.name = "BeaverFirstPerson"
	avatar.position = entry_path[0] + Vector3.UP * 0.04
	avatar.floor_snap_length = 0.2
	_world.add_child(avatar)
	var hit_shape := CapsuleShape3D.new()
	hit_shape.radius = 0.30
	hit_shape.height = 1.70
	var collider := CollisionShape3D.new()
	collider.position.y = hit_shape.height * 0.5
	collider.shape = hit_shape
	avatar.add_child(collider)
	camera = Camera3D.new()
	camera.current = true
	camera.position.y = EYE
	camera.near = 0.045
	camera.far = 95.0
	camera.fov = 77.0
	avatar.add_child(camera)
	var bg := Environment.new()
	bg.background_mode = Environment.BG_COLOR
	bg.background_color = Color("#07080d")
	bg.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	bg.ambient_light_color = Color("#8799ac")
	bg.ambient_light_energy = 0.38
	camera.environment = bg
	_face(entry_path[1] - entry_path[0], 1.0)
	_record(true)

func _face(direction: Vector3, weight: float) -> void:
	avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(-direction.x, -direction.z), weight)

func start_autowalk(speed: float = STEP_SPEED) -> void:
	## Traverses the shortest legal solution via the same physics as manual movement.
	_playback_speed = speed
	_playback_index = 1
	_playback = true

func begin_reverse() -> void:
	if reversing:
		return
	_record(true)
	reversing = true
	_reverse_index = _trail.size() - 1
	_reverse_clock = 0.0
	_playback = false

func _record(force: bool = false) -> void:
	var at := avatar.position
	var sample := Vector4(at.x, at.y, at.z, avatar.rotation.y)
	if force or _trail.is_empty() or Vector2(at.x - _trail[-1].x, at.z - _trail[-1].z).length_squared() >= 0.0049:
		_trail.append(sample)

func _reverse(delta: float) -> void:
	_reverse_clock += delta
	var budget := delta * 11.5
	while _reverse_index > 0 and budget > 0.0:
		var milestone: Vector4 = _trail[_reverse_index - 1]
		var point := Vector3(milestone.x, milestone.y, milestone.z)
		var dist := avatar.position.distance_to(point)
		if dist <= budget:
			budget -= dist
			avatar.position = point
			_reverse_index -= 1
		else:
			avatar.position = avatar.position.move_toward(point, budget)
			budget = 0.0
		avatar.rotation.y = lerp_angle(avatar.rotation.y, milestone.w, minf(delta * 9.0, 1.0))
	camera.rotation = Vector3(sin(_reverse_clock * 16.0) * 0.045, 0.0, sin(_reverse_clock * 25.0) * 0.065)
	camera.fov = move_toward(camera.fov, 98.0, 54.0 * delta)
	if _reverse_index <= 0:
		set_physics_process(false)
		back_at_house.emit()

func _physics_process(delta: float) -> void:
	if reversing:
		_reverse(delta)
		_update_darkness()
		return
	var movement := Vector2.ZERO
	if input_enabled:
		movement = _stick
		movement.x += float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
		movement.y += float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	var intent := avatar.basis * Vector3(movement.x, 0.0, movement.y).limit_length()
	var speed := STEP_SPEED
	if _playback and not reversing:
		var waypoint := entry_path[_playback_index]
		var to_point := waypoint - avatar.position
		to_point.y = 0.0
		if to_point.length() < 0.11:
			_playback_index += 1
			if _playback_index >= entry_path.size():
				_playback = false
				_face(Vector3.FORWARD, 1.0)
			else:
				waypoint = entry_path[_playback_index]
				to_point = waypoint - avatar.position
				to_point.y = 0.0
		if _playback:
			_face(to_point, minf(delta * 8.0, 1.0))
			intent = to_point.normalized()
			speed = minf(_playback_speed, to_point.length() / delta)
	avatar.velocity.x = intent.x * speed
	avatar.velocity.z = intent.z * speed
	avatar.velocity.y = -0.4 if avatar.is_on_floor() else maxf(avatar.velocity.y - 13.0 * delta, -9.0)
	avatar.move_and_slide()
	var fraction := minf(1.0, avatar.get_real_velocity().length() / STEP_SPEED)
	_bob += delta * fraction * 10.1
	camera.position.y = lerpf(camera.position.y, EYE + sin(_bob) * fraction * 0.035, minf(delta * 11.0, 1.0))
	_record()
	if not in_arena and avatar.position.z <= _exit_z + 0.92:
		in_arena = true
		arena_reached.emit()
	_update_darkness()

func _update_darkness() -> void:
	_wall_material.set_shader_parameter("eye", camera.global_position)
	_slab_material.set_shader_parameter("eye", camera.global_position)

func _look(relative: Vector2) -> void:
	avatar.rotation.y -= relative.x * 0.0046
	_pitch = clampf(_pitch - relative.y * 0.0046, -1.02, 1.02)
	camera.rotation.x = _pitch

func _gui_input(event: InputEvent) -> void:
	if not input_enabled or reversing:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.x < size.x * 0.47 and _move_touch < 0:
				_move_touch = touch.index
				_move_origin = touch.position
			elif _look_touch < 0:
				_look_touch = touch.index
		elif touch.index == _move_touch:
			_move_touch = -1
			_stick = Vector2.ZERO
		elif touch.index == _look_touch:
			_look_touch = -1
		accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _move_touch:
			_stick = ((drag.position - _move_origin) / 50.0).limit_length()
		elif drag.index == _look_touch:
			_look(drag.relative)
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_mouse_owned = true
		elif in_arena:
			request_throw()
		accept_event()

func _input(event: InputEvent) -> void:
	if not input_enabled or reversing or avatar == null:
		return
	if event is InputEventMouseMotion and _mouse_owned and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and _mouse_owned:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_mouse_owned = false
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_SPACE and in_arena:
			request_throw()
			get_viewport().set_input_as_handled()

func request_throw() -> void:
	if in_arena and not reversing and avatar.position.z <= _exit_z + 1.70:
		throw_pressed.emit(camera.global_position, -camera.global_basis.z)
