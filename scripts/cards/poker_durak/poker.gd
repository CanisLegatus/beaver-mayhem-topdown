extends RefCounted
const C=preload("res://scripts/cards/poker_durak/core.gd")

static func init(id:String,variant:String,seed_:int,o:Dictionary)->Dictionary:
	var draw=id=="five_card_draw"
	var n=clampi(int(o.get("players",4)),2,5 if draw else 9)
	var b=clampi(int(o.get("big_blind",10)),2,100000)
	var s={"game":id,"variant":variant,"seed":seed_,"status":"playing","turn":0,"phase":"before","n":n,"button":posmod(int(o.get("button",0)),n),"blind":b,"ante":clampi(int(o.get("ante",2)),1,b),"hands":[],"deck":C.deck(seed_),"board":[],"dead":[],"stack":[],"spent":[],"street":[],"folded":[],"pending":[],"last_seen":[],"last_raise":b,"target":0,"total":0,"payouts":[],"pots":[],"show":false,"profiles":[],"draw_counts":[]}
	for i in range(n):
		var chips=o.get("chips",200)
		if chips is Array:
			if chips.size()!=n:return {}
			chips=chips[i]
		if not (chips is int or chips is float) or int(chips)!=chips or chips<=0 or chips>10000000:return {}
		chips=int(chips)
		s.total+=chips;s.stack.append(chips);s.spent.append(0);s.street.append(0);s.folded.append(false);s.pending.append(true);s.last_seen.append(-1);s.payouts.append(0);s.hands.append([]);s.draw_counts.append(-1)
		var profiles=o.get("profiles",[]);s.profiles.append(str(profiles[i]) if i<profiles.size() else str(o.get("profile","calculating")))
	for _j in range(5 if draw else 2):
		for di in range(1,n+1):s.hands[(s.button+di)%n].append(s.deck.pop_back())
	if draw:
		for i in range(n):_pay(s,i,s.ante);s.street[i]=0
		_next(s,s.button)
	else:
		var sb=int(s.button) if n==2 else (int(s.button)+1)%n;var bb=(sb+1)%n
		_pay(s,sb,maxi(1,b/2));_pay(s,bb,b);s.target=b
		_next(s,bb)
	return s

static func _pay(s:Dictionary,i:int,w:int)->void:
	var v=mini(int(s.stack[i]),maxi(w,0))
	s.stack[i]-=v;s.spent[i]+=v;s.street[i]+=v

static func _finish(s:Dictionary)->void:
	var live=[]
	for i in range(s.n):
		if not s.folded[i]:live.append(i)
	s.show=live.size()>1
	var levels=[]
	for v in s.spent:
		if v>0 and not levels.has(int(v)):levels.append(int(v))
	levels.sort()
	var prev=0
	for level in levels:
		var in_pot=[];var eligible=[]
		for i in range(s.n):
			if s.spent[i]>=level:
				in_pot.append(i)
				if not s.folded[i]:eligible.append(i)
		var amount=(level-prev)*in_pot.size();prev=level
		var winners=[]
		if in_pot.size()==1:winners=in_pot.duplicate()
		elif live.size()==1:winners=live.duplicate()
		else:
			var best=-1
			for i in eligible:
				var p=C.poker_score(s.hands[i]+s.board)
				if p>best:best=p;winners=[i]
				elif p==best:winners.append(i)
		# Folded-only excess cannot occur via legal betting; retain explicit invariant.
		assert(not winners.is_empty())
		for i in winners:s.payouts[i]+=int(amount/winners.size())
		var odd=int(amount)%winners.size()
		for d in range(1,s.n+1):
			var i=(int(s.button)+d)%int(s.n)
			if odd>0 and winners.has(i):s.payouts[i]+=1;odd-=1
		s.pots.append({"amount":amount,"eligible":eligible,"winners":winners.duplicate(),"refund":in_pot.size()==1})
	for i in range(s.n):s.stack[i]+=s.payouts[i]
	s.phase="settled";s.status="finished";s.turn=-1;s.winning_seats=[]
	for pot in s.pots:
		if not pot.refund:
			for i in pot.winners:
				if not s.winning_seats.has(i):s.winning_seats.append(i)

static func _next(s:Dictionary,after:int)->void:
	var live=0;var able=[]
	for i in range(s.n):
		if not s.folded[i]:
			live+=1
			if s.stack[i]>0:able.append(i)
	if live==1:_finish(s);return
	if s.phase=="exchange":
		for d in range(1,s.n+1):
			var i=(after+d)%int(s.n)
			if not s.folded[i] and s.draw_counts[i]<0:s.turn=i;return
		s.phase="after";_reset(s);_next(s,s.button);return
	if able.size()==1:
		var other_max=0
		for i in range(s.n):
			if i!=able[0] and not s.folded[i]:other_max=maxi(other_max,int(s.street[i]))
		s.target=other_max
	for d in range(1,s.n+1):
		var i=(after+d)%int(s.n)
		if able.has(i) and s.pending[i] and (able.size()>1 or s.street[i]<s.target):s.turn=i;return
	if s.game=="five_card_draw":
		if s.phase=="before":s.phase="exchange";_next(s,s.button)
		else:_finish(s)
		return
	if s.phase=="river":_finish(s);return
	s.dead.append(s.deck.pop_back())
	match str(s.phase):
		"before":
			for j in range(3):s.board.append(s.deck.pop_back())
			s.phase="flop"
		"flop":s.board.append(s.deck.pop_back());s.phase="turn"
		"turn":s.board.append(s.deck.pop_back());s.phase="river"
	_reset(s);_next(s,s.button)

