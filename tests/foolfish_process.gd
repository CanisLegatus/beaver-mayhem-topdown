extends SceneTree
const Bridge := preload("res://scripts/minigames/guard_foolfish_process.gd")
const Adapter := preload("res://scripts/minigames/guard_foolfish.gd")
const Rules := preload("res://scripts/minigames/guard_durak_rules.gd")
const DurakPanel := preload("res://scripts/minigames/guard_durak_panel.gd")
var failures := 0
var checks := 0
func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL: ", label)
		failures += 1

func _run() -> void:
	var probe := ProjectSettings.globalize_path("res://tests/fixtures/foolfish-process-probe.sh")
	var bridge := Bridge.new(probe)
	var r := Rules.new()
	r.begin(88)
	r.attacker = Rules.DOG
	r.defender = Rules.HUMAN
	var pos := Adapter.position(r)
	OS.unset_environment("BEAVER_FOOLFISH_FAULT")
	check(Bridge.new("").begin(pos, 30) == false, "absent engine declines without crashing")
	for fault in ["", "crash", "hang", "malformed", "oversized", "trailing", ""]:
		OS.set_environment("BEAVER_FOOLFISH_FAULT", fault)
		check(bridge.begin(pos, 30), "child launched: " + fault)
		var pid := bridge._pid
		await create_timer(0.52).timeout
		var m := Adapter.match_legal(r, bridge.poll_move())
		check(m.is_empty() == (fault != ""), "only valid legal recommendations accepted: " + fault)
		check(not FileAccess.file_exists("/proc/%d/stat" % pid), "child reaped or killed: " + fault)
		bridge.cancel()
	OS.set_environment("BEAVER_FOOLFISH_FAULT", "hang")
	check(bridge.begin(pos, 30), "inflight search")
	var old_pid := bridge._pid
	bridge.cancel()
	OS.unset_environment("BEAVER_FOOLFISH_FAULT")
	check(bridge.begin(pos, 30), "immediate restart")
	await create_timer(0.52).timeout
	check(not FileAccess.file_exists("/proc/%d/stat" % old_pid) and not Adapter.match_legal(r, bridge.poll_move()).is_empty(), "old search cannot cancel/reply for new hand")
	bridge.cancel()

	OS.set_environment("BEAVER_FOOLFISH_FAULT", "crash")
	var panel := DurakPanel.new()
	root.add_child(panel)
	panel._foolfish._bridge = bridge
	panel.open_game(88)
	panel.close_game()
	panel.rules.attacker = Rules.DOG
	panel.rules.defender = Rules.HUMAN
	var expected := panel.rules.dog_move()
	var hand: Array = panel.rules.hands[Rules.DOG].duplicate()
	panel.open_game()
	await create_timer(0.65).timeout
	check(panel.rules.table.size() == 1 and panel.rules.table[0][0] == expected.card and panel.rules.hands[Rules.DOG].size() == hand.size()-1, "process crash leaves same hand and fallback makes legal play")
	panel.close_game()
	panel.queue_free()
	OS.unset_environment("BEAVER_FOOLFISH_FAULT")

	var native := OS.get_environment("BEAVER_TEST_FOOLFISH_WORKER")
	if native.is_empty():
		print("FoolFish actual worker: NOT RUN (no executable supplied)")
	else:
		var real := Bridge.new(native)
		var n := 0
		for i in range(12):
			r.begin(5000 + i)
			r.attacker = Rules.DOG
			r.defender = Rules.HUMAN
			if not real.begin(Adapter.position(r), 30): continue
			await create_timer(0.5).timeout
			if not Adapter.match_legal(r, real.poll_move()).is_empty(): n += 1
			real.cancel()
		check(n >= 10, "actual worker timely legal opening choices")
		print("FoolFish actual worker: ", n, "/12")
	print("FoolFish process: ", checks - failures, "/", checks)
	quit(failures)
