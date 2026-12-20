extends SceneTree
const Rules := preload("res://scripts/minigames/guard_durak_rules.gd")
const Adapter := preload("res://scripts/minigames/guard_foolfish.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var r := Rules.new()
	var a := Adapter.new()
	if a._bridge == null:
		printerr("Native FoolFish did not load")
		quit(1)
		return
	var accepted := 0
	var rejected := 0
	for seed in range(32):
		r.begin(seed + 5000)
		r.attacker = Rules.DOG
		r.defender = Rules.HUMAN
		if not a.start(r):
			rejected += 1
			continue
		await create_timer(0.13).timeout
		var m:=a.finish(r)
		if m.is_empty():
			rejected += 1
		elif not r.play(Rules.DOG,m.kind,m.card,m.slot):
			printerr("Invalid native move")
			quit(1)
			return
		else:
			accepted += 1
	print("FoolFish native actual search: ",accepted,", fallbacks ",rejected)
	quit(0 if accepted >= 28 else 1)
