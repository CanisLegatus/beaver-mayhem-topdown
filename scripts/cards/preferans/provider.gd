extends RefCounted
## Rules version 1. Card IDs: ♠♥♣♦, A,2,…,K. Bidding order ♠♣♦♥NT.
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
	var s = {"game":id,"variant":variant,"version":1,"seed":seed,"status":"playing","goal":clampi(int(options.get("pool_target",10)),1,100),"deal":0,"dealer":2,"pool":[0,0,0],"hill":[0,0,0],"whist":[[0,0,0],[0,0,0],[0,0,0]],"result":[],"last":{}}
	_deal(s)
	return s

static func _deal(s:Dictionary)->void:
	var deck = []
	for c in 52:
		if _rank(c)>=7: deck.append(c)
	var rng = RandomNumberGenerator.new()
	rng.seed = int(s.seed) ^ (int(s.deal)*2654435761)
	for i in range(31,0,-1):
		var j = rng.randi_range(0,i)
		var t = deck[i]
		deck[i]=deck[j]
		deck[j]=t
	var first = (int(s.dealer)+1)%3
	s.merge({"hands":[[],[],[]],"kitty":deck.slice(6,8),"buried":[],"played":[],"trick":[],"tricks":[0,0,0],"phase":"auction","turn":first,"first":first,"leader":first,"actor":first,"bid":-1,"buyer":-1,"contract":-1,"passed":[false,false,false],"bid_count":[0,0,0],"def":["","",""],"open":false,"controller":-1,"kitty_seen":[],"history":[],"voids":[[],[],[]]},true)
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

static func apply_action(state:Dictionary,action:Dictionary)->Dictionary:
	var seat=int(action.get("seat",state.get("turn",-1)))
	var a={}
	for candidate in legal_actions(state,seat):
		if candidate.id==action.get("id",""):
			a=candidate
			break
	if a.is_empty(): return {"ok":false,"state":state,"error":"Недопустимый ход"}
	var s=state.duplicate(true)
	match s.phase:
		"auction":
			if a.type=="pass": s.passed[seat]=true
			else:
				s.bid=a.value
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
				s.open=true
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
	return {"id":id,"label":label,"cards":cards.duplicate(),"layout":"row","seat":seat}

static func view(s:Dictionary,seat:int=0)->Dictionary:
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
	if not visible_kitty.is_empty(): z.append(_zone("kitty","Прикуп",visible_kitty))
	if seat==int(s.buyer) and not s.buried.is_empty(): z.append(_zone("buried","Ваш снос",s.buried))
	z.append(_zone("trick","Текущая взятка",s.trick))
	var ledger={"pool":s.pool.duplicate(),"hill":s.hill.duplicate(),"whist":s.whist.duplicate(true),"target":s.goal,"net_thirds":settle_thirds(s)}
	var names={"auction":"Торговля","discard":"Снесите две карты","declare":"Назначьте контракт","defend":"Вистование","return":"Решение о полвисте","mode":"Как вистовать?","play":"Розыгрыш","between":"Сдача окончена"}
	return {"game":s.game,"variant":s.variant,"status":s.status,"turn":int(s.turn),"zones":z,"actions":legal_actions(s,seat),"message":"Сдача %d · %s · %s"%[int(s.deal)+1,names[s.phase],_title(s.contract) if s.phase in ["play","between"] else "Сочи"],"score":ledger,"extra":{"score_table":ledger,"last":s.last.duplicate(true),"phase":s.phase,"seat":seat,"actor":int(s.actor),"buyer":int(s.buyer),"bid":int(s.bid),"contract":int(s.contract),"tricks":s.tricks.duplicate(),"lead":_lead(s),"leader":int(s.leader),"voids":s.voids.duplicate(true),"history":s.history.duplicate(true),"open":s.open}}

static func validate(s:Dictionary)->bool:
	for k in ["game","variant","version","seed","status","phase","hands","kitty","buried","played","trick","tricks","pool","hill","whist","turn","deal","first","dealer","leader","actor","bid","buyer","contract","passed","bid_count","def","open","controller","kitty_seen","history","voids","goal","result","last"]:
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
	return int(s.goal)>=1 and int(s.goal)<=100 and int(s.bid)>=-1 and int(s.bid)<=LAST and int(s.contract)>=-1 and int(s.contract)<=LAST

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
						m=4.0-danger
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
		m+=float(posmod(hash(str(seed)+":"+a.id),997))*0.000001
		if m>high:
			high=m
			best=a
	return best

