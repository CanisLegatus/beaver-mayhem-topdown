extends RefCounted
## Two-player podkidnoy Durak. Cards are suit * 9 + rank (6 through ace).
## Live play is independent of the guard shift; the rules never touch its clock.

const SUITS := ["♣", "♦", "♥", "♠"]
const RANKS := ["6", "7", "8", "9", "10", "В", "Д", "К", "Т"]
const HUMAN := 0
const DOG := 1
const NONE := -1

var hands: Array[Array] = [[], []]
var known: Array[Array] = [[], []] # Still-held cards seen taken or drawn face-up.
var stock: Array[int] = []
var discarded: Array[int] = []
var table: Array[Array] = []
var trump_card := NONE
var attacker := HUMAN
var defender := DOG
var taking := false
var limit := 6
var result := "live"
var last := ""

func begin(seed_value: int) -> void:
	hands = [[], []]
	known = [[], []]
	stock.clear()
	discarded.clear()
	table.clear()
	result = "live"
	last = ""
	for card in range(36):
		stock.append(card)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(35, 0, -1):
		var j := rng.randi_range(0, i)
		var temp := stock[i]
		stock[i] = stock[j]
		stock[j] = temp
	trump_card = stock[0]
	# Deal one card at a time; the bottom trump remains face up under the stock.
	for i in range(12):
		hands[i % 2].append(stock.pop_back())
	attacker = HUMAN # Dealer is Жучка; nondealer opens if neither holds a trump.
	var lowest := 9
	for p in range(2):
		for card: int in hands[p]:
			if suit(card) == trump() and rank_card(card) < lowest:
				lowest = rank_card(card)
				attacker = p
	if lowest < 9:
		known[attacker].append(trump() * 9 + lowest)
	defender = 1 - attacker
	_prepare_bout()

static func suit(card: int) -> int:
	@warning_ignore("integer_division")
	return card / 9

static func rank_card(card: int) -> int:
	return card % 9

static func name_card(card: int) -> String:
	return RANKS[rank_card(card)] + SUITS[suit(card)] if card >= 0 else "—"

func trump() -> int:
	return suit(trump_card)

func beats(cover: int, attack: int) -> bool:
	return (suit(cover) == suit(attack) and rank_card(cover) > rank_card(attack)) or (suit(cover) == trump() and suit(attack) != trump())

func uncovered() -> Array[int]:
	var out: Array[int] = []
	for i in range(table.size()):
		if table[i][1] == NONE:
			out.append(i)
	return out

func turn() -> int:
	if result != "live":
		return NONE
	if taking or uncovered().is_empty():
		return attacker
	return defender

func legal(player: int) -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	if player != turn() or player not in [HUMAN, DOG]:
		return moves
	if player == attacker:
		if table.size() < limit:
			var ranks := {}
			for pair in table:
				ranks[rank_card(pair[0])] = true
				if pair[1] != NONE:
					ranks[rank_card(pair[1])] = true
			for c: int in hands[player]:
				if table.is_empty() or ranks.has(rank_card(c)):
					moves.append({"kind": "attack", "card": c, "slot": NONE})
		if not table.is_empty():
			moves.append({"kind": "end", "card": NONE, "slot": NONE})
	else:
		for i in uncovered():
			for c: int in hands[player]:
				if beats(c, table[i][0]):
					moves.append({"kind": "defend", "card": c, "slot": i})
		moves.append({"kind": "take", "card": NONE, "slot": NONE})
	return moves

func play(player: int, kind: String, card := NONE, slot := NONE) -> bool:
	var move := {"kind": kind, "card": card, "slot": slot}
	if move not in legal(player):
		return false
	var who := "Ты" if player == HUMAN else "Жучка"
	match kind:
		"attack", "defend":
			hands[player].erase(card)
			known[player].erase(card)
			if kind == "attack":
				table.append([card, NONE])
				last = "%s: %s на стол." % [who, name_card(card)]
			else:
				table[slot][1] = card
				last = "%s: %s бьёт %s." % [who, name_card(card), name_card(table[slot][0])]
		"take":
			taking = true
			last = "%s забирает. Ещё можно подкинуть." % who
		"end":
			_finish_bout()
	return true

func _prepare_bout() -> void:
	taking = false
	limit = mini(6, hands[defender].size())

func _finish_bout() -> void:
	for pair in table:
		for card: int in pair:
			if card == NONE:
				continue
			if taking:
				hands[defender].append(card)
				known[defender].append(card)
			else:
				discarded.append(card)
	table.clear()
	# Original attacker draws first; only the bottom trump is publicly revealed.
	for p in [attacker, defender]:
		while hands[p].size() < 6 and not stock.is_empty():
			var card: int = stock.pop_back()
			hands[p].append(card)
			if stock.is_empty():
				known[p].append(card)
	if not taking:
		var old := attacker
		attacker = defender
		defender = old
		last = "Бито. Ход переходит."
	else:
		last = "Карты забраны. Атакующий ходит снова."
	_prepare_bout()
	if stock.is_empty():
		if hands[HUMAN].is_empty() and hands[DOG].is_empty():
			result = "draw"
		elif hands[HUMAN].is_empty():
			result = "win"
		elif hands[DOG].is_empty():
			result = "loss"

func dog_move() -> Dictionary:
	return choose(legal(DOG), hands[DOG], known[HUMAN], discarded, table, trump(), stock.size(), hands[HUMAN].size(), taking)

static func choose(moves: Array[Dictionary], own: Array, revealed_foe: Array, burned: Array, field: Array, trump_suit: int, stock_count: int, foe_count: int, in_pickup: bool) -> Dictionary:
	## Public-observation heuristic: no access to the opponent's hidden hand or stock order.
	var best: Dictionary = {}
	var best_score := -INF
	var non_trump := 0
	for c: int in own:
		if suit(c) != trump_suit:
			non_trump += 1
	for m in moves:
		var c: int = m.card
		var score := 0.0
		match m.kind:
			"end":
				score = -4.0 if in_pickup else -1.5
			"take":
				score = -9.0 - 4.0 * float(field.size() - 1) - (15.0 if stock_count == 0 else 0.0)
			"attack", "defend":
				var is_trump := suit(c) == trump_suit
				var cost := rank_card(c) * 0.7 + (9.5 if is_trump else 0.0)
				var rank_matches := 0
				for o: int in own:
					if c != o and rank_card(o) == rank_card(c):
						rank_matches += 1
				if m.kind == "defend":
					score = 10.0 - cost - rank_matches * 1.4
				else:
					var known_covers := 0
					var possible_covers := 0
					for d in range(36):
						if d == c or d in own or d in burned:
							continue
						var on_table := false
						for pair in field:
							if d in pair:
								on_table = true
								break
						if on_table:
							continue
						if (suit(d) == suit(c) and rank_card(d) > rank_card(c)) or (suit(d) == trump_suit and not is_trump):
							possible_covers += 1
							if d in revealed_foe:
								known_covers += 1
					var pressure := maxf(0.0, 7.0 - possible_covers * 0.8) - known_covers * 2.5
					score = 7.5 - cost + rank_matches * 2.3 + pressure
					if in_pickup and is_trump and non_trump > 0 and stock_count > 0:
						score -= 7.0
					if stock_count == 0 and foe_count <= 3:
						score += pressure + 4.0
				if own.size() == 1 and stock_count == 0:
					score += 100.0
		if score > best_score or (score == best_score and not best.is_empty() and c < best.card):
			best_score = score
			best = m
	return best
