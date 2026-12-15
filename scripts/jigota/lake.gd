extends Node3D
## Isolated lake set and its deliberately stylized bell trial.
signal attempt_resolved(hit: bool)
signal projectile_launched
signal water_contact(world_position: Vector3)

const BELL_OFFSET := Vector3(0, 0, -7.0)
const BELL_CENTER := Vector3(0, 2.12, -15.7)
const MIN_THROW_SPEED := 6.3
const MAX_THROW_SPEED := 21.0
const FALL := 5.2
const WATER_Y := -0.07
const BELL_PATTERN_SECONDS := 5.55
const BELL_BLEND_SECONDS := 1.15
const BELL_RANGE_X := 3.65
const BELL_RANGE_DEPTH := 1.80
const BELL_RANGE_Y := 0.59
const GATE_WIDTH := 11.6
const GATE_HEIGHT := 6.35
const RAIL_HEIGHT := 4.68

var _rng := RandomNumberGenerator.new()
var _swans: Array[Node3D] = []
var _swan_wings: Array[Array] = []
var _drifts: Array[Vector3] = []
var _wakes: Array[MeshInstance3D] = []
var _bell: Node3D
var _bell_tether: Node3D
var _bell_bridge: Node3D
var _bell_carriage: Node3D
var _bell_time := 0.0
var _projectile: Node3D
var _projectile_velocity := Vector3.ZERO
var _projectile_age := 0.0
var _age := 0.0
var _ring := 0.0
var _rings: Array[MeshInstance3D] = []
var _splash_age := 10.0
var _splash: Node3D
var _shot := false
var _start: Vector3
var _time := 0.0


func _ready() -> void:
	_rng.seed = 689193
	_build_lake()
	_build_bell()
	_apply_bell_position()
	_build_swans()
	_batch_direct_meshes(self)
	_batch_direct_meshes(_bell)
	for swan in _swans:
		_batch_direct_meshes(swan)
	_build_splash()


static func _bell_pattern(mode: int, angle: float) -> Vector2:
	var x := sin(angle)
	var z := cos(angle)
	match mode:
		0: return Vector2(x, clampf(x * 0.78 + sin(angle * 2.0) * 0.15, -1.0, 1.0))
		1:
			var norm := pow(pow(absf(x), 7.0) + pow(absf(z), 7.0), 1.0 / 7.0)
			return Vector2(x, z) / norm
		2: return Vector2(x, sin(angle * 2.0) * 0.96)
		_: return Vector2(sin(angle + 0.19 * z), z)


static func bell_offset_at(time: float) -> Vector3:
	var t := maxf(time, 0.0)
	var cycle := floori(t / BELL_PATTERN_SECONDS)
	var phase := clampf(t - float(cycle) * BELL_PATTERN_SECONDS, 0.0, BELL_PATTERN_SECONDS)
	var angle := t * 1.95 + 0.22 * sin(t * 0.81) - 0.55
	var current := _bell_pattern(posmod(cycle, 4), angle)
	var future := _bell_pattern(posmod(cycle + 1, 4), angle)
	var blend := smoothstep(BELL_PATTERN_SECONDS - BELL_BLEND_SECONDS, BELL_PATTERN_SECONDS, phase)
	var path := current.lerp(future, blend)
	var hoist := sin(angle * 1.31 + 0.17) * 0.75 + sin(angle * 2.43 + 0.6) * 0.25
	return Vector3(path.x * BELL_RANGE_X, hoist * BELL_RANGE_Y, path.y * BELL_RANGE_DEPTH)


func _apply_bell_position() -> void:
	var moved := BELL_CENTER - BELL_OFFSET + bell_offset_at(_bell_time)
	_bell.position = moved + Vector3.UP * 0.56
	_bell_bridge.position.z = moved.z
	_bell_carriage.position.x = moved.x
	var anchor := Vector3(moved.x, RAIL_HEIGHT - 0.17, moved.z)
	var eye := _bell.position + Vector3.UP * 0.038
	var cable := eye - anchor
	_bell_tether.position = (anchor + eye) * 0.5
	_bell_tether.quaternion = Quaternion(Vector3.UP, cable.normalized())
	_bell_tether.scale.y = cable.length()


