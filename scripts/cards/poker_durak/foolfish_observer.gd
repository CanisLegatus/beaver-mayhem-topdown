extends RefCounted
## Pure, optional adapter to the existing native/process UFI protocol. Uses only
## a public seat view; no rules state, RNG seed, stock order or other hands.
const C=preload("res://scripts/cards/poker_durak/core.gd")
const SUITS="shcd"
const RANKS="6789TJQKA"
static func card(c:int)->String:return str(RANKS[C.rank_(c)-6])+str(SUITS[c/13])
static func cards(list:Array)->String:
	var txt=PackedStringArray()
	for c in list:txt.append(card(int(c)))
	return "-" if txt.is_empty() else ",".join(txt)

static func position(o:Dictionary)->String:
	if o.get("game","")!="durak" or o.extra.n!=2 or int(o.turn)!=int(o.extra.seat):return ""
	var e:Dictionary=o.extra;var seat=int(e.seat);var table=PackedStringArray()
	for k in range(e.att.size()):table.append(card(int(e.att[k]))+"-"+(card(int(e.def[k])) if e.def[k]>=0 else ""))
	var seen:Array=e.known[1-seat];var face=str(SUITS[int(e.trump)])
	for z in o.zones:
		if z.id=="trump":face=card(int(z.cards[0]))
	return "hand:%s table:%s discard:%s opp:%d%s deck:%d trump:%s me:%s turn:me variant:podkidnoy limit:%d%s"%[cards(o.zones[seat].cards),"-" if table.is_empty() else ",".join(table),cards(e.discard),o.zones[1-seat].cards.size(),"" if seen.is_empty() else "+known:"+cards(seen),e.stock,face,"attack" if seat==int(e.attacker) else "defend",e.cap," taking" if e.phase=="take" else ""]

static func match_legal(o:Dictionary,reply:String)->Dictionary:
	if position(o).is_empty():return {}
	for a in o.actions:
		if int(a.get("count",1))>1:continue
		var token=""
		match a.type:
			"attack":token="attack "+card(int(a.card))
			"defend":token="cover "+card(int(o.extra.att[int(a.slot)]))+">"+card(int(a.card))
			"pass":token="pass"
			"take":token="take"
		if token!="" and token==reply:return a.duplicate(true)
	return {}
