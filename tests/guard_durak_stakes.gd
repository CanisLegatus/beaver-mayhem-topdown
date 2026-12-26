extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")

const Table = preload("res://scripts/jobs/freecell_table.gd")
const Cards = preload("res://scripts/jobs/freecell.gd")
const Night = preload("res://scripts/jobs/guard_night.gd")
const Rules = preload("res://scripts/minigames/guard_durak_rules.gd")
const Stake = preload("res://scripts/minigames/guard_durak_stake.gd")
var wallet := 50
var checks := 0
var failures := 0

func _initialize() -> void: _run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func _wallet(delta: int) -> bool:
	if wallet + delta < 0: return false
	wallet += delta
	return true

func _tap(button: Button) -> void:
	for down: bool in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 5
		e.pressed = down
		e.position = button.get_global_rect().get_center()
		root.push_input(e, true)
		await process_frame

func _all_cards(rules) -> Array:
	var result: Array = rules.hands[0] + rules.hands[1] + rules.stock + rules.discarded
	for pair: Array in rules.table:
		for card: int in pair:
			if card >= 0: result.append(card)
	result.sort()
	return result

func _game(rules, economy) -> String:
	for _i: int in Stake.MAX_MOVES:
		var turn: int = rules.turn()
		if turn == Rules.NONE: break
		var moves: Array[Dictionary] = rules.legal(turn)
		if moves.is_empty():break
		var move: Dictionary = Rules.choose(moves, rules.hands[turn], rules.known[1 - turn], rules.discarded, rules.table, rules.trump(), rules.stock.size(), rules.hands[1 - turn].size(), rules.taking)
		if not rules.play(turn, move.kind, move.card, move.slot): break
		economy.committed(rules, turn, move)
	return rules.result

func _run() -> void:
	Input.emulate_mouse_from_touch = false
	root.size = Vector2i(960, 540)
	var shift := Cards.create(11)
	shift.night = Night.create(11)
	var t := Table.new()
	t.durak_wallet.assign([func():return wallet, _wallet])
	root.add_child(t)
	t.setup(shift, func(_cmd):pass, false)
	t.set_process(false)
	await process_frame
	_check(Context.focus(t,"dog"),"physical Zhuchka context")
	await _tap(t.head_look.primary)
	var p = t.durak_panel
	_check(p.visible and not p.has_live_deal() and p._actions.get_child_count() == 3, "real entry shows paid options only")
	_check(wallet == 50 and not shift.night.has(Stake.KEY), "simply opening the chooser holds nothing")
	if DisplayServer.get_name() != "headless":
		for i: int in 38: await process_frame
		await RenderingServer.frame_post_draw
		var capture := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("capture="): capture = a.trim_prefix("capture=")
		if not capture.is_empty():root.get_texture().get_image().save_png(capture.path_join("paid-picker.png"))
	await _tap(p._actions.get_child(1))
	_check(p.has_live_deal() and wallet == 40 and shift.night[Stake.KEY].amount == 10, "actual touch reserves $10 once")
	p._start_paid(5)
	_check(wallet == 40, "cannot buy a second deal while live")
	await create_timer(.62).timeout
	_check(Context.window(t),"actual window gesture")
	await create_timer(.65).timeout
	_check(Context.focus(t,"dog"),"same physical Zhuchka context on return")
	await _tap(t.head_look.primary)
	_check(p.visible and p.has_live_deal() and wallet == 40, "looking away and returning retains deal with no extra charge")
	p.close_game()
	t.queue_free()
	await process_frame
	var resumed := Stake.new()
	resumed.setup(bytes_to_var(var_to_bytes(shift.night)), func():return wallet, _wallet)
	_check(resumed.restore(Rules.new()) and wallet == 40, "saved live wager replays with no second charge")
	var seen := {}
	for seed_id: int in 250:
		var night := Night.create(seed_id)
		var sim := Rules.new()
		var e := Stake.new()
		wallet = 50
		e.setup(night, func():return wallet, _wallet)
		e.begin(10, seed_id)
		sim.begin(seed_id)
		var end := _game(sim, e)
		if end not in ["win", "loss", "draw"] or end in seen: continue
		seen[end] = true
		var expected: int = {"win": 60, "loss": 40, "draw": 50}[end]
		_check(wallet == expected, "%s settles correctly using real legal moves" % end)
		e.committed(sim, Rules.HUMAN, {"kind":"end", "card":-1, "slot":-1})
		var replay := Rules.new()
		_check(e.restore(replay) and replay.result == end and wallet == expected, "%s: replay and duplicate callback do not settle again" % end)
		if seen.size() == 3: break
	_check(seen.size() == 3, "all three results exercised")
	var broke := Stake.new()
	wallet = 4
	broke.setup(Night.create(0), func():return wallet, _wallet)
	_check(not broke.available(5) and not broke.begin(5, 0) and wallet == 4, "insufficient funds cannot begin a paid game")
	for seed_id: int in [0, 4, 12]:
		var n := Night.create(seed_id)
		var e := Stake.new()
		wallet = 20
		e.setup(n, func():return wallet, _wallet)
		e.begin(5, seed_id)
		var r := Rules.new()
		r.begin(seed_id)
		var size_before: int = r.hands[0].size()
		var all := _all_cards(r)
		_check(not e.on_return(r), "no mischief while watching")
		e.mark_away()
		n.seconds += 1.0
		_check(not e.on_return(r), "no mischief on short glance")
		e.mark_away()
		n.seconds += Stake.AWAY_SECONDS
		var landed := e.on_return(r)
		_check(landed and _all_cards(r) == all and all == range(36) and r.result == "live" and wallet == 15, "seed %d preserves 36 cards, live deal, no payout" % seed_id)
		_check(r.hands[0].size() == size_before - int(seed_id == 0) and r.discarded.size() == (0 if seed_id == 0 else (2 if seed_id == 12 else 1)), "seed %d real hand/dump changes" % seed_id)
		e.mark_away()
		n.seconds += 30.0
		_check(not e.on_return(r), "one attempt per deal")
		var replay := Rules.new()
		_check(e.restore(replay) and replay.hands == r.hands and replay.discarded == r.discarded and replay.legal(replay.turn()) == r.legal(r.turn()), "mischief replays and AI can play legal moves")
	print("Durak stake and card lifecycle: ", checks - failures, "/", checks)
	quit(1 if failures else 0)