static func _reset(s:Dictionary)->void:
	s.target=0;s.last_raise=s.blind;s.street.fill(0);s.last_seen.fill(-1);s.pending.fill(true)

static func legal(s:Dictionary,i:int)->Array:
	var a=[]
	if s.status!="playing" or i!=int(s.turn):return a
	if s.phase=="exchange":
		for mask in range(32):
			var drop=[];var names=[]
			for j in range(5):
				if bool(mask & (1<<j)):
					var c=int(s.hands[i][j]);drop.append(c);names.append(C.name_(c))
			var m=C.action("draw","Оставить руку" if mask==0 else "Обмен: "+", ".join(names))
			m.id="draw:"+str(mask);m.cards=drop;m.count=drop.size();a.append(m)
		return a
	var owed=maxi(0,int(s.target)-int(s.street[i]));var stack_=int(s.stack[i]);var mx=stack_+int(s.street[i])
	if owed>0:
		a.append(C.action("fold","Пас"))
		var call=C.action("call","Уравнять "+str(mini(owed,stack_)));call.amount=mini(owed,stack_);a.append(call)
	else:a.append(C.action("check","Чек"))
	var can_raise=false
	for j in range(s.n):
		if i!=j and not s.folded[j] and s.stack[j]>0:can_raise=true
	can_raise=can_raise and (s.last_seen[i]<0 or s.target-s.last_seen[i]>=s.last_raise)
	if can_raise and mx>s.target:
		var mn=int(s.target)+int(s.last_raise)
		if mx>=mn:
			var raise_=C.action("raise","Повысить до "+str(mn));raise_.min=mn;raise_.max=mx;raise_.amount=mn;a.append(raise_)
		var all=C.action("all_in","Олл-ин "+str(stack_));all.amount=mx;a.append(all)
	elif owed>=stack_:
		var all=C.action("all_in","Олл-ин "+str(stack_));all.amount=mx;a.append(all)
	return a

static func step(orig:Dictionary,req:Dictionary)->Dictionary:
	var i=int(orig.turn);var m={}
	for k in legal(orig,i):
		if str(req.get("id",""))==k.id and req.get("type",k.type)==k.type:m=k;break
	if m.is_empty():return C.act_bad(orig)
	var s=orig.duplicate(true)
	match m.type:
		"draw":
			for c in m.cards:s.hands[i].erase(c);s.dead.append(c)
			for j in range(m.cards.size()):s.hands[i].append(s.deck.pop_back())
			s.draw_counts[i]=m.cards.size()
		"fold":s.folded[i]=true;s.pending[i]=false
		"check":s.last_seen[i]=s.target;s.pending[i]=false
		"raise","call","all_in":
			var to=int(s.street[i])+int(m.amount) if m.type=="call" else int(m.amount)
			if m.type=="raise":
				var amount=req.get("amount",m.amount)
				if not (amount is int or amount is float) or int(amount)!=amount or amount<m.min or amount>m.max:return C.act_bad(orig)
				to=int(amount)
			_pay(s,i,to-int(s.street[i]))
			if to>s.target:
				var inc=to-int(s.target)
				if inc>=s.last_raise:s.last_raise=inc
				s.target=to
				for j in range(s.n):
					if j!=i and s.street[j]<to:s.pending[j]=true
			s.last_seen[i]=s.target;s.pending[i]=false
	_next(s,i);return C.act_ok(s)

static func view_(s:Dictionary,i:int)->Dictionary:
	var zones=[]
	for j in range(s.n):
		var known=j==i or (s.show and not s.folded[j])
		var z=C.zone("hand"+str(j),"Место "+str(j+1),s.hands[j] if known else C.hidden(s.hands[j].size()))
		z.seat=j;zones.append(z)
	if s.game=="holdem":zones.append(C.zone("board","Общие карты",s.board,"row"))
	var pot=0
	for x in s.spent:pot+=int(x)
	var extra={"seat":i,"n":s.n,"phase":s.phase,"button":s.button,"folded":s.folded.duplicate(),"stack":s.stack.duplicate(),"spent":s.spent.duplicate(),"street":s.street.duplicate(),"target":s.target,"blind":s.blind,"draw_counts":s.draw_counts.duplicate(),"profile":s.profiles[i],"pots":s.pots.duplicate(true)}
	return {"game":s.game,"variant":s.variant,"status":s.status,"turn":s.turn,"zones":zones,"actions":legal(s,i),"seat":i,"score":{"stacks":s.stack.duplicate(),"pot":0 if s.status=="finished" else pot},"extra":extra,"message":"Раздача окончена" if s.status=="finished" else "Ход: место "+str(int(s.turn)+1)}

static func valid(s:Dictionary)->bool:
	if not s.has("hands") or not C.full_deck(s.hands+[s.deck,s.dead,s.board],false):return false
	var cash=0
	for i in range(s.n):
		if s.stack[i]<0 or s.spent[i]<0 or s.street[i]<0 or s.street[i]>s.spent[i]:return false
		cash+=int(s.stack[i])+(0 if s.status=="finished" else int(s.spent[i]))
	return cash==int(s.total) and (s.status=="finished" or not legal(s,int(s.turn)).is_empty())
