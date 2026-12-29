extends RefCounted
## Rules version 1. Card IDs: ♠♥♣♦, A,2,…,K. Bidding order ♠♣♦♥NT.
const Deck = preload("res://scripts/cards/shared/deck.gd")
const SUITS = [0,2,3,1,-1]
const SIGNS = ["♠","♥","♣","♦"]
const MIS = 15 # between 8NT and 9 spades
const LAST = 25
const RANKS = ["Т","2","3","4","5","6","7","8","9","10","В","Д","К"]

static func games()->Array:
	return [{"id":"preferans","title":"Преферанс","variants":[{"id":"sochi","title":"Сочинка втроём"}],"players":3,"deck_sizes":[32],"description":"Торговля, десять взяток и сочинская пуля","difficulty":5,"minutes":45,"luck":2}]

static func _rank(c:int)->int:
	return 14 if c%13==0 else c%13+1

static func _suit(c:int)->int:
	return floori(c/13.0)

static func _name(c:int)->String:
	return str(RANKS[c%13])+str(SIGNS[_suit(c)])

static func _index(b:int)->int:
	return b-1 if b>MIS else b

static func _goal(b:int)->int:
	return 0 if b==MIS else 6+floori(_index(b)/5.0)

static func _trump(b:int)->int:
	return -1 if b<0 or b==MIS else SUITS[_index(b)%5]

static func _title(b:int)->String:
	if b==MIS: return "Мизер"
	if b<0: return "Распасы"
	var tr = _trump(b)
	return str(_goal(b))+(" БК" if tr<0 else str(SIGNS[tr]))

static func new_game(id:String, variant:String, seed:int, options:Dictionary={})->Dictionary:
	if id!="preferans" or variant!="sochi": return {}
	var s = {"game":id,"variant":variant,"version":1,"seed":seed,"status":"playing","goal":clampi(int(options.get("pool_target",10)),1,100),"deal":0,"dealer":2,"pool":[0,0,0],"hill":[0,0,0],"whist":[[0,0,0],[0,0,0],[0,0,0]],"result":[],"winning_seats":[],"last":{}}
	_deal(s)
	return s

static func _deal(s:Dictionary)->void:
	var deck=Deck.shuffled(32,int(s.seed) ^ (int(s.deal)*2654435761))
	var first = (int(s.dealer)+1)%3
	s.merge({"hands":[[],[],[]],"kitty":deck.slice(6,8),"buried":[],"played":[],"trick":[],"tricks":[0,0,0],"phase":"auction","turn":first,"first":first,"leader":first,"actor":first,"bid":-1,"buyer":-1,"contract":-1,"mis_seat":-1,"passed":[false,false,false],"bid_count":[0,0,0],"def":["","",""],"open":false,"controller":-1,"kitty_seen":[],"history":[],"voids":[[],[],[]]},true)
	for i in 30:
		s.hands[(first+floori(i/2.0))%3].append(deck[i if i<6 else i+2])
	for h in s.hands: h.sort()

static func _act(id:String,label:String,seat:int, extra:Dictionary={})->Dictionary:
	var a={"id":id,"type":id.get_slice(":",0),"label":label,"seat":seat}
	a.merge(extra)
	return a

static func _playable(s:Dictionary)->Array:
	var h:Array=s.hands[int(s.actor)]
	var lead = _lead(s)
	var suited=[]
	var trump=[]
	for c in h:
		if _suit(c)==lead: suited.append(c)
		elif _suit(c)==_trump(s.contract): trump.append(c)
	if lead<0: return h
	if not suited.is_empty(): return suited
	return trump if not trump.is_empty() else h

static func _lead(s:Dictionary)->int:
	var n=floori(s.played.size()/3.0)
	if s.phase=="play" and int(s.contract)==-1 and n<2: return _suit(s.kitty[n])
	return _suit(s.trick[0]) if not s.trick.is_empty() else -1

