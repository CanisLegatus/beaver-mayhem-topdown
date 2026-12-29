extends RefCounted
const C=preload("res://scripts/cards/poker_durak/core.gd")

static func init(id:String,variant:String,seed_:int,o:Dictionary)->Dictionary:
	var n=clampi(int(o.get("players",3)),2,6)
	var s={"game":id,"variant":variant,"seed":seed_,"status":"playing","turn":0,"phase":"lead","n":n,"deck":C.deck(seed_,true),"hands":[],"discard":[],"att":[],"def":[],"attacker":0,"defender":1,"cap":6,"trump":0,"bottom":0,"passed":[],"out":[],"known":[],"profiles":[],"loser":-1,"bout":1}
	for i in range(n):
		s.hands.append([]);s.known.append([])
		var p=o.get("profiles",[]);s.profiles.append(str(p[i]) if i<p.size() else str(o.get("profile","calculating")))
	# Last stock card is the trump, even with six players and an empty talon.
	s.bottom=s.deck[0];s.trump=int(s.bottom)/13
	for j in range(6):
		for h in s.hands:h.append(s.deck.pop_back())
	var low=15
	for i in range(n):
		for v in s.hands[i]:
			var c=int(v)
			if c/13==s.trump and C.rank_(c)<low:low=C.rank_(c);s.attacker=i
	if s.deck.is_empty():s.known[n-1].append(s.bottom)
	s.defender=(int(s.attacker)+1)%n;s.original=s.attacker;s.turn=s.attacker
	return s

static func beats(c:int,a:int,t:int)->bool:
	return (c/13==a/13 and C.rank_(c)>C.rank_(a)) or (c/13==t and a/13!=t)

static func nxt(s:Dictionary,after:int)->int:
	for d in range(1,s.n+1):
		var i=(after+d)%int(s.n)
		if not s.out.has(i):return i
	return -1

static func _can_throw(s:Dictionary,c:int)->bool:
	if s.att.size()>=s.cap:return false
	if s.att.is_empty():return true
	for v in s.att+s.def:
		if int(v)>=0 and C.rank_(int(v))==C.rank_(c):return true
	return false

static func legal(s:Dictionary,i:int)->Array:
	var a=[]
	if s.status!="playing" or s.turn!=i:return a
	if s.phase=="defend":
		for k in range(s.att.size()):
			if s.def[k]>=0:continue
			for c in s.hands[i]:
				if beats(int(c),int(s.att[k]),int(s.trump)):
					var ac=C.action("defend","Побить "+C.name_(int(s.att[k]))+" картой "+C.name_(int(c)),int(c),"hand"+str(i),"pair"+str(k));ac.slot=k;a.append(ac)
		a.append(C.action("take","Беру"))
		if s.game=="transfer_durak" and s.def.all(func(v):return v<0):
			var dest=nxt(s,i)
			if dest>=0 and dest!=i and s.att.size()+1<=mini(6,s.hands[dest].size()):
				for c in s.hands[i]:
					if s.att.all(func(v):return C.rank_(int(v))==C.rank_(int(c))):
						a.append(C.action("transfer","Перевести "+C.name_(int(c)),int(c),"hand"+str(i),"pair"+str(s.att.size())))
	else:
		for c in s.hands[i]:
			if _can_throw(s,int(c)):
				a.append(C.action("attack","Атаковать "+C.name_(int(c)),int(c),"hand"+str(i),"pair"+str(s.att.size())))
		if not s.att.is_empty():a.append(C.action("pass","Бито / больше не подкидываю" if s.phase!="take" else "Не подкидывать"))
	# Simultaneous same-rank leads/transfers matter: the receiver must have room for the whole attack.
	if s.phase=="lead" or (s.phase=="defend" and s.game=="transfer_durak" and s.def.all(func(v):return v<0)):
		var leading=s.phase=="lead"
		var limit=int(s.cap) if leading else mini(6,s.hands[nxt(s,i)].size())-s.att.size()
		for rank_ in range(6,15):
			if not leading and C.rank_(int(s.att[0]))!=rank_:continue
			var group=s.hands[i].filter(func(v):return C.rank_(int(v))==rank_)
			if group.size()<2:continue
			for mask in range(1,1<<group.size()):
				var cards=[];var names=[]
				for j in range(group.size()):
					if mask & (1<<j):cards.append(group[j]);names.append(C.name_(int(group[j])))
				if cards.size()<2 or cards.size()>limit:continue
				var ac=C.action("attack" if leading else "transfer",("Атаковать: " if leading else "Перевести: ")+", ".join(names),int(cards[0]),"hand"+str(i),"pair"+str(s.att.size()))
				ac.id+=":"+str(cards);ac.cards=cards;ac.count=cards.size();a.append(ac)
	return a