func bell_target() -> Vector3:
	return to_global(BELL_CENTER + bell_offset_at(_bell_time))


static func throw_speed(power: float) -> float:
	return lerpf(MIN_THROW_SPEED, MAX_THROW_SPEED, clampf(power, 0.0, 1.0))


func _intercept_velocity(origin: Vector3, flight_time: float) -> Vector3:
	var target := to_global(BELL_CENTER + bell_offset_at(_bell_time + flight_time))
	return (target - origin) / flight_time + Vector3.UP * (FALL * flight_time * 0.5)


func ideal_test_direction(origin: Vector3, power: float) -> Vector3:
	# Replay/QA only; player input never calls this solver.
	var speed_sq := pow(throw_speed(power), 2)
	var previous := 0.015
	for i in range(1, 300):
		var flight := float(i + 1) * 0.015
		if _intercept_velocity(origin, flight).length_squared() <= speed_sq:
			var low := previous
			var high := flight
			for _j in 18:
				var mid := (low + high) * 0.5
				if _intercept_velocity(origin, mid).length_squared() > speed_sq:low = mid
				else:high = mid
			return _intercept_velocity(origin, (low + high) * 0.5).normalized()
		previous = flight
	return Vector3.ZERO


func throw(origin: Vector3, direction: Vector3, power: float) -> bool:
	if _shot or not origin.is_finite() or not direction.is_finite() or not is_finite(power) or direction.length_squared() < 0.5 or not is_inside_tree():
		return false
	_shot = true
	_time = 0.0
	_start = origin
	_projectile_velocity = direction.normalized() * throw_speed(power)
	_projectile_age = 0.0
	_projectile = Node3D.new()
	add_child(_projectile)
	_projectile.global_position = origin
	_projectile.look_at(origin + direction.normalized(), Vector3.UP if absf(direction.normalized().y) < 0.98 else Vector3.RIGHT)
	var spinner := Node3D.new()
	_projectile.add_child(spinner)
	var azure := _mat(Color("#59b3ca"), 0.7, 0.08)
	var blade := _curved_blade(0.27, 0.075)
	_mesh(spinner, blade, Vector3.ZERO, azure)
	_mesh(spinner, BoxMesh.new(), Vector3(-0.15, -0.02, 0), _mat(Color("#9e653c"), 0.45, 0.14)).scale = Vector3(0.27, 0.043, 0.047)
	_mesh(spinner, _sphere(Vector3(0.085, 0.085, 0.06)), Vector3(-0.27, -0.02, 0), _mat(Color("#e49f54"), 0.6, 0.27))
	projectile_launched.emit()
	return true


func _physics_process(delta: float) -> void:
	var old_bell := BELL_CENTER + bell_offset_at(_bell_time)
	_bell_time += delta
	_apply_bell_position()
	if not _shot:
		return
	var before := _projectile.global_position
	_time += delta
	_projectile_age += delta
	var after := _start + _projectile_velocity * _time + Vector3.DOWN * (FALL * _time * _time * 0.5)
	var local_before := to_local(before)
	var local_after := to_local(after)
	# Held bell mesh is a flared frustum; intersect the sweep against two
	# bounded body sections rather than awarding based on proximity to center.
	var new_bell := BELL_CENTER + bell_offset_at(_bell_time)
	for sample in range(1, 7):
		var fraction := float(sample) / 6.0
		var p := local_before.lerp(local_after, fraction) - old_bell.lerp(new_bell, fraction)
		var radius := lerpf(0.59, 0.25, clampf((p.y + 0.39) / 0.78, 0.0, 1.0))
		if p.y > -0.45 and p.y < 0.43 and Vector2(p.x, p.z).length() < radius + 0.035:
			_finish(true)
			return
	var boundary := absf(local_after.x) > 11.6 or local_after.z < -26.3 or local_after.z > 3.0
	if local_after.y <= WATER_Y and local_after.z < -0.38:
		var t := clampf((local_before.y - WATER_Y) / maxf(local_before.y - local_after.y, 0.00001), 0.0, 1.0)
		var splash_at := local_before.lerp(local_after, t)
		_splash.position = splash_at
		_splash_age = 0.0
		water_contact.emit(to_global(splash_at))
		_finish(false)
		return
	if boundary or _projectile_age > 4.5 or local_after.y < -0.1:
		_finish(false)
		return
	_projectile.global_position = after
	_projectile.get_child(0).rotation.z += delta * 24.0


