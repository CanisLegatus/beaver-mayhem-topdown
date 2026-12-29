extends RefCounted
## Pure rules for clockwise N,E,S,W. turn is the DECISION MAKER, player is the physical hand.
const Deck = preload("res://scripts/cards/shared/deck.gd")
const AI = preload("res://scripts/cards/bridge/opponent.gd")
const SUITS = ["♠","♥","♣","♦","БК"]
const STRAINS = [2,3,1,0,4]
const SEATS = ["Север","Восток","Юг","Запад"]
const RANKS = ["Т","2","3","4","5","6","7","8","9","10","В","Д","К"]

static func games()->Array:
	return [
		{"id":"whist","title":"Вист","variants":[{"id":"classic","title":"Короткий вист до пяти"}],"players":4,"deck_sizes":[52],"description":"Две пары, открытый козырь и тринадцать взяток.","difficulty":3,"minutes":12,"luck":3},
		{"id":"bridge","title":"Контрактный бридж","variants":[{"id":"rubber","title":"Роббер"}],"players":4,"deck_sizes":[52],"description":"Торговля, открытый стол и запись роббера.","difficulty":5,"minutes":35,"luck":2}]

static func new_game(id:String, variant:String, seed:int, _options:Dictionary={})->Dictionary:
	if not id in ["whist","bridge"]: return {}
	var expected := "classic" if id=="whist" else "rubber"
	if variant not in ["",expected]: return {}
	var s := {"version":1,"game":id,"variant":expected,"seed":seed,"status":"playing","deal":0,"dealer":3,"turn":0,"score":{"points":[0,0],"games":[0,0],"line":[0,0],"log":[]},"message":""}
	_deal(s)
	return s

static func _deal(s:Dictionary)->void:
	s.deal=int(s.deal)+1
	s.dealer=(int(s.dealer)+1)%4
	s.hands=[[],[],[],[]]
	var deck:=Deck.shuffled(52,int(s.seed) ^ (int(s.deal)*2654435761))
	for i in range(52): s.hands[(int(s.dealer)+1+i)%4].append(deck[i])
	for h in s.hands: h.sort()
	s.history=[]
	s.trick=[]
	s.calls=[]
	s.tricks=[0,0]
	s.bid=-1
	s.factor=1
	s.passes=0
	s.bidder=-1
	s.declarer=-1
	s.dummy=-1
	s.exposed=false
	s.trump=-1
	s.up=-1
	s.honor=[0,0]
	if s.game=="whist":
		s.phase="play"
		s.up=deck.back()
		s.trump=int(s.up)/13
		s.player=(int(s.dealer)+1)%4
		s.message="Козырь: "+SUITS[int(s.trump)]
	else:
		s.phase="auction"
		s.player=s.dealer
		s.message="Торги. Обязательство начинается с семи взяток."
	s.turn=s.player

static func _action(id:String,label:String)->Dictionary:
	return {"id":id,"type":id,"label":label}

static func _bid_text(b:int)->String:
	return str(b/5+1)+SUITS[STRAINS[b%5]]

static func _value(c:int)->int:
	return 14 if c%13==0 else c%13+1

static func legal_actions(s:Dictionary,seat:int=0)->Array:
	var a:=[]
	if s.get("status","")!="playing" or seat!=int(s.turn): return a
	if s.phase=="between": return [_action("next","Следующая сдача")]
	if s.phase=="auction":
		a.append(_action("pass","Пас"))
		if int(s.bid)>=0:
			if int(s.factor)==1 and (int(s.bidder)+seat)%2==1: a.append(_action("double","Контра"))
			if int(s.factor)==2 and (int(s.bidder)+seat)%2==0: a.append(_action("redouble","Реконтра"))
		for i in range(int(s.bid)+1,35):
			var b:=_action("bid:"+str(i),_bid_text(i))
			b.type="bid"
			b.bid=i
			a.append(b)
	else:
		var hand:Array=s.hands[int(s.player)]
		var lead:=-1 if s.trick.is_empty() else int(s.trick[0].card)/13
		var required:=false
		for c in hand:
			if int(c)/13==lead: required=true
		for c in hand:
			if required and int(c)/13!=lead: continue
			var x:=_action("play:"+str(int(c)),RANKS[int(c)%13]+SUITS[int(c)/13])
			x.merge({"from":"hand"+str(int(s.player)),"to":"trick","card":int(c),"count":1})
			x.type="play"
			a.append(x)
	return a