static func legal_actions(s:Dictionary,seat:int=0)->Array:
	var a=[]
	if s.get("status","")!="playing" or seat!=int(s.turn): return a
	match s.phase:
		"auction":
			a.append(_act("pass","Пас",seat))
			var senior=posmod(seat-int(s.first),3)<posmod(int(s.buyer)-int(s.first),3)
			for k in range(maxi(0,int(s.bid)+(0 if senior else 1)),LAST+1):
				if seat==int(s.mis_seat) and k!=MIS: continue
				if k==MIS and int(s.bid_count[seat])>0: continue
				a.append(_act("bid:"+str(k),("Здесь: " if k==int(s.bid) else "")+_title(k),seat,{"value":k}))
		"discard":
			for c in s.hands[seat]: a.append(_act("discard:"+str(int(c)),"Снести "+_name(c),seat,{"from":"hand"+str(seat),"to":"buried","card":int(c),"count":1}))
		"declare":
			for k in range(int(s.bid),LAST+1):
				if (k==MIS)!=(int(s.bid)==MIS): continue
				a.append(_act("declare:"+str(k),"Заказать "+_title(k),seat,{"value":k}))
		"defend":
			a.append(_act("whist","Вист",seat))
			a.append(_act("pass","Пас",seat))
			if _goal(s.contract)<=7 and s.def[(seat+2)%3]=="pass": a.append(_act("half","Полвиста",seat))
		"return":
			a.append(_act("return","Вернуть вист",seat))
			a.append(_act("accept","Принять полвиста",seat))
		"mode":
			a.append(_act("open","Всветлую",seat))
			a.append(_act("closed","Втёмную",seat))
		"play":
			for c in _playable(s): a.append(_act("play:"+str(int(c)),_name(c),seat,{"card":int(c),"from":"hand"+str(int(s.actor)),"to":"trick","count":1}))
		"between": a.append(_act("deal","Следующая сдача",seat))
	return a

static func _actor(s:Dictionary,n:int)->void:
	s.actor=n
	s.turn=int(s.controller) if s.open and int(s.controller)>=0 and n!=int(s.buyer) else n

static func _play(s:Dictionary)->void:
	s.phase="play"
	s.leader=s.first
	_actor(s,s.first)

static func _auction_end(s:Dictionary)->void:
	if int(s.buyer)<0:
		_play(s)
	else:
		s.phase="discard"
		s.turn=s.buyer
		s.kitty_seen=s.kitty.duplicate()
		s.hands[int(s.buyer)].append_array(s.kitty)
		s.hands[int(s.buyer)].sort()
		s.kitty=[]

static func _integer_tree(v:Variant)->Variant:
	if v is float: return int(v)
	if v is Array:
		var out=[]
		for e in v: out.append(_integer_tree(e))
		return out
	if v is Dictionary:
		var out={}
		for k in v: out[k]=_integer_tree(v[k])
		return out
	return v

static func apply_action(state:Dictionary,action:Dictionary)->Dictionary:
	if state.get("version") is float: state=_integer_tree(state)
	var seat=int(action.get("seat",state.get("turn",-1)))
	var a={}
	for candidate in legal_actions(state,seat):
		if candidate.id==action.get("id",""):
			for k in ["type","value","from","to","card","count"]:
				if action.has(k) and action.get(k)!=candidate.get(k): return {"ok":false,"state":state,"error":"Данные не соответствуют ходу"}
			a=candidate
			break
	if a.is_empty(): return {"ok":false,"state":state,"error":"Недопустимый ход"}
	var s=state.duplicate(true)
	match s.phase:
		"auction":
			if a.type=="pass": s.passed[seat]=true
			else:
				s.bid=a.value
				if int(s.bid)==MIS: s.mis_seat=seat
				s.buyer=seat
				s.bid_count[seat]=int(s.bid_count[seat])+1
			s.history.append({"seat":seat,"call":a.label})
			var n=(seat+1)%3
			while n!=seat and s.passed[n]: n=(n+1)%3
			if (n==seat and s.passed[n]) or n==int(s.buyer): _auction_end(s)
			else: s.turn=n
		"discard":
			s.hands[seat].erase(a.card)
			s.buried.append(a.card)
			if s.buried.size()==2: s.phase="declare"
		"declare":
			s.contract=a.value
			if int(s.contract)==MIS:
				s.open=int(s.first)!=int(s.buyer)
				_play(s)
			else:
				s.phase="defend"
				s.turn=(seat+1)%3
		"defend":
			s.def[seat]=a.type
			var other=3-int(s.buyer)-seat
			if s.def[other]=="": s.turn=other
			elif a.type=="half":
				s.phase="return"
				s.turn=other
			elif s.def.count("whist")==0: _finish(s,"concede")
			elif s.def.count("whist")==1:
				s.controller=s.def.find("whist")
				s.phase="mode"
				s.turn=s.controller
			else: _play(s)
		"return":
			if a.type=="accept": _finish(s,"half")
			else:
				s.def[s.def.find("half")]="pass"
				s.def[seat]="whist"
				s.controller=seat
				s.phase="mode"
		"mode":
			s.open=a.type=="open"
			_play(s)
		"play":
			var actor=int(s.actor)
			var lead=_lead(s)
			if lead>=0 and _suit(a.card)!=lead and not s.voids[actor].has(lead): s.voids[actor].append(lead)
			s.hands[actor].erase(a.card)
			s.trick.append(a.card)
			if int(s.contract)==MIS: s.open=true
			if s.trick.size()==3:
				lead=_lead(s)
				var wi=0
				for i in range(1,3):
					if _power(s.trick[i],lead,_trump(s.contract))>_power(s.trick[wi],lead,_trump(s.contract)): wi=i
				var winner=(int(s.leader)+wi)%3
				s.tricks[winner]=int(s.tricks[winner])+1
				s.played.append_array(s.trick)
				s.history.append({"leader":s.leader,"cards":s.trick.duplicate(),"winner":winner})
				s.trick=[]
				s.leader=int(s.first) if int(s.contract)<0 and s.played.size()<=6 else winner
				_actor(s,s.leader)
				if s.played.size()==30: _finish(s,"played")
			else: _actor(s,(actor+1)%3)
		"between":
			s.deal=int(s.deal)+1
			s.dealer=(int(s.dealer)+1)%3
			_deal(s)
	return {"ok":true,"state":s,"error":""}

