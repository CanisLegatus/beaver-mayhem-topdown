extends RefCounted
## Rules remain authoritative; an optional engine only recommends a move.
const Rules := preload("res://scripts/minigames/guard_durak_rules.gd")
const MobileProcess := preload("res://scripts/minigames/guard_foolfish_process.gd")
const SUITS := "cdhs"
const RANKS := "6789TJQKA"
const THINK_MS := 30
var _bridge: Object

func _init() -> void:
	if OS.has_feature("android"): return
	if ClassDB.class_exists(&"BeaverFoolfish") and ClassDB.can_instantiate(&"BeaverFoolfish"):
		_bridge = ClassDB.instantiate(&"BeaverFoolfish")

func start(rules: RefCounted) -> bool:
	if rules.turn() != Rules.DOG or rules.legal(Rules.DOG).size() < 2:
		return false
	if OS.has_feature("android") and _bridge == null:
		_bridge = MobileProcess.new()
	if not is_instance_valid(_bridge):
		return false
	return bool(_bridge.call(&"begin", position(rules), THINK_MS))

func finish(rules: RefCounted) -> Dictionary:
	if not is_instance_valid(_bridge):
		return {}
	var response := str(_bridge.call(&"poll_move"))
	cancel()
	return match_legal(rules, response)

func cancel() -> void:
	if is_instance_valid(_bridge):
		_bridge.call(&"cancel")

static func card_text(card: int) -> String:
	return RANKS[Rules.rank_card(card)] + SUITS[Rules.suit(card)]

static func cards_text(cards: Array) -> String:
	var out := PackedStringArray()
	for card: int in cards:
		out.append(card_text(card))
	return "-" if out.is_empty() else ",".join(out)

static func position(rules: RefCounted) -> String:
	var table := PackedStringArray()
	for row: Array in rules.table:
		table.append(card_text(row[0]) + "-" + (card_text(row[1]) if row[1] >= 0 else ""))
	var seen: Array = rules.known[Rules.HUMAN]
	var stock_count: int = rules.stock.size()
	return "hand:%s table:%s discard:%s opp:%d%s deck:%d trump:%s me:%s turn:me variant:podkidnoy limit:%d%s" % [
		cards_text(rules.hands[Rules.DOG]), "-" if table.is_empty() else ",".join(table), cards_text(rules.discarded),
		rules.hands[Rules.HUMAN].size(), "" if seen.is_empty() else "+known:" + cards_text(seen),
		stock_count, card_text(rules.trump_card) if stock_count > 0 else SUITS[rules.trump()],
		"attack" if rules.attacker == Rules.DOG else "defend", rules.limit, " taking" if rules.taking else "",
	]

static func match_legal(rules: RefCounted, result: String) -> Dictionary:
	if result.is_empty():
		return {}
	for move: Dictionary in rules.legal(Rules.DOG):
		match move.kind:
			"attack":
				if result == "attack " + card_text(move.card):
					return move
			"defend":
				if result == "cover " + card_text(rules.table[move.slot][0]) + ">" + card_text(move.card):
					return move
			"end":
				if result == "pass": return move
			"take":
				if result == "take": return move
	return {}