static func apply_action(state:Dictionary,action:Dictionary)->Dictionary:
	var chosen:Dictionary={}
	for a in legal_actions(state,int(state.turn)):
		if action.get("id","")==a.id:
			var mismatch:=false
			for k in ["type","card","from","to","count","bid"]:
				if action.has(k) and action[k]!=a.get(k): mismatch=true
			if not mismatch: chosen=a
			break
	if chosen.is_empty(): return {"ok":false,"state":state,"error":"Недопустимый ход"}
	var s:Dictionary=_normalize(state) if typeof(state.seed)==TYPE_FLOAT else state.duplicate(true)
	var seat:=int(s.turn)
	match chosen.type:
		"next": _deal(s)
		"pass","double","redouble","bid":
			var call:Dictionary=chosen.duplicate()
			call.seat=seat
			s.calls.append(call)
			match chosen.type:
				"pass": s.passes=int(s.passes)+1
				"bid":
					s.bid=chosen.bid
					s.bidder=seat
					s.factor=1
					s.passes=0
				_:
					s.factor=int(s.factor)*2
					s.passes=0
			s.player=(seat+1)%4
			s.turn=s.player
			s.message=SEATS[seat]+": "+str(chosen.label)
			if int(s.bid)<0 and int(s.passes)==4: _end_board(s,true)
			elif int(s.bid)>=0 and int(s.passes)==3: _start_play(s)
		"play":
			var p:=int(s.player)
			s.hands[p].erase(chosen.card)
			s.trick.append({"seat":p,"card":chosen.card})
			s.exposed=s.game=="bridge"
			s.player=(p+1)%4
			if s.trick.size()==4:
				s.player=winner(s.trick,int(s.trump))
				s.tricks[int(s.player)%2]+=1
				s.history.append({"cards":s.trick,"winner":s.player})
				s.trick=[]
				s.message="Взятку берёт "+SEATS[int(s.player)]
			if s.history.size()==13: _end_board(s,false)
			else: s.turn=s.declarer if int(s.player)==int(s.dummy) else s.player
	return {"ok":true,"state":s,"error":""}

static func _start_play(s:Dictionary)->void:
	s.trump=STRAINS[int(s.bid)%5]
	for call in s.calls:
		if call.type=="bid" and int(call.bid)%5==int(s.bid)%5 and int(call.seat)%2==int(s.bidder)%2:
			s.declarer=int(call.seat)
			break
	s.dummy=(int(s.declarer)+2)%4
	s.player=(int(s.declarer)+1)%4
	s.turn=s.player
	s.phase="play"
	for p in range(4):
		var honors:=0
		for c in s.hands[p]:
			if int(s.trump)==4:
				if int(c)%13==0: honors+=1
			elif int(c)/13==int(s.trump) and _value(int(c))>=10: honors+=1
		if honors>=4: s.honor[p%2]=150 if honors==5 or int(s.trump)==4 else 100
	s.message="Контракт "+_bid_text(int(s.bid))+"; первый ход: "+SEATS[int(s.player)]

static func winner(trick:Array,trump:int)->int:
	var high:=-1
	var seat:=-1
	var lead:=int(trick[0].card)/13
	for x in trick:
		var c:=int(x.card)
		var val:=_value(c)+(40 if c/13==trump else (20 if c/13==lead else 0))
		if val>high:
			high=val
			seat=int(x.seat)
	return seat

