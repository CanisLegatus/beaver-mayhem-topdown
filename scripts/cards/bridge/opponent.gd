extends RefCounted
const ORDER=[2,3,1,0,4]
static func rank(c:int)->int: return 14 if c%13==0 else c%13+1
static func bid(v:Dictionary)->Dictionary:
	var h:Array=v.zones[int(v.seat)].cards
	var pts:=0
	var lens:=[0,0,0,0]
	for c in h:
		pts+=maxi(0,rank(int(c))-10)
		lens[int(c)/13]+=1
	var pref:=2
	for t in [3,0,1]:
		if lens[t]>lens[pref] or (lens[t]==lens[pref] and lens[t]>=5 and t==0): pref=t
	var bal:bool=lens.min()>=2 and lens.max()<=5 and lens.count(2)<=1
	var partner:=-1
	var mine:=-1
	var opp:=-1
	for call in v.calls:
		if call.type!="bid": continue
		if int(call.seat)==int(v.seat): mine=int(call.bid)
		elif int(call.seat)%2==int(v.seat)%2: partner=int(call.bid)
		else: opp=int(call.bid)
	var desired:=-1
	var level:=1
	var strain:=pref
	if mine==-1 and partner==-1:
		if opp==-1 and pts>=12:
			if bal and pts in range(15,18): strain=4
			elif bal and pts in range(20,22):
				level=2
				strain=4
			elif pref<2 and lens[pref]<5: strain=2 if lens[2]>=lens[3] else 3
			desired=0
		elif opp>=0 and pts>=12 and lens[pref]>=5:
			level=1 if ORDER.find(pref)>opp%5 and opp<5 else 2
			if level==1 or pts>=15: desired=0
	elif mine==-1 and partner>=0:
		var ps:int=ORDER[partner%5]
		if ps==4:
			if pts>=8: 
				strain=4
				level=3 if pts>=10 or partner>=5 else 2
				desired=0
		elif lens[ps]>=3 and pts>=6:
			strain=ps
			level=2 if pts<10 else (3 if pts<13 else (4 if ps<2 else 5))
			desired=0
		elif pts>=6:
			if pref!=ps and lens[pref]>=4 and (ORDER.find(pref)>partner%5 or pts>=10):
				strain=pref
				level=1 if ORDER.find(pref)>partner%5 else 2
			else:
				strain=4
				level=1 if pts<10 else (2 if pts<13 else 3)
			desired=0
	elif mine>=0 and partner>=0 and partner>mine:
		var ps:int=ORDER[partner%5]
		if partner/5+1==2 and ps==4 and pts>=16:
			level=3
			strain=4
			desired=0
		elif ps==ORDER[mine%5] and partner/5+1<4 and pts+(10 if partner>=10 else 6)>=25:
			level=4 if ps<2 else (3 if ps==4 else 5)
			strain=ps
			desired=0
	if desired>=0:
		desired=(level-1)*5+ORDER.find(strain)
		for a in v.actions:
			if a.get("bid",-1)==desired: return a
	for a in v.actions:
		if a.type=="double" and int(v.bid)>=15 and pts>=17: return a
		if a.type=="redouble" and pts>=18: return a
	return v.actions[0]

static func power(card:int,lead:int,trump:int)->int: return rank(card)+(40 if card/13==trump else (20 if card/13==lead else 0))
static func choose(v:Dictionary,ai_seed:int)->Dictionary:
	if v.actions.is_empty(): return {}
	if v.actions.size()==1: return v.actions[0]
	if v.phase=="auction": return bid(v)
	var seat:=int(v.player)
	var trump:=int(v.trump)
	var known:={}
	var voids:=[[],[],[],[]]
	var all:Array=v.history.duplicate()
	all.append({"cards":v.trick})
	for trick in all:
		if trick.cards.is_empty(): continue
		var lead:=int(trick.cards[0].card)/13
		for x in trick.cards:
			known[int(x.card)]=true
			if int(x.card)/13!=lead and not voids[int(x.seat)].has(lead): voids[int(x.seat)].append(lead)
	if int(v.up)>=0: known[int(v.up)]=true
	var visible_winners:={}
	for z in v.zones:
		if not z.has("seat"): continue
		for c in z.cards:
			if int(c)>=0: known[int(c)]=true
	var rng:=RandomNumberGenerator.new()
	rng.seed=ai_seed
	var best:=-1e30
	var choice:Dictionary=v.actions[0]
	for a in v.actions:
		var card:=int(a.card)
		var suit:=card/13
		var val:=rank(card)
		var lead:=suit if v.trick.is_empty() else int(v.trick[0].card)/13
		var winning_seat:=seat
		var strongest:=power(card,lead,trump)
		for x in v.trick:
			var p:=power(int(x.card),lead,trump)
			if p>strongest:
				strongest=p
				winning_seat=int(x.seat)
		var estimated:=1.0 if winning_seat%2==seat%2 else 0.0
		var target:=int(v.bid)/5+7 if int(v.bid)>=0 else 7
		for i in range(1,4-v.trick.size()):
			var other:=(seat+i)%4
			if other%2==seat%2: continue
			var danger:=0
			var possible:=0
			var zone:Array=v.zones[other].cards
			for c in range(52):
				if known.has(c) and not zone.has(c) and not (other==int(v.dealer) and c==int(v.up) and not _played(all,c)): continue
				if voids[other].has(c/13): continue
				if not zone.has(-1) and not zone.has(c): continue
				possible+=1
				if power(c,lead,trump)>strongest and (c/13==lead or voids[other].has(lead) or (not zone.has(-1) and not _has_suit(zone,lead))): danger+=1
			if possible>0: estimated*=pow(1.0-float(danger)/possible,minf(8.0,zone.size()))
		var length:=0
		for c in v.zones[seat].cards:
			if int(c)/13==suit: length+=1
		var value:=estimated*(20.0 if target-int(v.tricks[seat%2])>=2 else 16.0)-val*0.22
		if winning_seat!=seat and winning_seat%2==seat%2: value+=1.2
		if trump==suit and lead!=suit: value-=1.1
		if v.trick.is_empty(): value+=0.36*length
		if v.trick.is_empty() and int(v.declarer)>=0 and int(v.declarer)%2==seat%2 and suit==trump and length>=4: value+=1.4
		value+=rng.randf()*0.06
		if value>best:
			best=value
			choice=a
	return choice

static func _has_suit(hand:Array,suit:int)->bool:
	for c in hand:
		if int(c)/13==suit: return true
	return false
static func _played(all:Array,card:int)->bool:
	for t in all:
		for x in t.cards:
			if int(x.card)==card: return true
	return false

