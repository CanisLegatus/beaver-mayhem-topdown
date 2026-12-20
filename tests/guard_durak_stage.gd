extends SceneTree

const Rules := preload("res://scripts/minigames/guard_durak_rules.gd")
const DurakPanel := preload("res://scripts/minigames/guard_durak_panel.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)

func _inventory(rules: RefCounted) -> bool:
	var all_cards: Array = rules.hands[0] + rules.hands[1] + rules.stock + rules.discarded
	for pair: Array in rules.table:
		all_cards.append(pair[0])
		if pair[1] >= 0:
			all_cards.append(pair[1])
	all_cards.sort()
	return all_cards == range(36)

func _build_basic() -> void:
	var r := Rules.new()
	r.begin(88)
	check(r.stock.size() == 24 and r.hands[0].size() == 6 and r.hands[1].size() == 6 and r.stock.front() == r.trump_card and _inventory(r), "real deal and bottom trump")
	var other := Rules.new()
	other.begin(88)
	check(other.stock == r.stock and other.hands == r.hands and other.attacker == r.attacker, "deterministic shuffle")
	check(r.legal(1 - r.attacker).is_empty() and not r.play(r.attacker, "end"), "out-of-turn and pass on empty table rejected")
	var own := r.hands[r.attacker].duplicate()
	var lead: int = own.front()
	check(r.play(r.attacker, "attack", lead) and r.turn() == r.defender, "lead passes decision to defender")
	var first_defender: int = r.defender
	var first_attacker: int = r.attacker
	check(r.play(r.defender, "take") and r.turn() == first_attacker and r.taking, "take lets attacker add additional matching ranks")
	for m in r.legal(r.attacker):
		if m.kind == "attack":
			check(Rules.rank_card(m.card) == Rules.rank_card(lead), "only matching rank on take")
	check(r.play(r.attacker, "end") and lead in r.hands[first_defender] and lead in r.known[first_defender] and r.attacker == first_attacker, "pickup transfers cards and retains attacking side")
	r.trump_card = 18
	check(r.beats(18, 8) and r.beats(8, 2) and not r.beats(8, 18) and not r.beats(17, 8) and not r.beats(18, 19), "trump and rank legality")

	# Same rank cards establish a bounded attack while taking.
	r.trump_card = 35
	r.stock.assign([35])
	r.hands = [[0, 9, 18, 27], [28, 29]]
	r.table.clear()
	r.attacker = 0
	r.defender = 1
	r._prepare_bout()
	check(r.limit == 2, "limit equals actual start-of-bout defending hand if under six")
	check(r.play(0, "attack", 0) and r.play(1, "take") and r.play(0, "attack", 9) and not r.play(0, "attack", 18), "throw-in cannot exceed capacity")
	check(r.play(0, "end") and 35 in r.hands[0] and 35 in r.known[0], "attacker draws first, final open trump becomes known")
	r.hands = [[0], [1]]
	r.stock.clear()
	r.table.clear()
	r.attacker = 0
	r.defender = 1
	r.taking = false
	r._prepare_bout()
	check(r.play(0, "attack", 0) and r.play(1, "defend", 1, 0) and r.play(0, "end") and r.result == "draw", "empty stock and both hands exhausted is a draw")

func _monte_carlo() -> void:
	var results := {"win": 0, "loss": 0, "draw": 0}
	for seed_id in range(650):
		var r := Rules.new()
		r.begin(seed_id)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_id + 2026
		var results_clean := true
		for i in range(600):
			if r.result != "live":
				break
			var player: int = r.turn()
			var legal: Array = r.legal(player)
			if legal.is_empty():
				results_clean = false
				break
			var m: Dictionary = r.dog_move() if player == Rules.DOG else legal[rng.randi_range(0, legal.size()-1)]
			if not r.play(player, m.kind, m.card, m.slot) or not _inventory(r):
				results_clean = false
				break
			for p in range(2):
				for card: int in r.known[p]:
					if card not in r.hands[p]:
						results_clean = false
		check(results_clean and r.result != "live", "seed %d terminal, legal turns and inventory conservation" % seed_id)
		if r.result != "live":
			results[r.result] += 1
	print("AI vs seeded random legal player: ", results)

func _touch(at: Vector2, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 7
	ev.position = at
	ev.pressed = down
	root.push_input(ev, true)

func _run() -> void:
	_build_basic()
	_monte_carlo()
	root.size = Vector2i(960, 540)
	var stage := Control.new()
	stage.position = Vector2(511, 51)
	stage.size = Vector2(433, 396)
	root.add_child(stage)
	var panel := DurakPanel.new()
	stage.add_child(panel)
	check(not panel.visible, "panel starts hidden")
	var human_seed := 1
	var probe := Rules.new()
	probe.begin(human_seed)
	while probe.attacker != Rules.HUMAN:
		human_seed += 1
		probe.begin(human_seed)
	panel.open_game(human_seed)
	await process_frame
	await process_frame
	check(panel.visible and panel.rules.turn() == Rules.HUMAN, "opens directly into seeded playable deal")
	var shell := panel.get_child(1).get_child(0) as Control
	check(shell.size.y <= 396.0 - 14 and shell.size.x <= 433.0 - 14, "fits guard viewport")
	var button := panel._cards.get_child(0) as Button
	check(button.size.x >= 44 and button.size.y >= 44 and not button.disabled, "legitimate card has readable mobile target")
	var emulation_before := Input.emulate_mouse_from_touch
	Input.emulate_mouse_from_touch = false
	var p := button.get_global_transform_with_canvas() * (button.size / 2.0)
	_touch(p, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 7
	drag.position = p + Vector2(30, 0)
	drag.relative = Vector2(30, 0)
	root.push_input(drag, true)
	_touch(p, false)
	await process_frame
	check(panel.rules.table.is_empty(), "drag that returns to the card does not activate it")
	_touch(p, true)
	_touch(p, false)
	await process_frame
	Input.emulate_mouse_from_touch = emulation_before
	check(panel.rules.table.size() == 1 and panel.rules.turn() == Rules.DOG, "real non-emulated touch starts attack")
	var before: Array = panel.rules.table.duplicate(true)
	panel.close_game()
	await create_timer(0.55).timeout
	check(not panel.visible and panel.rules.table == before, "hidden panel suspends dog decisions, preserves deal")
	panel.open_game()
	await create_timer(0.55).timeout
	check(panel.rules.table != before or panel.rules.taking or panel.rules.turn() == Rules.HUMAN, "reopen resumes AI")
	panel.set_shift_context("02:29", true)
	check("02:29" in panel._header.text and "Двор" in panel._header.text, "shift info is surfaced without panel restart")
	panel.rules.result = "draw"
	panel._refresh()
	check(panel._actions.get_child_count() == 1, "endgame has new deal")
	await process_frame
	await process_frame
	check(shell.size.y <= 396.0 - 14, "endgame action still fits reserved scene area: "+str(shell.size))
	var rematch := panel._actions.get_child(0) as Button
	var rematch_at := rematch.get_global_transform_with_canvas() * (rematch.size / 2.0)
	Input.emulate_mouse_from_touch = false
	_touch(rematch_at, true)
	_touch(rematch_at, false)
	Input.emulate_mouse_from_touch = emulation_before
	check(panel.rules.result == "live" and panel.rules.stock.size() == 24 and panel.rules.hands[0].size() == 6, "real new-deal control resets rules in place")
	if DisplayServer.get_name() != "headless":
		panel.close_game()
		panel._started = false
		panel.open_game(human_seed)
		await process_frame
		await RenderingServer.frame_post_draw
		var args := OS.get_cmdline_user_args()
		if not args.is_empty() and args[0].begins_with("capture="):
			check(root.get_texture().get_image().save_png(args[0].trim_prefix("capture=")) == OK, "native frame saved")
	print("Durak: %d/%d" % [checks-failures, checks])
	root.remove_child(stage)
	stage.free()
	quit(1 if failures else 0)