static func contract_score(level:int,trump:int,factor:int,tricks:int,vul:bool)->Dictionary:
	var diff:=tricks-(6+level)
	var result:={"below":0,"above":0,"defense":0}
	if diff<0:
		for i in range(1,-diff+1):
			if factor==1: result.defense+=100 if vul else 50
			elif vul: result.defense+=(200 if i==1 else 300)*(factor/2)
			else: result.defense+=(100 if i==1 else (200 if i<=3 else 300))*(factor/2)
	else:
		var unit:=20 if trump in [2,3] else 30
		result.below=(level*unit+(10 if trump==4 else 0))*factor
		result.above=diff*(unit if factor==1 else ((200 if vul else 100)*(factor/2)))
		result.above+=(50 if factor==2 else (100 if factor==4 else 0))
		if level==6: result.above+=750 if vul else 500
		if level==7: result.above+=1500 if vul else 1000
	return result

static func _end_board(s:Dictionary,passed:bool)->void:
	var ledger:Dictionary=s.score
	var delta:=[0,0]
	var below:=[0,0]
	var rubber_bonus:=[0,0]
	if not passed and s.game=="whist":
		for side in range(2): delta[side]=maxi(0,int(s.tricks[side])-6)
	elif not passed:
		var side:=int(s.declarer)%2
		var score:=contract_score(int(s.bid)/5+1,int(s.trump),int(s.factor),int(s.tricks[side]),int(ledger.games[side])>0)
		below[side]=score.below
		delta[side]=score.below+score.above
		delta[1-side]=score.defense
		for q in range(2): delta[q]+=s.honor[q]
		ledger.line[side]+=score.below
		if int(ledger.line[side])>=100:
			ledger.games[side]+=1
			ledger.line=[0,0]
			if int(ledger.games[side])==2:
				rubber_bonus[side]=700 if int(ledger.games[1-side])==0 else 500
				delta[side]+=rubber_bonus[side]
	for q in range(2): ledger.points[q]+=delta[q]
	ledger.log.append({"deal":s.deal,"dealer":s.dealer,"contract":s.bid,"declarer":s.declarer,"factor":s.factor,"tricks":s.tricks.duplicate(),"delta":delta,"below":below,"honors":s.honor.duplicate(),"rubber_bonus":rubber_bonus,"line":ledger.line.duplicate(),"games":ledger.games.duplicate()})
	s.phase="between"
	s.turn=0
	s.player=-1
	s.message=("Все спасовали. " if passed else "Сдача окончена. ")+"Север–Юг: %d; Восток–Запад: %d."%[ledger.points[0],ledger.points[1]]
	if (s.game=="whist" and maxi(int(ledger.points[0]),int(ledger.points[1]))>=5) or ledger.games.has(2):
		s.status="finished"
		s.winner_team=-1 if ledger.points[0]==ledger.points[1] else (0 if ledger.points[0]>ledger.points[1] else 1)
		ledger.winner_team=s.winner_team
		s.message+=" Итог: "+("ничья" if ledger.points[0]==ledger.points[1] else ("Север–Юг победили" if ledger.points[0]>ledger.points[1] else "Восток–Запад победили"))

