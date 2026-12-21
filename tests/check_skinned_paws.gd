extends SceneTree
## CPU readback of actual imported skin vertices, not joint or landmark heights.
## Run from the game project: godot --headless -s path/to/this.gd (native imports)
## External imports optional: -- --full=/file.glb --low=/file.glb
## Optional --report-only retains metrics for baseline comparison without asserting tolerances.
const PAWS := [&"paw_fore_L", &"paw_fore_R", &"paw_hind_L", &"paw_hind_R"]
const WRISTS := [&"wrist_fore_L", &"wrist_fore_R", &"hock_hind_L", &"hock_hind_R"]
const BELOW_FLOOR_M := 0.008
const ABOVE_FLOOR_M := 0.015
const MIN_LIMB_WEIGHT := 0.50
const SOLE_SLAB_M := 0.012
const CARD_CONTACT_METRES := 0.027

var _sk: Skeleton3D
var _motion: Node3D
var _pads: Array[Array] = [[], [], [], []]
var _failures := 0
var _report_only := false

func _initialize() -> void:
	_run.call_deferred()

func _expect(pass_check: bool, label: String) -> void:
	if not pass_check:
		_failures += 1
		print("CONTACT_LIMIT_EXCEEDED ", label)

func _evaluate(dt: float, n: int) -> void:
	for _i: int in n: _motion.call("_evaluate", dt)
	_sk.force_update_all_bone_transforms()

func _bone_for(skin: Skin, j: int) -> int:
	if j < 0 or j >= skin.get_bind_count(): return -1
	var name := skin.get_bind_name(j)
	return _sk.find_bone(name) if not name.is_empty() else skin.get_bind_bone(j)

func _record_pads(visual: Node3D) -> bool:
	_pads = [[], [], [], []]
	for node in visual.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.skin == null or mesh.mesh == null or mesh.get_node_or_null(mesh.skeleton) != _sk:
			continue
		var bones: PackedInt32Array = []
		var poses: Array[Transform3D] = []
		for bind: int in mesh.skin.get_bind_count():
			bones.push_back(_bone_for(mesh.skin, bind))
			poses.push_back(mesh.skin.get_bind_pose(bind))
		for surface: int in mesh.mesh.get_surface_count():
			var a := mesh.mesh.surface_get_arrays(surface)
			if a[Mesh.ARRAY_VERTEX] == null or a[Mesh.ARRAY_BONES] == null or a[Mesh.ARRAY_WEIGHTS] == null: continue
			var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var joints: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			if vertices.is_empty() or joints.size() != weights.size() or joints.size() % vertices.size() != 0: continue
			var stride := int(joints.size() / float(vertices.size()))
			if stride not in [4, 8]: continue
			var candidate = {"mesh": mesh, "verts": vertices, "joints": joints, "weights": weights, "stride": stride, "bones": bones, "poses": poses}
			for i: int in vertices.size():
				var p := _point(candidate, i, true)
				for k in PAWS.size():
					var paw := _sk.find_bone(PAWS[k])
					var wrist := _sk.find_bone(WRISTS[k])
					var rest := _sk.get_bone_global_rest(paw).origin
					# Centre of low foot geometry, not a landmark chosen as the floor.
					if p.distance_to(rest) > 0.115 or p.y > rest.y + 0.028: continue
					var influence := 0.0
					for j: int in stride:
						var at := i * stride + j
						var b := joints[at]
						if b >= 0 and b < bones.size() and bones[b] in [paw, wrist]: influence += weights[at]
					if influence >= MIN_LIMB_WEIGHT:
						_pads[k].append({"surface": candidate, "id": i, "rest_y": p.y})
	for k in PAWS.size():
		if _pads[k].is_empty():
			printerr("No weighted sole vertices for ", PAWS[k])
			return false
		_pads[k].sort_custom(func(l, r): return l.rest_y < r.rest_y)
		var y: float = _pads[k][0].rest_y + SOLE_SLAB_M
		_pads[k] = _pads[k].filter(func(v): return v.rest_y <= y)
		if _pads[k].size() < 3: return false
	return true

func _point(s: Dictionary, i: int, rest := false) -> Vector3:
	var p: Vector3 = s.verts[i]
	var sum := Vector3.ZERO
	var weight := 0.0
	for j: int in s.stride:
		var at: int = i * s.stride + j
		var joint: int = s.joints[at]
		var w: float = s.weights[at]
		if w <= 0.0 or joint < 0 or joint >= s.bones.size(): continue
		var b: int = s.bones[joint]
		if b < 0 or b >= _sk.get_bone_count(): continue
		var pose := _sk.get_bone_global_rest(b) if rest else _sk.get_bone_global_pose(b)
		var bind_pose: Transform3D = s.poses[joint]
		sum += w * (pose * (bind_pose * p))
		weight += w
	return _sk.to_global(sum / weight if weight > 0.0 else p)

func _sole(k: int, rest := false) -> Dictionary:
	var lower := Vector3(INF, INF, INF)
	var upper := Vector3(-INF, -INF, -INF)
	for sample: Dictionary in _pads[k]:
		var p := _point(sample.surface, sample.id, rest)
		lower = lower.min(p)
		upper = upper.max(p)
	return {"low": lower.y, "high": upper.y, "centre": (lower+upper)*0.5, "samples": _pads[k].size()}

