extends RefCounted
## No shell, no shared library, no access to the unseen stock or player's hand.
const Native := preload("res://scripts/systems/android_native_engine.gd")
const WATCHDOG_SEC := 0.35
const MAX_BYTES := 32
var _exe := ""
var _pid := -1
var _out: FileAccess
var _err: FileAccess
var _answer := ""
var _generation := 0
var _seed := 0

func _init(host_test_executable := "") -> void:
	# Android ONLY executes the installed app's OS-resolved binary.
	_exe = Native.resolve("durak_foolfish") if OS.has_feature("android") else host_test_executable

func begin(ffen: String, ms: int) -> bool:
	cancel()
	if _exe.is_empty() or ffen.length() > 1024 or ms < 1 or ms > 50:
		return false
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return false
	_seed += 1
	var child := OS.execute_with_pipe(_exe, [ffen, str(ms), str(_seed)], false)
	if child.is_empty(): return false
	_pid = int(child.get("pid", -1))
	_out = child.get("stdio")
	_err = child.get("stderr")
	if _pid <= 0 or _out == null:
		cancel()
		return false
	tree.create_timer(WATCHDOG_SEC, true, false, true).timeout.connect(_expire.bind(_generation), CONNECT_ONE_SHOT)
	return true

func _expire(ticket: int) -> void:
	if ticket == _generation:
		_collect()
		_stop_child()

func _collect() -> void:
	if _pid <= 0 or OS.is_process_running(_pid): return
	if OS.get_process_exit_code(_pid) == 0:
		var n := _out.get_length()
		if n > 1 and n <= MAX_BYTES:
			var bytes := _out.get_buffer(n)
			if bytes.size() == n and bytes[n - 1] == 10:
				var line := bytes.slice(0, n - 1).get_string_from_ascii()
				if not "\n" in line and not "\r" in line: _answer = line
	_stop_child()

func poll_move() -> String:
	_collect()
	return _answer

func _stop_child() -> void:
	if _pid > 0 and OS.is_process_running(_pid): OS.kill(_pid)
	_pid = -1
	if _out != null: _out.close()
	if _err != null: _err.close()
	_out = null
	_err = null

func cancel() -> void:
	_generation += 1
	_stop_child()
	_answer = ""

func _notification(what: int) -> void:
	# RefCounted cannot dispatch script methods while being destroyed.
	if what == NOTIFICATION_PREDELETE and _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