static func view(s:Dictionary,seat:int=0)->Dictionary:
	if typeof(s.seed)==TYPE_FLOAT: s=_normalize(s)
	var v:={"zones":[],"actions":legal_actions(s,seat),"seat":seat}
	for k in ["game","variant","status","turn","player","phase","dealer","deal","trump","bid","bidder","factor","declarer","dummy","up","exposed","message","tricks","calls","trick","history","score"]:
		var x=s[k]
		v[k]=x.duplicate(true) if x is Array or x is Dictionary else x
	for p in range(4):
		var cards:Array=s.hands[p].duplicate()
		if p!=seat and not (s.exposed and p==int(s.dummy)): cards.fill(-1)
		v.zones.append({"id":"hand"+str(p),"seat":p,"label":SEATS[p]+(" · стол" if p==int(s.dummy) and s.exposed else ""),"cards":cards,"layout":"fan"})
	var t:=[]
	for x in s.trick: t.append(x.card)
	v.zones.append({"id":"trick","label":"На столе","cards":t,"layout":"row"})
	if s.phase=="auction":
		var auction:Array[String]=[]
		for call in s.calls:
			auction.append(SEATS[int(call.seat)].substr(0,1)+": "+str(call.label))
		v.message="Торги · "+SEATS[int(s.player)]+" выбирает. "+("Начало торговли." if auction.is_empty() else " · ".join(auction.slice(maxi(0,auction.size()-12))))
	elif s.phase=="play":
		var heading:String
		if s.game=="bridge":
			heading="Контракт "+_bid_text(int(s.bid))+(" ×2" if int(s.factor)==2 else (" ×4" if int(s.factor)==4 else ""))+" · разыгрывает "+SEATS[int(s.declarer)]
		else:
			var up:=int(s.up)
			heading="Козырь: "+SUITS[int(s.trump)]+" · открытая карта "+SEATS[int(s.dealer)]+": "+RANKS[up%13]+SUITS[up/13]
		v.message=heading+" · взятки С–Ю %d : %d В–З · ход: %s"%[int(s.tricks[0]),int(s.tricks[1]),SEATS[int(s.player)]]
		if s.player==s.dummy: v.message+=" (со стола)"
		if not s.history.is_empty():
			var last:Dictionary=s.history.back()
			var trail:Array[String]=[]
			for move in last.cards:
				var c:=int(move.card)
				trail.append(RANKS[c%13]+SUITS[c/13])
			v.message+="\nПоследняя: "+" ".join(trail)+" → "+SEATS[int(last.winner)]
	return v

static func validate(s:Dictionary)->bool:
	for k in ["game","variant","seed","status","phase","turn","player","score","hands","trick","history","tricks","bid","declarer","dummy","dealer","deal","factor","passes","bidder","calls","trump","up","honor","exposed","message"]:
		if not s.has(k): return false
	for k in ["hands","trick","history","tricks","calls","honor"]:
		if not s[k] is Array: return false
	for k in ["turn","player","bid","declarer","dummy","dealer","deal","factor","passes","bidder","trump","up","seed"]:
		if not (s[k] is int or (s[k] is float and s[k]==floor(s[k]))): return false
	if not s.exposed is bool or int(s.deal)<1 or s.honor.size()!=2: return false
	if s.variant!=("rubber" if s.game=="bridge" else "classic"): return false
	if not s.game in ["bridge","whist"] or not s.status in ["playing","finished"] or not s.phase in ["auction","play","between"]: return false
	if not s.hands is Array or s.hands.size()!=4 or int(s.turn) not in range(4) or int(s.dealer) not in range(4): return false
	if int(s.factor) not in [1,2,4] or int(s.bid) not in range(-1,35) or s.history.size()>13 or s.trick.size()>3: return false
	if not _valid_auction(s): return false
	var seen:={}
	for hand in s.hands:
		if not hand is Array or hand.size()>13: return false
		for c in hand:
			if int(c) not in range(52) or seen.has(int(c)): return false
			seen[int(c)]=true
	var piles:Array=s.history.duplicate()
	piles.append({"cards":s.trick})
	for p in piles:
		if not p is Dictionary or not p.get("cards") is Array: return false
		for x in p.cards:
			if not x is Dictionary or int(x.get("seat",-1)) not in range(4): return false
			var c:=int(x.get("card",-1))
			if c not in range(52) or seen.has(c): return false
			seen[c]=true
	if seen.size()!=52: return false
	var tally:=[0,0]
	var suit_counts:=[{}, {}, {}, {}]
	for p in range(4):
		for c in s.hands[p]:
			var suit:=int(c)/13
			suit_counts[p][suit]=int(suit_counts[p].get(suit,0))+1
	for t in piles:
		for x in t.cards:
			var p:=int(x.seat)
			var suit:=int(x.card)/13
			suit_counts[p][suit]=int(suit_counts[p].get(suit,0))+1
	for counts in suit_counts:
		var total:=0
		for n in counts.values(): total+=int(n)
		if total!=13: return false
	var expected:=(int(s.dealer)+1)%4 if s.game=="whist" else (int(s.declarer)+1)%4
	for ti in range(piles.size()):
		var t:Dictionary=piles[ti]
		if ti<s.history.size() and t.cards.size()!=4: return false
		if t.cards.is_empty(): continue
		var lead:=int(t.cards[0].card)/13
		for x in t.cards:
			var p:=int(x.seat)
			var suit:=int(x.card)/13
			if p!=expected or (suit!=lead and int(suit_counts[p].get(lead,0))>0): return false
			suit_counts[p][suit]-=1
			expected=(expected+1)%4
		if ti<s.history.size():
			expected=winner(t.cards,int(s.trump))
			if expected!=int(t.get("winner",-1)): return false
			tally[expected%2]+=1
	if s.tricks.size()!=2 or tally[0]!=int(s.tricks[0]) or tally[1]!=int(s.tricks[1]): return false
	if s.phase=="play":
		if expected!=int(s.player): return false
		if int(s.turn)!=(int(s.declarer) if int(s.dummy)==expected else expected): return false
	if s.phase=="auction" and (s.game!="bridge" or s.exposed or s.history.size()>0 or s.trick.size()>0 or int(s.turn)!=(int(s.dealer)+s.calls.size())%4): return false
	if not s.score is Dictionary: return false
	for k in ["points","games","line","log"]:
		if not s.score.get(k) is Array: return false
		if k!="log" and s.score[k].size()!=2: return false
	return true