func _pose_report(label: String, expect_plant_count: int) -> void:
	var grounded := 0
	var parts: Array[String] = []
	for k in PAWS.size():
		var contact := _sole(k)
		var y: float = contact.low
		if y >= -BELOW_FLOOR_M and y <= ABOVE_FLOOR_M: grounded += 1
		_expect(y >= -BELOW_FLOOR_M, "%s %s penetrates floor (%.1f mm)" % [label, PAWS[k], y*1000])
		parts.append("%s=%.1f mm/%d" % [PAWS[k], y*1000,contact.samples])
	print(label, " | ", ", ".join(parts))
	_expect(grounded >= expect_plant_count, "%s only %s/%s required geometry contacts" % [label, grounded, expect_plant_count])

func _contact_at(world_target: Vector3) -> float:
	var best := INF
	for sample: Dictionary in _pads[0]:
		best = minf(best, _point(sample.surface, sample.id).distance_to(world_target))
	return best

func _run_rig(path: String, reduced: bool) -> bool:
	var motion: Script = load("res://scripts/jobs/zhuchka_motion.gd")
	if motion == null or not motion.can_instantiate(): return false
	var visual: Node3D
	if path.begins_with("res://"):
		var packed := load(path) as PackedScene
		if packed == null: return false
		visual = packed.instantiate() as Node3D
	else:
		var importer := GLTFDocument.new()
		var state := GLTFState.new()
		if importer.append_from_file(path, state) != OK: return false
		visual = importer.generate_scene(state) as Node3D
	if visual == null: return false
	_motion = motion.new() as Node3D
	root.add_child(_motion)
	_motion.add_child(visual)
	var ss := visual.find_children("*", "Skeleton3D", true, false)
	if ss.size() != 1: return false
	_sk = ss.front() as Skeleton3D
	if not _motion.call("configure", _sk, reduced):
		printerr("Candidate uses unexpected live Skeleton3D")
		return false
	_motion.set_process(false)
	print("=== ", "low" if reduced else "close", " ", path, " ===")
	if not _record_pads(visual): return false
	for k in PAWS.size():
		# Make an import-frame mismatch obvious instead of mistaking it for actual contact.
		var rest := _sole(k, true)
		print("rest ", PAWS[k], " ", rest)
		var c: Vector3 = rest.centre
		if c.distance_to(_sk.to_global(_sk.get_bone_global_rest(_sk.find_bone(PAWS[k])).origin)) > 0.13: return false
	_evaluate(1.0/60, 60)
	_pose_report("standing", 4)
	_motion.call("set_pose", &"sitting")
	_evaluate(1.0/60, 90)
	_pose_report("sitting", 2)
	_motion.call("set_pose", &"lying")
	_evaluate(1.0/60, 90)
	_pose_report("lying", 0)

	_motion.call("set_pose", &"sitting")
	_evaluate(1.0/60, 90)
	var measured: Array[float] = []
	var table := visual.to_global(Vector3(0.356, 0.39, 0.0))
	_motion.call("set_paw_target", table)
	_motion.connect("paw_contact", func(_p: Vector3): measured.append(_contact_at(table)), CONNECT_ONE_SHOT)
	_motion.call("play_cue", &"card_paw", 1.0)
	_evaluate(1.0/60, 100)
	print("card reach, actual sole-to-card metres: ", measured)
	_expect(measured.size()==1 and measured[0]<CARD_CONTACT_METRES, "visible pad comes within 27 mm of card")
	_motion.call("set_pose", &"standing")
	_evaluate(1.0/60, 90)
	var fore_rest: Vector3 = _sole(1).centre
	var worst := 0.0
	if _motion.call("go_to_mark", &"player", _motion.global_position + Vector3(0.23, 0.0, 0.0)):
		for i in 30:
			_evaluate(1.0/60, 1)
			var fore: Dictionary = _sole(1)
			var now: Vector3 = fore.centre
			worst = maxf(worst, Vector2(now.x-fore_rest.x, now.z-fore_rest.z).length())
			_expect(fore.low >= -BELOW_FLOOR_M and fore.low <= ABOVE_FLOOR_M, "stance pad does not leave floor")
		print("walk first 30 frames, right fore pad horizontal drift: %.1f mm" % (1000*worst))
		_expect(worst < 0.016, "right fore pad does not slide as root advances")
	else:
		_expect(false, "real animator refuses clear 23 cm booth walk")
	_motion.queue_free()
	return true

func _run() -> void:
	var versions := ["res://assets/jobs/guard/zhuchka-rigged.glb", "res://assets/jobs/guard/zhuchka-rigged-low.glb"]
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--full="): versions[0] = arg.trim_prefix("--full=")
		if arg.begins_with("--low="): versions[1] = arg.trim_prefix("--low=")
		if arg == "--report-only": _report_only = true
	for i in versions.size():
		var path: String = versions[i]
		if path.is_empty() or not _run_rig(path, i == 1):
			printerr("Could not measure rig quality ", i, " at ", path)
			quit(2)
			return
	print("Zhuchka actual mesh contact checks, tolerance breaches: ", _failures)
	quit(1 if _failures and not _report_only else 0)