static func _power(c:int,lead:int,tr:int)->int:
	return (40 if _suit(c)==tr else (20 if _suit(c)==lead else 0))+(_rank(c) if _suit(c)==tr or _suit(c)==lead else 0)


static func _credit(s:Dictionary,i:int,n:int)->void:
	var own=mini(int(s.goal)-int(s.pool[i]),n)
	s.pool[i]=int(s.pool[i])+own
	n-=own
	while n>0:
		var j=-1
		for k in [((i+1)%3),((i+2)%3)]:
			if int(s.pool[k])<int(s.goal) and (j<0 or int(s.pool[k])>int(s.pool[j])): j=k
		if j<0:
			s.hill[i]=int(s.hill[i])-n
			break
		var add=mini(n,int(s.goal)-int(s.pool[j]))
		s.pool[j]=int(s.pool[j])+add
		s.whist[i][j]=int(s.whist[i][j])+10*add
		n-=add

static func _wh(s:Dictionary,i:int,j:int,n:int)->void:
	s.whist[i][j]=int(s.whist[i][j])+n

static func _obligation(goal:int)->int:
	return [4,2,1,1,0][goal-6]

static func _finish(s:Dictionary,why:String)->void:
	var d=int(s.buyer)
	var b=int(s.contract)
	var before=[s.pool.duplicate(),s.hill.duplicate(),s.whist.duplicate(true)]
	if b<0:
		var low=int(s.tricks.min())
		for i in 3:
			s.hill[i]=int(s.hill[i])+int(s.tricks[i])-low-(1 if int(s.tricks[i])==0 else 0)
	elif b==MIS:
		if int(s.tricks[d])==0: _credit(s,d,10)
		else: s.hill[d]=int(s.hill[d])+10*int(s.tricks[d])
	else:
		var goal=_goal(b)
		var price=2*(goal-5)
		var needed=_obligation(goal)
		if why=="concede" or why=="half":
			_credit(s,d,price)
			if why=="half": _wh(s,s.def.find("half"),d,int(needed/2.0)*price)
		else:
			var shortfall=maxi(0,goal-int(s.tricks[d]))
			if shortfall==0: _credit(s,d,price)
			else: s.hill[d]=int(s.hill[d])+shortfall*price
			var first=(d+1)%3
			var second=(d+2)%3
			for i in [first,second]:
				_wh(s,i,d,price*shortfall)
				if s.def[i]!="whist": continue
				var solo=s.def.count("whist")==1
				var t=10-int(s.tricks[d]) if solo else int(s.tricks[i])
				_wh(s,i,d,t*price)
				var quota=needed if solo else (floori(needed/2.0) if i==first else ceili(needed/2.0))
				s.hill[i]=int(s.hill[i])+price*maxi(0,quota-t)
	s.last={"deal":int(s.deal)+1,"contract":_title(b),"why":why,"tricks":s.tricks.duplicate(),"before":before}
	s.phase="between"
	s.turn=s.first
	if int(s.pool.min())>=int(s.goal):
		s.result=settle_thirds(s)
		s.winning_seats=[]
		for j in 3:
			if s.result[j]==s.result.max(): s.winning_seats.append(j)
		s.status="finished"