func _finish(hit: bool) -> void:
	_shot = false
	_projectile.queue_free()
	_projectile = null
	if hit:
		_ring = 1.32
	attempt_resolved.emit(hit)


func _process(delta: float) -> void:
	_age += delta
	for i in _swans.size():
		var a := _age * (0.18 + float(i) * 0.035) + i * 2.1
		var d := _drifts[i]
		var swan := _swans[i]
		swan.position = Vector3(d.x + sin(a) * d.z, WATER_Y + sin(_age * 1.43 + i) * 0.018, d.y + cos(a) * 0.62)
		swan.rotation.y = atan2(cos(a) * d.z, -sin(a) * 0.62)
		_animate_swan(i, _age)
		var wake := _wakes[i]
		wake.position = swan.position + Vector3(0.0, 0.017, 0.0)
		wake.rotation.y = swan.rotation.y
		var s := 1.0 + 0.16 * sin(_age * 0.7 + i)
		wake.scale = Vector3(s, 1.0, s)
	if _ring > 0.0:
		_ring = maxf(0.0, _ring - delta)
		_bell.rotation.z = sin((1.32 - _ring) * 20.0) * _ring * 0.20
		_bell.rotation.x = sin((1.32 - _ring) * 17.0) * _ring * 0.09
	_splash_age += delta
	for i in _rings.size():
		var t := _splash_age - i * 0.13
		var ring := _rings[i]
		ring.visible = t >= 0.0 and t <= 0.9
		if ring.visible:
			var size := 0.26 + t * 1.62
			ring.scale = Vector3(size, 1, size)
			var m := ring.material_override as StandardMaterial3D
			m.albedo_color.a = (1.0 - t / 0.9) * 0.65


func _build_lake() -> void:
	var water_plane := PlaneMesh.new()
	water_plane.size = Vector2(26, 26.5)
	var water := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec2 lake_p;
