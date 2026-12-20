extends SceneTree
const Rules := preload("res://scripts/minigames/guard_durak_rules.gd")
const Adapter := preload("res://scripts/minigames/guard_foolfish.gd")
const DurakPanel := preload("res://scripts/minigames/guard_durak_panel.gd")
var failures := 0
var checks := 0
class FakeBridge extends RefCounted:
	var result := ""
	var starts := 0
	var cancels := 0
	func begin(_ffen: String, _time: int) -> bool:
		starts += 1
		return true
	func poll_move() -> String:
		return result
	func cancel() -> void:
		cancels += 1
func _initialize() -> void:
	_run.call_deferred()
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ",label)
func _run() -> void:
	var r := Rules.new()
	r.begin(88)
	r.attacker = Rules.DOG
	r.defender = Rules.HUMAN
	var pos := Adapter.position(r)
	r.hands[Rules.HUMAN][0] = (r.hands[Rules.HUMAN][0] + 1) % 36
	r.stock.reverse()
	check(pos == Adapter.position(r), "hidden cards and stock order excluded")
	check(Adapter.match_legal(r, "transfer 6c").is_empty(), "wrong variant cannot move")
	var panel := DurakPanel.new()
	root.add_child(panel)
	var bridge := FakeBridge.new()
	panel._foolfish._bridge = bridge
	panel.open_game(88)
	panel.rules.attacker = Rules.DOG
	panel.rules.defender = Rules.HUMAN
	panel.rules.table.clear()
	panel._refresh()
	# Refresh may have been scheduled during open. Wait for old ticket to
	# expire, then start a clean turn for the exact response case.
	panel.close_game()
	panel.open_game()
	var hand: Array = panel.rules.hands[Rules.DOG].duplicate()
	var preferred: int = hand.back()
	if preferred == panel.rules.dog_move().card:
		preferred = hand.front()
	bridge.result = "attack " + Adapter.card_text(preferred)
	await create_timer(0.62).timeout
	check(panel.rules.table.size() == 1 and panel.rules.table[0][0] == preferred, "engine legal move reaches game panel")
	check(bridge.starts > 0, "search launched")
	panel.close_game()
	panel.rules.table.clear()
	panel.rules.attacker = Rules.DOG
	panel.rules.defender = Rules.HUMAN
	var fallback := panel.rules.dog_move()
	bridge.result = "invalid"
	panel.open_game()
	await create_timer(0.62).timeout
	check(panel.rules.table.size() == 1 and panel.rules.table[0][0] == fallback.card, "invalid engine move falls back")
	panel.close_game()
	panel.rules.table.clear()
	panel.rules.attacker = Rules.DOG
	panel.rules.defender = Rules.HUMAN
	var count := bridge.cancels
	panel.open_game()
	await create_timer(0.1).timeout
	panel.close_game()
	await create_timer(0.52).timeout
	check(panel.rules.table.is_empty() and bridge.cancels > count, "hiding cancels and stale move cannot commit")
	print("FoolFish adapter: ", checks - failures, "/", checks)
	quit(failures)