static func settle_thirds(s:Dictionary)->Array:
	# Numerator in thirds of one whist: never invent/destroy a rounding remainder.
	var out=[0,0,0]
	for i in 3:
		for j in 3:
			out[i]+=10*(int(s.pool[i])-int(s.pool[j])+int(s.hill[j])-int(s.hill[i]))
			out[i]+=3*(int(s.whist[i][j])-int(s.whist[j][i]))
	return out

static func _zone(id:String,label:String,cards:Array,seat:int=-1)->Dictionary:
	var z={"id":id,"label":label,"cards":cards.duplicate(),"layout":"row"}
	if seat>=0: z.seat=seat
	return z

static func view(s:Dictionary,seat:int=0)->Dictionary:
	if s.get("version") is float: s=_integer_tree(s)
	if seat<0 or seat>2: return {}
	var z=[]
	for i in 3:
		var visible=i==seat or (s.open and i!=int(s.buyer))
		var cards=s.hands[i].duplicate()
		if not visible: cards.fill(-1)
		z.append(_zone("hand"+str(i),["Моя рука","Слева","Справа"][posmod(i-seat,3)],cards,i))
	var visible_kitty=s.kitty_seen.duplicate()
	if int(s.buyer)<0 and s.phase in ["play","between"]:
		visible_kitty=s.kitty.slice(0,mini(2,1+floori(s.played.size()/3.0)))
	if int(s.buyer)<0 and not visible_kitty.is_empty(): z.append(_zone("kitty","Прикуп",visible_kitty))
	if seat==int(s.buyer) and (not s.buried.is_empty() or s.phase=="discard"): z.append(_zone("buried","Ваш снос",s.buried))
	z.append(_zone("trick","Текущая взятка",s.trick))
	var ledger={"pool":s.pool.duplicate(),"hill":s.hill.duplicate(),"whist":s.whist.duplicate(true),"target":s.goal,"net_thirds":settle_thirds(s)}
	var names={"auction":"Торговля","discard":"Снесите две карты","declare":"Назначьте контракт","defend":"Вистование","return":"Решение о полвисте","mode":"Как вистовать?","play":"Розыгрыш","between":"Сдача окончена"}
	return {"game":s.game,"variant":s.variant,"status":s.status,"seat":seat,"turn":int(s.turn),"zones":z,"actions":legal_actions(s,seat),"message":"Сдача %d · %s · %s"%[int(s.deal)+1,names[s.phase],_title(s.contract) if s.phase in ["play","between"] else "Сочи"]+(" · Прикуп: "+_name(visible_kitty[0])+" "+_name(visible_kitty[1]) if int(s.buyer)>=0 and visible_kitty.size()==2 else ""),"score":ledger,"extra":{"known_kitty":visible_kitty,"score_table":ledger,"last":s.last.duplicate(true),"phase":s.phase,"seat":seat,"actor":int(s.actor),"buyer":int(s.buyer),"bid":int(s.bid),"contract":int(s.contract),"tricks":s.tricks.duplicate(),"lead":_lead(s),"leader":int(s.leader),"voids":s.voids.duplicate(true),"history":s.history.duplicate(true),"open":s.open}}