void vertex() { lake_p = VERTEX.xz; }
void fragment() {
	vec2 p = lake_p + vec2(0.0, -13.55);
	float waves = sin(p.y*11.0 + p.x*1.9 + sin(p.x*3.1 - TIME*0.68)*0.82 + TIME*1.52);
	float second = sin(p.y*7.0 - p.x*2.7 + sin(p.y*1.0)*1.9 - TIME*0.89);
	float shimmer = pow(max(0.0, waves*.68+second*.32), 5.0);
	float moon = exp(-abs(p.x-1.6-sin(p.y*0.9)*.22)*.54);
	float gold = exp(-abs(p.x+0.07-sin(p.y*2.9)*.15)*4.0);
	float falloff = .68 + .27*sin(p.y*.19);
	ALBEDO = vec3(.022, .051, .067)*falloff + vec3(.17,.33,.41)*shimmer*(.25+moon*.75) + vec3(.67,.37,.11)*gold*shimmer*.25;
}
"""
	water.shader = shader
	_mesh(self, water_plane, Vector3(0, WATER_Y, -13.55), water)
	var shore := StaticBody3D.new()
	shore.collision_layer = 1
	add_child(shore)
	shore.position = Vector3(0, -0.24, 0.57)
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(7.6, 0.48, 1.9)
	collider.shape = box
	shore.add_child(collider)
	# Invisible shore stop: this trial is aim-and-throw, not a swimming scene.
	for data in [
		[Vector3(0, 0.62, -0.39), Vector3(7.65, 1.24, 0.10)],
		[Vector3(-3.78, 0.62, 0.53), Vector3(0.10, 1.24, 1.90)],
		[Vector3(3.78, 0.62, 0.53), Vector3(0.10, 1.24, 1.90)]
	]:
		var edge := CollisionShape3D.new()
		var edge_box := BoxShape3D.new()
		edge_box.size = data[1]
		edge.shape = edge_box
		edge.position = (data[0] as Vector3) - shore.position
		shore.add_child(edge)
	var slabs := [_mat(Color("#303a3d"), 0.8, 0.42), _mat(Color("#263339"), 0.8, 0.45), _mat(Color("#384147"), 0.8, 0.45)]
	for x in range(-4, 4):
		for z in 2:
			var slab := _box(self, Vector3(0.925, 0.44, 0.94), Vector3(x * 0.94 + 0.47, -0.24, float(z) * 0.95 + 0.08), slabs[_rng.randi_range(0, 2)])
			slab.rotation.y = _rng.randf_range(-0.022, 0.022)
	var rock := [_mat(Color("#17282e"), 0.9, 0.45), _mat(Color("#23373e"), 0.85, 0.48), _mat(Color("#2f4142"), 0.9, 0.40)]
	for i in 78:
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := Vector3(side * _rng.randf_range(3.2, 9.5), 0.06, _rng.randf_range(-22.5, 0.0))
		if i >= 58:
			at = Vector3(_rng.randf_range(-11, 11), 0.05, _rng.randf_range(-24.4, -21.0))
		var boulder := _mesh(self, _sphere(Vector3(_rng.randf_range(0.58, 2.35), _rng.randf_range(0.26, 0.8), _rng.randf_range(0.48, 1.35)), 6, 3), at, rock[_rng.randi_range(0, 2)])
		boulder.rotation.y = _rng.randf_range(0.0, TAU)
	var reeds := _mat(Color("#334745"), 0.8, 0.45)
	var burgundy := _mat(Color("#563e3b"), 0.9, 0.37)
	for i in 44:
		var sign_x := -1.0 if i % 2 == 0 else 1.0
		var z := _rng.randf_range(-6.0, 0.0) if i < 29 else _rng.randf_range(-15.0, -8.0)
		var position_ := Vector3(sign_x * _rng.randf_range(2.4, 4.65), -0.04, z)
		var h := _rng.randf_range(0.18, 0.8)
		var tip := position_ + Vector3(sign_x * _rng.randf_range(0.01, 0.12), h, _rng.randf_range(-0.11, 0.11))
		_rod(self, position_, tip, 0.014, reeds, 4)
		if i % 3 == 0:
			_rod(self, tip - Vector3.UP * 0.04, tip + Vector3.UP * 0.05, 0.028, burgundy, 5)
	var backdrop := _mat(Color("#112129"), 0.85, 0.44)
	for i in range(-6, 7):
		var x := i * 2.04
		var h := _rng.randf_range(1.75, 4.0)
		_box(self, Vector3(_rng.randf_range(1.7, 2.45), h, 2.1), Vector3(x, h * 0.42 - 0.15, -24.76), backdrop)
	var moon := _mesh(self, _sphere(Vector3(0.66, 0.66, 0.3)), Vector3(2.5, 3.6, -23.38), _mat(Color("#819bab"), 0.7, 0.9))
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light(Vector3(2.4, 3.9, -5.7), Color("#86c5df"), 0.75, 8.0)
	_light(Vector3(-2.2, 2.0, -0.75), Color("#678fa2"), 0.52, 4.65)


func _build_bell() -> void:
	var platform := Node3D.new()
	add_child(platform)
	platform.position = BELL_OFFSET
	var stone := _mat(Color("#373742"), 0.91, 0.53)
	var ash := _mat(Color("#555462"), 0.88, 0.50)
	var dark := _mat(Color("#1b232b"), 0.87, 0.46)
	var steel := _mat(Color("#303d48"), 0.53, 0.26)
	var wood := _mat(Color("#5a4035"), 0.84, 0.40)
	var weathered := _mat(Color("#2e2b30"), 0.88, 0.47)
	var rope := _mat(Color("#c5a372"), 0.76, 0.42)
	var bronze := _mat(Color("#a16633"), 0.48, 0.49)
	var rim := _mat(Color("#d09851"), 0.45, 0.62)
	var shadow := _mat(Color("#271b18"), 0.83, 0.50)
	_box(platform, Vector3(GATE_WIDTH + 1.6, 0.56, 4.1), Vector3(0, -0.19, -10.6), dark)
	_box(platform, Vector3(GATE_WIDTH + 0.59, 0.29, 3.5), Vector3(0, 0.09, -10.9), stone)
	var gate_z := -11.65
	for side in [-1, 1]:
		var x := float(side) * GATE_WIDTH * 0.46
		_box(platform, Vector3(1.47, 0.76, 2.44), Vector3(x, 0.46, gate_z), ash)
		for j in 8:
			var width := 1.26 - float(j) * 0.034
			var y := 0.67 + float(j) * 0.66
			_box(platform, Vector3(width, 0.638, 1.45), Vector3(x, y, gate_z), stone if j % 3 != 1 else ash)
			if j % 3 == 0:
				_box(platform, Vector3(width + 0.18, 0.085, 1.59), Vector3(x, y + 0.26, gate_z), dark)
		_box(platform, Vector3(1.62, 0.29, 1.76), Vector3(x, 5.84, gate_z), ash)
		_box(platform, Vector3(1.39, 0.38, 1.60), Vector3(x, 6.12, gate_z), stone)
		_box(platform, Vector3(0.39, 0.34, 6.35), Vector3(x, RAIL_HEIGHT + 0.14, -8.67), weathered)
		_box(platform, Vector3(0.22, 0.12, 6.18), Vector3(x, RAIL_HEIGHT + 0.37, -8.67), steel)
		_rod(platform, Vector3(x, 3.24, gate_z + 0.70), Vector3(x, RAIL_HEIGHT + 0.07, -6.03), 0.12, dark, 6)
		var door_x := float(side) * 2.37
		_box(platform, Vector3(4.67, 4.92, 0.36), Vector3(door_x, 2.63, gate_z), dark)
		for plank in 10:
			var lx := door_x + (float(plank) - 4.5) * 0.463
			_box(platform, Vector3(0.443, 4.72, 0.13), Vector3(lx, 2.63, gate_z + 0.20), wood if plank % 3 != 1 else weathered)
		for y:float in [0.73, 1.94, 3.33, 4.50]:
			_box(platform, Vector3(4.61, 0.18, 0.12), Vector3(door_x, y, gate_z + 0.32), steel)
			for rung in 6:
				_cylinder(platform, 0.045, 0.045, 0.05, Vector3(door_x + 0.68 * float(rung - 3) + 0.32, y, gate_z + 0.402), ash, 8).rotation.x = PI * 0.5
		_rod(platform, Vector3(door_x - 2.08, 0.63, gate_z + 0.36), Vector3(door_x + 2.08, 4.68, gate_z + 0.36), 0.086, steel, 5)
	_box(platform, Vector3(GATE_WIDTH, 0.66, 1.25), Vector3(0, 5.42, gate_z), stone)
	_box(platform, Vector3(GATE_WIDTH + 0.3, 0.19, 1.37), Vector3(0, 5.83, gate_z), ash)
	for j in 12:
		var x := (float(j) - 5.5) * 0.89
		_box(platform, Vector3(0.55, GATE_HEIGHT - 5.85, 0.82), Vector3(x, 6.08, gate_z + 0.12), stone if j % 3 != 1 else ash)
	_bell_bridge = Node3D.new()
	platform.add_child(_bell_bridge)
	_box(_bell_bridge, Vector3(GATE_WIDTH - 0.52, 0.32, 0.40), Vector3(0, RAIL_HEIGHT, 0), weathered)
	_box(_bell_bridge, Vector3(GATE_WIDTH - 0.62, 0.10, 0.12), Vector3(0, RAIL_HEIGHT + 0.18, 0.19), steel)
	_bell_carriage = Node3D.new()
	_bell_bridge.add_child(_bell_carriage)
	_box(_bell_carriage, Vector3(0.40, 0.19, 0.45), Vector3(0, RAIL_HEIGHT - 0.17, 0), bronze)
	for x:float in [-0.15, 0.15]:
		_cylinder(_bell_carriage, 0.09, 0.09, 0.087, Vector3(x, RAIL_HEIGHT - 0.02, 0.22), steel, 9).rotation.x = PI * 0.5
	_bell_tether = Node3D.new()
	platform.add_child(_bell_tether)
	_cylinder(_bell_tether, 0.039, 0.039, 1.0, Vector3.ZERO, rope, 7)
	_bell = Node3D.new()
	platform.add_child(_bell)
	_bell.position = BELL_CENTER - BELL_OFFSET + Vector3.UP * 0.56
	_cylinder(_bell, 0.09, 0.09, 0.19, Vector3(0, -0.08, 0), rim)
	_cylinder(_bell, 0.24, 0.35, 0.29, Vector3(0, -0.31, 0), bronze)
	_cylinder(_bell, 0.35, 0.43, 0.27, Vector3(0, -0.58, 0), bronze)
	_cylinder(_bell, 0.43, 0.57, 0.20, Vector3(0, -0.81, 0), bronze)
	_cylinder(_bell, 0.575, 0.61, 0.058, Vector3(0, -0.914, 0), rim)
	_cylinder(_bell, 0.364, 0.367, 0.023, Vector3(0, -0.465, 0), rim)
	_cylinder(_bell, 0.485, 0.485, 0.016, Vector3(0, -0.792, 0), rim)
	_cylinder(_bell, 0.551, 0.551, 0.014, Vector3(0, -0.946, 0), shadow)
	_rod(_bell, Vector3(0, -0.76, 0), Vector3(0, -0.978, 0), 0.024, bronze)
	_mesh(_bell, _sphere(Vector3(0.17, 0.17, 0.17)), Vector3(0, -0.98, 0), rim)
	var glass := _mat(Color("#ffbb68"), 0.43, 1.1)
	for side in [-1, 1]:
		var x := float(side) * 4.51
		_box(platform, Vector3(0.28, 0.38, 0.28), Vector3(x, 3.23, -10.50), glass)
		_box(platform, Vector3(0.34, 0.075, 0.34), Vector3(x, 2.99, -10.50), dark)
		_box(platform, Vector3(0.34, 0.075, 0.34), Vector3(x, 3.48, -10.50), dark)
		_light(Vector3(x, 3.3, -10.15) + BELL_OFFSET, Color("#ffd086"), 2.4, 6.4)
	_light(Vector3(0, 4.12, -7.1) + BELL_OFFSET, Color("#ffc18a"), 1.38, 7.3)
	_batch_direct_meshes(_bell_bridge)
	_batch_direct_meshes(_bell_carriage)
	_batch_direct_meshes(platform)


func _animate_swan(index: int, age: float) -> void:
	# Two short shake-off beats per burst, staggered across the flock so it
	# never behaves like a row of synchronized props. Keep swimming in place.
	var period := 8.7 + float(index) * 2.45
	var phase := fposmod(age + float(index) * 2.87 + period - 2.2, period)
	var strongest := 0.0
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var lag := 0.10 * k + 0.035 * index
		var t := phase - lag
		var spread := smoothstep(0.0, 0.28, t) * (1.0 - smoothstep(1.02, 1.45, t))
		var beat := 0.5 + 0.5 * cos(TAU * (t - 0.36) * 2.25)
		var lift := spread * (0.18 + 0.78 * beat) * (1.0 - 0.12 * k)
		var relaxed := 0.025 * sin(age * 2.1 + float(index) + float(k))
		var shoulder: Node3D = _swan_wings[index][k]
		shoulder.rotation = Vector3(0.025 + relaxed + lift, -side * (0.08 + 1.07 * spread), side * (0.12 + 0.05 * spread))
		strongest = maxf(strongest, lift)
	_swans[index].rotation.z = 0.022 * sin(age * 1.43 + float(index)) + 0.03 * strongest
	_swans[index].position.y += strongest * 0.024


func _build_swans() -> void:
	var white := _mat(Color("#c5d0cf"), 0.8, 0.61)
	var feather := _mat(Color("#a2b3b6"), 0.8, 0.53)
	var black := _mat(Color("#1b272d"), 0.85, 0.54)
	var amber := _mat(Color("#bd773e"), 0.7, 0.55)
	for i in 3:
		var swan := Node3D.new()
		add_child(swan)
		_swans.append(swan)
		_drifts.append([Vector3(-1.83, -4.14, 0.77), Vector3(1.96, -5.66, 0.66), Vector3(-0.64, -6.68, 0.64)][i])
		var scale_ := [0.92, 0.78, 0.65][i] as float
		swan.scale = Vector3.ONE * scale_
		_mesh(swan, _sphere(Vector3(0.45, 0.26, 0.82)), Vector3(0, 0.105, 0), white)
		_mesh(swan, _sphere(Vector3(0.35, 0.15, 0.36), 9, 5), Vector3(0, 0.17, -0.31), feather).rotation.x = 0.22
		var pair: Array[Node3D] = []
		for side in [-1, 1]:
			var shoulder := Node3D.new()
			swan.add_child(shoulder)
			shoulder.position = Vector3(side * 0.145, 0.166, 0.19)
			_mesh(shoulder, _sphere(Vector3(0.23, 0.16, 0.64), 10, 5), Vector3(side * 0.048, 0.017, -0.223), white)
			for j in 4:
				var quill := _mesh(shoulder, _sphere(Vector3(0.054, 0.052, 0.42), 8, 4), Vector3(side * (0.006 + j * 0.043), 0.049 - j * 0.016, -0.304 + j * 0.034), feather)
				quill.rotation.y = side * (0.06 + j * 0.065)
			_batch_direct_meshes(shoulder)
			pair.append(shoulder)
		_swan_wings.append(pair)
		var neck := Curve3D.new()
		var points := [
			Vector3(0, 0.13, 0.29),
			Vector3(0, 0.27, 0.35),
			Vector3(0, 0.41, 0.29),
			Vector3(0, 0.54, 0.29),
			Vector3(0, 0.60, 0.37),
			Vector3(0, 0.57, 0.47)
		]
		for point in points:
			neck.add_point(point, Vector3.ZERO, Vector3.ZERO)
		var prev := neck.sample_baked(0)
		var count := 17
		for j in range(1, count + 1):
			var t := float(j) / count
			var knot := neck.sample_baked(t * neck.get_baked_length())
			var width := lerpf(0.079, 0.044, t)
			_rod(swan, prev, knot, width, white, 8)
			_mesh(swan, _sphere(Vector3.ONE * width * 2.0, 8, 4), knot, white)
			prev = knot
		_mesh(swan, _sphere(Vector3(0.14, 0.12, 0.14)), Vector3(0, 0.57, 0.47), white)
		_mesh(swan, _sphere(Vector3(0.087, 0.073, 0.073)), Vector3(0, 0.553, 0.525), black)
		_rod(swan, Vector3(0, 0.545, 0.56), Vector3(0, 0.522, 0.646), 0.028, amber, 6)
		for side in [-1, 1]:
			_mesh(swan, _sphere(Vector3.ONE * 0.022, 7, 4), Vector3(side * 0.063, 0.581, 0.495), black)
		var wake := _mesh(self, _wake_mesh(), swan.position, _mat(Color("#586d72"), 0.64, 0.58))
		_wakes.append(wake)


func _build_splash() -> void:
	_splash = Node3D.new()
	add_child(_splash)
	for i in 3:
		var torus := TorusMesh.new()
		torus.inner_radius = 0.27
		torus.outer_radius = 0.29
		torus.rings = 27
		torus.ring_segments = 5
		var material := _mat(Color("#a6c2c7"), 0.65, 0.74)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var mesh := _mesh(_splash, torus, Vector3.UP * (0.032 + i * 0.004), material)
		mesh.visible = false
		_rings.append(mesh)


func _wake_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for line in 3:
		var radius := 0.30 + line * 0.19
		var half_width := 0.012 - line * 0.002
		for i in 16:
			var a := lerpf(0.55, TAU - 0.55, float(i) / 16.0)
			var b := lerpf(0.55, TAU - 0.55, float(i + 1) / 16.0)
			var p := Vector3(sin(a), 0, cos(a) * 1.2)
			var q := Vector3(sin(b), 0, cos(b) * 1.2)
			for vertex in [p * radius, q * (radius + half_width), q * radius, p * radius, p * (radius + half_width), q * (radius + half_width)]:
				surface.add_vertex(vertex)
	surface.generate_normals()
	return surface.commit()


func _curved_blade(radius: float, width: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 18:
		var a := float(i) / 18.0
		var b := float(i + 1) / 18.0
		var pa := Vector3(cos(a * 3.95 + 0.45), sin(a * 3.95 + 0.45), 0.0)
		var pb := Vector3(cos(b * 3.95 + 0.45), sin(b * 3.95 + 0.45), 0.0)
		var ar := pa * (radius - width * pow(sin(a * PI), 0.65))
		var br := pb * (radius - width * pow(sin(b * PI), 0.65))
		for p in [pa * radius, ar, br, pa * radius, br, pb * radius]:
			surface.add_vertex(p)
	surface.generate_normals()
	return surface.commit()


func _mat(c: Color, roughness: float, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = roughness
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = glow
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _mesh(parent: Node3D, geometry: Mesh, position_: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = geometry
	if geometry.has_meta("arena_scale"):
		instance.scale = geometry.get_meta("arena_scale")
	instance.material_override = material
	instance.position = position_
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _sphere(size: Vector3, segments := 12, rings := 7) -> SphereMesh:
	# Unit primitive; _mesh applies the requested per-axis diameter.
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = segments
	mesh.rings = rings
	mesh.set_meta("arena_scale", size)
	return mesh


func _box(parent: Node3D, size: Vector3, position_: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent, mesh, position_, material)


func _cylinder(parent: Node3D, top: float, bottom: float, height_: float, position_: Vector3, material: Material, segments := 23) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height_
	mesh.radial_segments = segments
	mesh.rings = 0
	return _mesh(parent, mesh, position_, material)


func _rod(parent: Node3D, start: Vector3, end: Vector3, radius: float, material: Material, segments := 9) -> MeshInstance3D:
	var axis := end - start
	var rod := _cylinder(parent, radius, radius, axis.length(), (start + end) / 2.0, material, segments)
	rod.quaternion = Quaternion(Vector3.UP, axis.normalized())
	return rod


func _light(position_: Vector3, color: Color, energy: float, range_: float) -> void:
	var light := OmniLight3D.new()
	light.position = position_
	light.light_color = color
	light.light_energy = energy
	light.omni_range = range_
	add_child(light)


func _batch_direct_meshes(parent: Node3D) -> void:
	# Keeps mobile draw calls bounded. Each independently moving swan and the
	# swinging bell remain separate batches with their own transform.
	var by_material := {}
	for child in parent.get_children():
		var instance := child as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		var material := instance.material_override
		if not by_material.has(material):
			by_material[material] = []
		by_material[material].append(instance)
	for material in by_material:
		var instances: Array = by_material[material]
		if instances.size() <= 1:
			continue
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		for instance: MeshInstance3D in instances:
			batch.append_from(instance.mesh, 0, instance.transform)
			instance.queue_free()
		_mesh(parent, batch.commit(), Vector3.ZERO, material)
