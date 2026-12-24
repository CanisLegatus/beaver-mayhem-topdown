extends RefCounted
## Campaign wallet and replay live in the same save snapshot as the shift.
const Rules := preload("res://scripts/minigames/guard_durak_rules.gd")
const AMOUNTS := [5, 10, 20]
const KEY := "durak_stake"
const MAX_MOVES := 768
const AWAY_SECONDS := 7.0

var watch: Dictionary
var balance: Callable
var change: Callable

func setup(night: Dictionary, read: Callable, write: Callable) -> void:
	watch = night
	balance = read
	change = write

func available(amount: int) -> bool:
	return amount in AMOUNTS and not watch.get("finished", false) and int(balance.call()) >= amount

func begin(amount: int, seed: int) -> bool:
	var previous: Variant = watch.get(KEY)
	if previous is Dictionary and previous.get("verdict") == "live":
		return false
	if not available(amount) or not bool(change.call(-amount)):
		return false
	watch[KEY] = {"amount": amount, "seed": seed, "log": [], "verdict": "live", "away": -1.0, "checked": false}
	return true

func restore(rules) -> bool:
	var data: Variant = watch.get(KEY)
	if not data is Dictionary or data.get("amount") not in AMOUNTS or not data.get("seed") is int or not data.get("log") is Array or data.log.size() > MAX_MOVES:
		watch.erase(KEY)
		return false
	rules.begin(data.seed)
	var mischief := false
	for row in data.log:
		if row is Array and row.size() == 1 and row[0] == "mischief" and not mischief and _mischief(rules, data.seed):
			mischief = true
			continue
		if not row is Array or row.size() != 4 or not row[0] is int or not row[1] is String or not row[2] is int or not row[3] is int or not rules.play(row[0], row[1], row[2], row[3]):
			watch.erase(KEY)
			return false
	if data.log.size() == MAX_MOVES and rules.result == "live":
		rules.result = "draw"
	if data.get("verdict") != rules.result:
		watch.erase(KEY)
		return false
	return true

func committed(rules, player: int, move: Dictionary) -> void:
	var data: Dictionary = watch.get(KEY, {})
	if data.get("verdict") != "live":
		return
	data.log.append([player, str(move.kind), int(move.card), int(move.slot)])
	if data.log.size() >= MAX_MOVES and rules.result == "live":
		rules.result = "draw"
	if rules.result == "live":
		return
	data.verdict = rules.result
	var amount: int = data.amount
	var payout: int = amount * 2 if rules.result == "win" else amount if rules.result == "draw" else 0
	if payout > 0:
		change.call(payout)

func mark_away() -> void:
	var data: Dictionary = watch.get(KEY, {})
	if data.get("verdict") != "live":
		return
	if float(data.get("away", -1.0)) < 0.0:
		data.away = float(watch.seconds)

func on_return(rules) -> bool:
	var data: Dictionary = watch.get(KEY, {})
	var away: float = float(data.get("away", -1.0))
	if away < 0.0 or data.get("verdict") != "live":
		return false
	data.away = -1.0
	if data.get("checked", false) or float(watch.seconds) - away < AWAY_SECONDS or not rules.table.is_empty():
		return false
	data.checked = true
	if posmod(int(data.seed), 4) != 0 or data.log.size() >= MAX_MOVES - 1 or not _mischief(rules, data.seed):
		return false
	data.log.append(["mischief"])
	return true

func amount() -> int:
	var data: Dictionary = watch.get(KEY, {})
	return int(data.get("amount", 0))


static func _mischief(rules, seed: int) -> bool:
	# A between-bouts gag, never an action while an attack/defence is unresolved.
	if rules.result != "live" or not rules.table.is_empty() or rules.taking or rules.stock.size() < 2:
		return false
	var hand: Array = rules.hands[Rules.DOG]
	var player: Array = rules.hands[Rules.HUMAN]
	if posmod(seed, 8) == 0:
		if player.size() < 3:
			return false
		var candidate := -1
		var best := -1
		for card: int in player:
			if card in rules.known[Rules.HUMAN]:
				continue
			var value := Rules.rank_card(card) + (9 if Rules.suit(card) == rules.trump() else 0)
			if value > best:
				best = value
				candidate = card
		if candidate < 0:
			return false
		player.erase(candidate)
		hand.append(candidate)
	else:
		var drops := 0
		var target := 2 if posmod(seed, 16) == 12 else 1
		while hand.size() > 2 and drops < target:
			var weak := -1
			for card: int in hand:
				if card not in rules.known[Rules.DOG] and Rules.suit(card) != rules.trump() and (weak < 0 or Rules.rank_card(card) < Rules.rank_card(weak)):
					weak = card
			if weak < 0:
				break
			hand.erase(weak)
			rules.discarded.append(weak)
			drops += 1
		if drops == 0:
			return false
	rules.limit = mini(6, rules.hands[rules.defender].size())
	return true