static func validate(s:Dictionary)->bool:
	for k in ["game","variant","version","seed","status","phase","hands","kitty","buried","played","trick","tricks","pool","hill","whist","turn","deal","first","dealer","leader","actor","bid","buyer","contract","passed","bid_count","mis_seat","def","open","controller","kitty_seen","history","voids","goal","result","last"]:
		if not s.has(k): return false
	if s.game!="preferans" or s.variant!="sochi" or int(s.version)!=1 or not s.status in ["playing","finished"] or not s.phase in ["auction","discard","declare","defend","return","mode","play","between"]: return false
	for k in ["turn","first","dealer","actor","leader"]:
		if int(s[k])<0 or int(s[k])>2: return false
	for k in ["hands","tricks","pool","hill","whist","passed","bid_count","def","voids"]:
		if not s[k] is Array or s[k].size()!=3: return false
	for k in ["whist","hands","voids"]:
		for row in s[k]:
			if not row is Array or (k=="whist" and row.size()!=3): return false
	var cs=[]
	for h in s.hands: cs.append_array(h)
	for k in ["kitty","buried","played","trick"]: 
		if not s[k] is Array: return false
		cs.append_array(s[k])
	if cs.size()!=32 or s.trick.size()>2 or s.played.size()%3!=0 or int(s.tricks[0])+int(s.tricks[1])+int(s.tricks[2])!=int(s.played.size()/3.0): return false
	var seen={}
	for c in cs:
		if (not c is float and not c is int) or float(c)!=float(int(c)) or int(c)<0 or int(c)>51 or _rank(c)<7 or seen.has(int(c)): return false
		seen[int(c)]=true
	if int(s.goal)<1 or int(s.goal)>100 or int(s.bid)<-1 or int(s.bid)>LAST or int(s.contract)<-1 or int(s.contract)>LAST: return false
	for k in ["buyer","mis_seat","controller"]:
		if int(s[k])< -1 or int(s[k])>2: return false
	for i in 3:
		if int(s.tricks[i])<0 or int(s.tricks[i])>10 or int(s.pool[i])<0 or int(s.pool[i])>int(s.goal): return false
		if not s.def[i] in ["","pass","whist","half"] or not s.passed[i] is bool: return false
		for j in 3:
			if int(s.whist[i][j])<0 or (i==j and int(s.whist[i][j])!=0): return false
	if not s.history is Array or s.history.size()>100 or not s.open is bool: return false
	if not s.kitty_seen is Array or not s.result is Array or not s.last is Dictionary: return false
	for c in s.kitty_seen:
		if not seen.has(int(c)): return false
	if s.status=="finished" and (s.phase!="between" or int(s.pool.min())<int(s.goal) or s.result!=settle_thirds(s)): return false
	if s.phase in ["discard","declare","defend","return","mode"] and (int(s.buyer)<0 or int(s.bid)<0): return false
	if s.phase in ["defend","return","mode"] and int(s.contract)<0: return false
	if int(s.buyer)<0 and (s.kitty.size()!=2 or not s.buried.is_empty()): return false
	if s.phase=="auction":
		if s.kitty.size()!=2 or not s.buried.is_empty() or not s.played.is_empty() or not s.trick.is_empty(): return false
		for h in s.hands:
			if h.size()!=10: return false
	if s.phase in ["discard","declare","defend","return","mode"]:
		if not s.kitty.is_empty() or s.kitty_seen.size()!=2 or not s.played.is_empty() or not s.trick.is_empty(): return false
		if s.buried.size()>2 or (s.phase!="discard" and s.buried.size()!=2): return false
		for i in 3:
			if s.hands[i].size()!=(12-s.buried.size() if i==int(s.buyer) else 10): return false
	if s.phase=="play":
		if int(s.buyer)>=0 and (s.buried.size()!=2 or not s.kitty.is_empty()): return false
		if int(s.actor)!=(int(s.leader)+s.trick.size())%3: return false
		var expected_turn=int(s.controller) if s.open and int(s.controller)>=0 and int(s.actor)!=int(s.buyer) else int(s.actor)
		if int(s.turn)!=expected_turn: return false
	return true

static func _estimate(h:Array,tr:int)->float:
	var e=0.0
	for suit in 4:
		var rs=[]
		for c in h:
			if _suit(c)==suit: rs.append(_rank(c))
		rs.sort()
		rs.reverse()
		for j in rs.size():
			var rank=int(rs[j])
			var missing=14-rank-j
			e+=clampf(1.0-missing*(0.37 if suit==tr else 0.48),0.0,1.0)*(1.0 if suit==tr else [1.0,0.93,0.72,0.5,0.4,0.3,0.2,0.1][j])
		if suit==tr: e+=maxi(0,rs.size()-2)*0.46
		elif tr>=0 and rs.size()<=1: e+=0.32*(2-rs.size())
	return e