static func ai_action(observation:Dictionary,seed:int)->Dictionary:
	return AI.choose(observation,seed)



static func _normalize(x:Variant)->Variant:
	if x is Dictionary:
		var d:={}
		for k in x: d[k]=_normalize(x[k])
		return d
	if x is Array:
		var a:=[]
		for y in x: a.append(_normalize(y))
		return a
	return int(x) if x is float else x

static func _valid_auction(s:Dictionary)->bool:
	if s.game=="whist":
		return s.calls.is_empty() and int(s.bid)==-1 and int(s.up) in range(52) and int(s.up)/13==int(s.trump) and not s.exposed and not s.phase=="auction"
	var bid:=-1
	var bidder:=-1
	var passes:=0
	var factor:=1
	var seat:=int(s.dealer)
	var first:=[{},{}]
	var done:=false
	for a in s.calls:
		if done or not a is Dictionary or not a.get("type") is String or a.get("seat",-1)!=seat: return false
		match str(a.type):
			"pass": passes+=1
			"bid":
				var next:=int(a.get("bid",-1))
				if next<=bid or next>=35: return false
				bid=next
				bidder=seat
				passes=0
				factor=1
				if not first[seat%2].has(bid%5): first[seat%2][bid%5]=seat
			"double":
				if bid<0 or bidder%2==seat%2 or factor!=1: return false
				factor=2
				passes=0
			"redouble":
				if bid<0 or bidder%2!=seat%2 or factor!=2: return false
				factor=4
				passes=0
			_: return false
		done=passes>=(4 if bid<0 else 3)
		seat=(seat+1)%4
	if bid!=int(s.bid) or bidder!=int(s.bidder) or factor!=int(s.factor) or passes!=int(s.passes): return false
	if not done:
		return s.phase=="auction" and int(s.declarer)==-1 and not s.exposed and int(s.trump)==-1 and int(s.dummy)==-1
	if bid<0:
		return s.phase=="between" and s.history.is_empty() and s.trick.is_empty() and int(s.dummy)==-1 and int(s.declarer)==-1 and not s.exposed
	var decl:=int(first[bidder%2].get(bid%5,-1))
	return decl>=0 and int(s.declarer)==decl and int(s.dummy)==(decl+2)%4 and int(s.trump)==STRAINS[bid%5] and s.phase in ["play","between"] and bool(s.exposed)==(not s.history.is_empty() or not s.trick.is_empty())