static func _finish_bout(s:Dictionary,take_:bool)->void:
	var dst=s.hands[s.defender] if take_ else s.discard
	for k in range(s.att.size()):
		dst.append(s.att[k])
		if s.def[k]>=0:dst.append(s.def[k])
	if take_:
		for v in s.att+s.def:
			if v>=0 and not s.known[s.defender].has(v):s.known[s.defender].append(v)
	var old=int(s.defender)
	for d in range(s.n):
		var i=(int(s.original)+d)%int(s.n)
		if i!=old and not s.out.has(i):
			while s.hands[i].size()<6 and not s.deck.is_empty():_draw_one(s,i)
	while s.hands[old].size()<6 and not s.deck.is_empty():_draw_one(s,old)
	s.att=[];s.def=[];s.passed=[]
	for i in range(s.n):
		if s.hands[i].is_empty() and not s.out.has(i):s.out.append(i)
	if s.n-s.out.size()<=1:
		s.status="finished";s.turn=-1;s.phase="settled";s.loser=nxt(s,old);s.winning_seats=s.out.duplicate() if s.loser>=0 else [];return
	s.attacker=nxt(s,old) if take_ or s.out.has(old) else old
	s.original=s.attacker;s.defender=nxt(s,int(s.attacker));s.cap=mini(6,s.hands[s.defender].size());s.phase="lead";s.turn=s.attacker;s.bout+=1

static func _draw_one(s:Dictionary,i:int)->void:
	var c=int(s.deck.pop_back());s.hands[i].append(c)
	if s.deck.is_empty():s.known[i].append(c)

static func _offer(s:Dictionary,start:int,take_:bool)->void:
	if s.att.size()<s.cap:
		for d in range(s.n):
			var i=(start+d)%int(s.n)
			if i==s.defender or s.out.has(i) or s.passed.has(i):continue
			if s.hands[i].any(func(c):return _can_throw(s,int(c))):
				s.phase="take" if take_ else "offer";s.turn=i;return
	_finish_bout(s,take_)

static func step(orig:Dictionary,req:Dictionary)->Dictionary:
	var i=int(orig.turn);var m={}
	for k in legal(orig,i):
		if k.id==req.get("id","") and req.get("type",k.type)==k.type:m=k;break
	if m.is_empty():return C.act_bad(orig)
	var s=orig.duplicate(true);var c=int(m.card)
	match m.type:
		"attack","transfer":
			var taking=s.phase=="take"
			for card in m.get("cards",[c]):s.hands[i].erase(card);s.known[i].erase(card);s.att.append(card);s.def.append(-1)
			if m.type=="transfer":
				s.attacker=i;s.defender=nxt(s,i);s.cap=mini(6,s.hands[s.defender].size())
			s.passed=[]
			if taking:_offer(s,int(s.attacker),true)
			else:s.phase="defend";s.turn=s.defender
		"defend":
			s.hands[i].erase(c);s.known[i].erase(c);s.def[m.slot]=c;s.passed=[]
			if not s.def.has(-1):_offer(s,int(s.attacker),false)
		"take":s.passed=[];_offer(s,int(s.attacker),true)
		"pass":
			s.passed.append(i);_offer(s,(i+1)%int(s.n),s.phase=="take")
	return C.act_ok(s)

static func view_(s:Dictionary,i:int)->Dictionary:
	var zones=[]
	for j in range(s.n):
		var z=C.zone("hand"+str(j),"Место "+str(j+1),s.hands[j] if j==i else C.hidden(s.hands[j].size()))
		z.seat=j;zones.append(z)
	for k in range(s.att.size()):
		var pair=[s.att[k]]
		if s.def[k]>=0:pair.append(s.def[k])
		zones.append(C.zone("pair"+str(k),"Атака "+str(k+1),pair,"row"))
	if s.deck.size()>0:zones.append(C.zone("trump","Козырь",[int(s.bottom)],"pile"))
	var e={"seat":i,"n":s.n,"trump":s.trump,"stock":s.deck.size(),"att":s.att.duplicate(),"def":s.def.duplicate(),"discard":s.discard.duplicate(),"known":s.known.duplicate(true),"profile":s.profiles[i],"attacker":s.attacker,"defender":s.defender,"phase":s.phase,"cap":s.cap,"out":s.out.duplicate(),"loser":s.loser}
	var msg="Ничья" if s.loser<0 else "Дурак: место "+str(int(s.loser)+1)
	return {"game":s.game,"variant":s.variant,"status":s.status,"turn":s.turn,"zones":zones,"actions":legal(s,i),"seat":i,"score":{"cards_left":s.hands[i].size(),"places":s.out.duplicate()},"extra":e,"message":msg if s.status=="finished" else "Ход: место "+str(int(s.turn)+1)}

static func valid(s:Dictionary)->bool:
	if not s.has("hands") or s.att.size()!=s.def.size() or s.att.size()>int(s.cap):return false
	if not C.full_deck(s.hands+[s.deck,s.discard,s.att,s.def.filter(func(v):return v>=0)],true):return false
	for k in range(s.att.size()):
		if s.def[k]>=0 and not beats(int(s.def[k]),int(s.att[k]),int(s.trump)):return false
	return s.status=="finished" or not legal(s,int(s.turn)).is_empty()