static func ai_action(o:Dictionary,seed:int)->Dictionary:
	var actions:Array=o.get("actions",[])
	if actions.is_empty(): return {}
	var x:Dictionary=o.extra
	var seat=int(x.seat)
	var actor=int(x.actor)
	var hand:Array=o.zones[actor if x.phase=="play" else seat].cards
	var predicted=_lookahead(o,seed)
	var best={}
	var high=-INF
	var tr=_trump(int(x.contract))
	var table=[]
	for z in o.zones:
		if z.id=="trick": table=z.cards
	var seen=[]
	for event in x.history:
		if event.has("cards"): seen.append_array(event.cards)
	for a in actions:
		var m=0.0
		match x.phase:
			"auction","declare":
				if a.type=="pass": m=0.0
				else:
					var b=int(a.value)
					if b==MIS:
						var danger=0.0
						for c in hand:
							danger+=maxi(0,_rank(c)-10)*0.5
							if _rank(c)==7: danger-=0.5
						m=1.6-danger
					else:
						var estimate=_estimate(hand,_trump(b))+(1.45 if x.phase=="auction" else 0.2)
						m=estimate-_goal(b)+0.01
						if x.phase=="declare" and m>=0: m=4.0+_goal(b)*0.5+minf(m,0.4)
			"discard":
				var c=int(a.card)
				var copy=hand.duplicate()
				copy.erase(c)
				var b=int(x.bid)
				m=_rank(c) if b==MIS else _estimate(copy,_trump(b))
			"defend":
				var est=_estimate(hand,tr)
				m=est-(_obligation(_goal(x.contract))*0.52+0.25) if a.type=="whist" else (0.32 if a.type=="half" else 0.0)
			"return": m=_estimate(hand,tr)-2.5 if a.type=="return" else 0.0
			"mode": m=1.0 if a.type=="open" else 0.0
			"play":
				var c=int(a.card)
				var lead=int(x.lead) if int(x.lead)>=0 else _suit(c)
				var rank=_rank(c)
				var p=_power(c,lead,tr)
				var winning=-1
				var winner=-1
				for j in table.size():
					var pow_j=_power(table[j],lead,tr)
					if pow_j>winning:
						winning=pow_j
						winner=(int(x.leader)+j)%3
				var take=p>winning and p>0
				var avoid=int(x.contract)<0 or (int(x.contract)==MIS and actor==int(x.buyer))
				if avoid:
					m=(rank if not take else -rank)- (12.0 if take and table.size()==2 else 0.0)
				elif int(x.contract)==MIS:
					m=-rank+(20 if winner==int(x.buyer) and not take else 0)
				else:
					var partner_winning=actor!=int(x.buyer) and winner>=0 and winner!=int(x.buyer)
					var outstanding=0
					for hi in range(rank+1,15):
						var id=_suit(c)*13+(0 if hi==14 else hi-1)
						if not seen.has(id) and not hand.has(id) and not table.has(id): outstanding+=1
					m=(12 if take and not partner_winning else 0)-rank*0.4
					if table.size()<2 and take: m-=outstanding*1.65
					if partner_winning and take: m-=13
					if _suit(c)==tr and lead!=tr and not take: m-=4
		m+=float(predicted.get(a.id,0.0))*15.0
		m+=float(posmod(hash(str(seed)+":"+a.id),997))*0.000001
		if m>high:
			high=m
			best=a
	return best


## Sample only the distribution consistent with public hand sizes, known cards and voids.
## AI randomness is independent of the hidden deal seed. Zero feasible samples falls
## back to the deterministic bounds above rather than peeking at a real hand.
static func _possible_hands(o:Dictionary,rng:RandomNumberGenerator)->Array:
	var x=o.extra
	var n=[0,0,0]
	var hands=[[],[],[]]
	var used={}
	for i in 3:
		for c in o.zones[i].cards:
			if int(c)<0: n[i]+=1
			else:
				hands[i].append(int(c))
				used[int(c)]=true
	var known_kitty=x.get("known_kitty",[])
	for z in o.zones:
		if z.id=="buried" or z.id=="trick":
			for c in z.cards: used[int(c)]=true
		elif z.id=="kitty": known_kitty=z.cards
	for event in x.history:
		for c in event.get("cards",[]): used[int(c)]=true
	if int(x.contract)<0:
		for c in known_kitty: used[int(c)]=true
	var unknown=[]
	for c in Deck.make(32):
		if not used.has(c): unknown.append(c)
	var hidden_left=unknown.size()-int(n[0])-int(n[1])-int(n[2])
	for i in range(unknown.size()-1,0,-1):
		var j=rng.randi_range(0,i)
		var t=unknown[i]; unknown[i]=unknown[j]; unknown[j]=t
	# Restrictive (public kitty) cards must be allocated first. Use stable buckets:
	# preserve random shuffle inside buckets so tied cards don't bias sample.
	var constrained=[]
	var other=[]
	for c in unknown:
		if int(x.contract)>=0 and known_kitty.has(c): constrained.append(c)
		else: other.append(c)
	constrained.append_array(other)
	for c in constrained:
		var eligible=[]
		for seat in 3:
			if n[seat]<=0 or x.voids[seat].has(_suit(c)): continue
			if int(x.contract)>=0 and known_kitty.has(c) and seat!=int(x.buyer): continue
			for k in n[seat]: eligible.append(seat)
		for k in hidden_left: eligible.append(3)
		if eligible.is_empty(): return []
		var dest=int(eligible[rng.randi_range(0,eligible.size()-1)])
		if dest==3: hidden_left-=1
		else:
			n[dest]-=1
			hands[dest].append(c)
	return hands

static func _follow(h:Array,lead:int,tr:int)->Array:
	var fit=[]
	var trump=[]
	for c in h:
		if _suit(c)==lead: fit.append(c)
		elif _suit(c)==tr: trump.append(c)
	if not fit.is_empty(): return fit
	return trump if not trump.is_empty() else h

static func _lookahead(o:Dictionary,seed:int)->Dictionary:
	var x=o.extra
	var actions=o.actions
	if x.phase!="play" or actions.size()<2: return {}
	var rng=RandomNumberGenerator.new()
	rng.seed=seed ^ (int(x.actor)*104729+int(x.leader)*7411+int(x.history.size())*43)
	var sums={}
	var valid=0
	var tr=_trump(int(x.contract))
	var table=[]
	for z in o.zones:
		if z.id=="trick": table=z.cards
	for sample in 22:
		var h=_possible_hands(o,rng)
		if h.is_empty(): continue
		valid+=1
		for a in actions:
			var actor=int(x.actor)
			var played=table.duplicate()
			played.append(int(a.card))
			var lead=int(x.lead) if int(x.lead)>=0 else _suit(a.card)
			while played.size()<3:
				actor=(actor+1)%3
				var choices=_follow(h[actor],lead,tr)
				var strongest=-1
				var winner=-1
				for j in played.size():
					var pow_j=_power(played[j],lead,tr)
					if pow_j>strongest:
						strongest=pow_j
						winner=(int(x.leader)+j)%3
				var best_c=int(choices.front())
				var best_v=-INF
				for c in choices:
					var takes=_power(c,lead,tr)>strongest
					var avoid=int(x.contract)<0 or (int(x.contract)==MIS and actor==int(x.buyer))
					var v:float
					if avoid: v=_rank(c)-(18 if takes else 0)
					elif int(x.contract)==MIS:
						v=20.0 if winner==int(x.buyer) and not takes else (2.0 if takes else 0.0)
						v-=_rank(c)*0.25
					else:
						var ally=actor!=int(x.buyer) and winner!=int(x.buyer)
						v=(18.0 if takes and not ally else 0.0)-_rank(c)*0.45
					v+=rng.randf()*1.5
					if v>best_v:
						best_v=v
						best_c=c
				played.append(best_c)
			var wi=0
			for j in [1,2]:
				if _power(played[j],lead,tr)>_power(played[wi],lead,tr): wi=j
			var w=(int(x.leader)+wi)%3
			var desirable=false
			if int(x.contract)<0: desirable=w!=int(x.actor)
			elif int(x.contract)==MIS: desirable=(w==int(x.buyer))!=(int(x.actor)==int(x.buyer))
			else: desirable=(w==int(x.buyer))==(int(x.actor)==int(x.buyer))
			sums[a.id]=float(sums.get(a.id,0.0))+(1.0 if desirable else 0.0)
		if valid==8: break
	if valid==0: return {}
	for key in sums: sums[key]=float(sums[key])/valid
	return sums

