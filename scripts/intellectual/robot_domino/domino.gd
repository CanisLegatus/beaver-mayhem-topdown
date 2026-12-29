extends RefCounted
const VARIANTS=["classic","kozel","sea_kozel","osel","block","all_fives"]
const TILE_PAIRS=[[0,0],[0,1],[0,2],[0,3],[0,4],[0,5],[0,6],[1,1],[1,2],[1,3],[1,4],[1,5],[1,6],[2,2],[2,3],[2,4],[2,5],[2,6],[3,3],[3,4],[3,5],[3,6],[4,4],[4,5],[4,6],[5,5],[5,6],[6,6]]
static func tiles()->Array:return TILE_PAIRS.duplicate(true)
static func pair(id:int)->Array:return TILE_PAIRS[id]
static func pips(id:int)->int:
	var t=pair(id);return t[0]+t[1]
static func shuffle(seed_:int)->Array:
	var a=range(28);var g=RandomNumberGenerator.new();g.seed=seed_
	for j in range(27,0,-1):
		var k=g.randi_range(0,j);var v=a[j];a[j]=a[k];a[k]=v
	return a
static func init(variant:String,seed_:int,o:Dictionary)->Dictionary:
	if not variant in VARIANTS:return {}
	var n=clampi(int(o.get("players",2)),2,4)
	if variant in ["kozel","sea_kozel","osel"] and n==3:n=4
	var teams=n==4 and variant in ["kozel","sea_kozel","osel","all_fives"]
	var score=[];score.resize(2 if teams else n);score.fill(0)
	var profiles=[]
	for i in range(n):profiles.append("zhuchka" if i==1 and bool(o.get("zhuchka",false)) else ["player","calculating","aggressive","cautious"][i])
	var s={"game":"domino","variant":variant,"seed":seed_,"difficulty":clampi(int(o.get("difficulty",2)),1,3),"status":"playing","turn":0,"n":n,"teams":teams,"scores":score,"hand_scores":score.duplicate(),"round":0,"limit":int(o.get("limit",101 if variant=="kozel" else 125 if variant=="sea_kozel" else 100)),"profiles":profiles,"points":0,"lead_next":-1,"on_hundred":-1,"remembered":score.duplicate(),"winning_seats":[]}
	_deal(s)
	# Printed exercises recreate a reachable position by replaying only legal
	# moves from the original shuffled deal. No direct mutation of hidden cards.
	if o.has("lesson"):
		if String(o.lesson)!=variant:return {}
		var data=JSON.parse_string(FileAccess.get_file_as_string("res://assets/intellectual/robot_domino/domino_exercises.json"))
		if not data is Dictionary or not data.has(variant):return {}
		var lesson:Dictionary=data[variant]
		if seed_!=int(lesson.seed) or n!=int(lesson.players):return {}
		for move:Dictionary in lesson.prefix:
			var res=apply(s,move)
			if not res.ok:return {}
			s=res.state
		if s.turn!=0 or s.status!="playing" or s.phase!="play" or not valid(s):return {}
	return s
static func _deal(s:Dictionary):
	s.round+=1;s.on_hundred=-1;s.hands=[];s.bone=shuffle(int(s.seed)+int(s.round)*8719);s.chain=[];s.ends=[];s.last=[];s.passed=[];s.spinner=-1;s.spinner_pending=[];s.spinner_arms=false;s.pass_count=0;s.phase="play";s.status="playing";s.hand_scores.fill(0)
	for i in range(s.n):
		var h=[]
		for j in range((9 if s.n==2 else 7 if s.n==3 else 5) if s.variant=="all_fives" else (7 if s.n in [2,4] else 5)):h.append(s.bone.pop_back())
		s.hands.append(h);s.passed.append([])
	var priority=-1
	for i in range(s.n):
		for c in s.hands[i]:
			var p=pair(c);var pr=50+p[0] if p[0]==p[1] else pips(c)
			if s.variant in ["kozel","sea_kozel"] and p[0]==p[1]:pr=56-p[0]
			if pr>priority:priority=pr;s.turn=i;s.opening=c
	if s.lead_next>=0:s.turn=s.lead_next;s.opening=s.hands[s.turn][0]
static func team(s:Dictionary,i:int)->int:return i%2 if s.teams else i
static func _sum(hand:Array)->int:
	var t=0
	for c in hand:t+=pips(int(c))
	return t
static func _draw_game(s:Dictionary)->bool:return s.variant in ["classic","all_fives","kozel","sea_kozel","osel"]
static func _cross(s:Dictionary)->bool:return s.variant in ["osel","all_fives"]
static func action(t:String,caption:String,tile:int=-1,side:int=-1)->Dictionary:return {"type":t,"id":t+":"+str(tile)+":"+str(side),"label":caption,"tile":tile,"side":side}
static func legal_actions(s:Dictionary,i:int=0)->Array:
	if s.status!="playing" or s.turn!=i:return []
	if s.phase=="settled":return [action("next_round","Следующая сдача")]
	var a=[]
	if s.chain.is_empty():
		if s.variant in ["all_fives","block","classic"] or s.round>1:
			for tile in s.hands[i]:a.append(action("place","Начать "+str(pair(tile)),tile,-1))
		else:
			var tile=int(s.opening);a.append(action("place","Начать "+str(pair(tile)),tile,-1))
		return a
	for c in s.hands[i]:
		var p=pair(c)
		for j in range(s.ends.size()):
			if int(s.ends[j])>=0 and s.ends[j] in p:a.append(action("place","Положить "+str(p)+" · край "+str(j+1),c,j))
	if s.variant=="osel":
		var extra=[]
		for m in a:
			if m.type=="place" and pair(m.tile)[0]==pair(m.tile)[1]:
				var closed=m.duplicate(true);closed.closed=true;closed.id+=":closed";closed.label+=" (закрыть)";extra.append(closed)
		a.append_array(extra)
	if s.variant in ["sea_kozel","osel"] and a.size()>1:
		# Multiple legal doubles on distinct branches in one turn.
		var doubles=a.filter(func(m):return m.side>=0 and not m.get("closed",false) and pair(m.tile)[0]==pair(m.tile)[1])
		for mask in range(1,1<<mini(doubles.size(),8)):
			var picks=[];var used_tiles=[];var used_sides=[]
			for z in range(mini(doubles.size(),8)):
				if mask & (1<<z):
					var m=doubles[z]
					if not used_tiles.has(m.tile) and not used_sides.has(m.side):picks.append(m);used_tiles.append(m.tile);used_sides.append(m.side)
			if picks.size()>=2:
				var m=action("multi","Развесить дубли");m.id="multi:"+str(used_tiles)+":"+str(used_sides);m.moves=picks
				if not a.any(func(q):return q.id==m.id):a.append(m)
				if s.variant=="osel":
					for mask_closed in range(1,1<<picks.size()):
						var edited=m.duplicate(true);edited.id+=":closed"+str(mask_closed)
						for k in range(picks.size()):
							if mask_closed & (1<<k):edited.moves[k].closed=true
						edited.label+=" · закрытые "+str(mask_closed)
						a.append(edited)
	if a.is_empty():
		a.append(action("draw","Взять с базара") if _draw_game(s) and not s.bone.is_empty() else action("pass","Пропустить"))
	return a
static func _live_points(s:Dictionary)->int:
	var x=0
	for i in range(s.ends.size()):
		if int(s.ends[i])>=0 and not s.spinner_pending.has(i) and (i<2 or s.chain.any(func(row):return row.side==i)):x+=int(s.ends[i])*(2 if s.last[i] else 1)
	if s.spinner>=0 and not s.spinner_pending.is_empty():x+=pips(s.chain[s.spinner].tile)
	if s.chain.size()==1:return pips(s.chain[0].tile)
	return x
static func _settle(s:Dictionary,won:int):
	var n=s.scores.size();var counts=[];counts.resize(n);counts.fill(0)
	for i in range(s.n):
		var value=_sum(s.hands[i])
		if s.variant=="sea_kozel":
			var hand:Array=s.hands[i]
			if hand==[0]:value=25
			elif hand==[27]:value=50
			elif hand.size()==2 and hand.has(0) and hand.has(27):value=75
		counts[team(s,i)]+=value
	var winner=team(s,won) if won>=0 else counts.find(counts.min())
	if won<0 and counts.count(counts.min())>1:
		s.phase="settled";s.hand_winner=-1;s.lead_next=-1;return
	var others=0
	for j in range(n):
		if j!=winner:others+=int(counts[j])
	s.hand_winner=winner;s.lead_next=won if won>=0 else winner
	match s.variant:
		"kozel","osel":
			for j in range(n):
				if j==winner:s.remembered[j]=0;continue
				var penalty=int(counts[j])+int(s.remembered[j])
				if s.scores[j]>0 or penalty>=13:s.scores[j]+=penalty;s.remembered[j]=0
				else:s.remembered[j]=penalty
		"sea_kozel":
			var last_special=won>=0 and int(s.chain.back().tile) in [0,27]
			var gain=others if won>=0 else maxi(0,others-int(counts[winner]))
			if s.on_hundred>=0:
				if winner==s.on_hundred:s.scores[winner]=s.limit
				else:s.scores[s.on_hundred]=0
			if last_special:s.scores.fill(0);s.scores[winner]=s.limit;gain=0
			if gain>=25:
				var previous=-1
				for j in range(n):
					if s.scores[j]>0:previous=j
				if previous>=0 and previous!=winner:s.scores.fill(0)
				s.scores[winner]+=gain
		"all_fives":s.scores[winner]+=roundi(float(others)/5.)*5
		"classic","block":s.scores[winner]+=maxi(0,others-int(counts[winner]))
	s.hand_scores=counts
	if s.scores.max()>=s.limit:
		s.status="finished";s.turn=-1
		var winner_score=s.scores.min() if s.variant in ["kozel","osel"] else s.scores.max()
		for i in range(s.n):
			if s.scores[team(s,i)]==winner_score:s.winning_seats.append(i)
	else:s.phase="settled";s.turn=won if won>=0 else (winner if not s.teams else winner)
static func apply(s0:Dictionary,req:Dictionary)->Dictionary:
	var m={}
	for a in legal_actions(s0,int(s0.turn)):
		if a.id==req.get("id","") and a.type==req.get("type",""):m=a;break
	if m.is_empty():return {"ok":false,"state":s0,"error":"Недопустимый ход"}
	var s=s0.duplicate(true);var i=int(s.turn)
	match m.type:
		"next_round":_deal(s)
		"draw":
			for x in s.ends:
				if not s.passed[i].has(x):s.passed[i].append(x)
			s.hands[i].append(s.bone.pop_back())
			# Drawn tile can cover rank believed missing, so past absence is no longer definitive.
			s.passed[i]=[]
		"pass":
			for x in s.ends:
				if not s.passed[i].has(x):s.passed[i].append(x)
			s.pass_count+=1
			if s.pass_count>=s.n:_settle(s,-1)
			else:s.turn=(i+1)%int(s.n)
		"place","multi":
			if s.variant=="sea_kozel" and s.chain.is_empty() and int(m.tile)==27 and int(s.scores[team(s,i)])>0:s.on_hundred=team(s,i)
			for move_ in m.get("moves",[m]):_place(s,move_,i)
			if s.variant=="all_fives":
				var pts=_live_points(s)
				if pts%5==0:s.scores[team(s,i)]+=pts
			if s.hands[i].is_empty():_settle(s,i)
			elif s.ends.all(func(v):return v<0):_settle(s,-1)
			elif s.variant=="all_fives" and s.scores[team(s,i)]>=s.limit:
				s.winning_seats=[]
				for j in range(s.n):
					if team(s,j)==team(s,i):s.winning_seats.append(j)
				s.status="finished";s.turn=-1
			else:s.turn=(i+1)%int(s.n)
	return {"ok":true,"state":s,"error":""}
static func _place(s:Dictionary,m:Dictionary,i:int):
	var t=pair(int(m.tile));s.hands[i].erase(m.tile);s.pass_count=0;var double_:bool=t[0]==t[1]
	if s.chain.is_empty():
		s.ends=[t[0],t[1]];s.last=[false,false]
		s.chain.append({"tile":m.tile,"side":-1,"match":-1,"open":t[1],"seat":i})
		if double_ and _cross(s):s.spinner=0;s.spinner_pending=[0,1]
	else:
		var side=int(m.side);var hit=int(s.ends[side]);var exposed=int(t[1]) if t[0]==hit else int(t[0])
		s.ends[side]=exposed;s.last[side]=double_
		s.chain.append({"tile":m.tile,"side":side,"match":hit,"open":exposed,"seat":i})
		if s.spinner_pending.has(side):s.spinner_pending.erase(side)
		if double_ and _cross(s) and s.spinner<0:
			s.spinner=s.chain.size()-1;s.spinner_pending=[side]
	if s.spinner>=0 and not s.spinner_arms and (s.variant=="osel" or s.spinner_pending.is_empty()):
		var p=pair(s.chain[s.spinner].tile);s.ends.append_array([p[0],p[0]]);s.last.append_array([false,false]);s.spinner_arms=true
	if bool(m.get("closed",false)):
		var closed_side=int(m.side)
		if closed_side>=0:s.ends[closed_side]=-1
		else:s.ends[0]=-1;s.ends[1]=-1
		s.chain.back().closed=true
static func view(s:Dictionary,i:int)->Dictionary:
	var hands=[]
	for j in range(s.n):
		if i==j:hands.append(s.hands[j].duplicate())
		else:
			var hidden=[];hidden.resize(s.hands[j].size());hidden.fill(-1);hands.append(hidden)
	var data={"game":"domino","variant":s.variant,"status":s.status,"turn":s.turn,"seat":i,"hands":hands,"spinner":s.spinner,"spinner_pending":s.spinner_pending.duplicate(),"spinner_arms":s.spinner_arms,"difficulty":clampi(int(s.get("difficulty",2)),1,3),"winning_seats":s.winning_seats.duplicate(),"winner_team":team(s,int(s.winning_seats[0])) if not s.winning_seats.is_empty() else -1,"player_count":s.n,"bone_count":s.bone.size(),"ends":s.ends.duplicate(),"last":s.last.duplicate(),"chain":s.chain.duplicate(true),"scores":s.scores.duplicate(),"hand_scores":s.hand_scores.duplicate(),"teams":s.teams,"profile":s.profiles[i],"passed":s.passed.duplicate(true),"round":s.round,"phase":s.phase,"actions":legal_actions(s,i),"message":"Домино · сдача "+str(s.round)}
	return data
static func valid(s:Dictionary)->bool:
	if s.has("difficulty") and int(s.difficulty) not in [1,2,3]:return false
	var seen={}
	for group in s.hands+[s.bone]:
		for c in group:
			if int(c)<0 or int(c)>27 or seen.has(int(c)):return false
			seen[int(c)]=true
	for row in s.chain:
		if seen.has(int(row.tile)):return false
		seen[int(row.tile)]=true
	return seen.size()==28 and (s.status=="finished" or not legal_actions(s,int(s.turn)).is_empty())
static func ai(o:Dictionary,seed_:int)->Dictionary:
	var actions:Array=o.actions
	if actions.is_empty():return {}
	var g=RandomNumberGenerator.new();g.seed=seed_
	var difficulty:=clampi(int(o.get("difficulty",2)),1,3)
	if difficulty==1:return actions[g.randi_range(0,actions.size()-1)]
	if difficulty==3:return _advanced(o,g)
	var own:Array=o.hands[o.seat];var known=own.duplicate()
	for r in o.chain:known.append(r.tile)
	var best=-INF;var pick=actions[0]
	for a in actions:
		if a.type=="multi":return a
		if a.type!="place":return a
		var t=pair(a.tile);var v=float(pips(a.tile))*.45
		if a.side>=0:
			var exposed=int(t[1]) if t[0]==o.ends[a.side] else int(t[0])
			var support=0;var unknown=0
			for c in range(28):
				if c!=a.tile and exposed in pair(c):
					if own.has(c):support+=1
					elif not known.has(c):unknown+=1
			v+=support*2.-unknown*.25
			var enemy=(int(o.seat)+1)%o.hands.size()
			if exposed in o.passed[enemy]:v+=4
			if o.variant=="all_fives":
				var sum_=0
				for j in range(o.ends.size()):sum_+=exposed*(2 if t[0]==t[1] else 1) if j==a.side else int(o.ends[j])*(2 if o.last[j] else 1)
				if sum_%5==0:v+=sum_
		if o.profile=="zhuchka":v+=g.randf_range(-2.,2.)
		if o.profile=="aggressive":v+=pips(a.tile)*.6
		if v>best:best=v;pick=a
	return pick

# Expected chance of obtaining at least one playable domino from the unseen
# population, conditional only on a public pass. No opponent tiles are read.
static func _possible_chance(unseen:Array,absent:Array,ends:Array,count:int)->Dictionary:
	var total=0;var hits=0;var total_pips=0
	for tile:int in unseen:
		var face=pair(tile)
		if absent.has(face[0]) or absent.has(face[1]):continue
		total+=1;total_pips+=face[0]+face[1]
		if ends.has(face[0]) or ends.has(face[1]):hits+=1
	if count<=0:return {"chance":0.0,"expected":0.0}
	if total==0:return {"chance":0.0,"expected":0.0}
	var no_hit:=1.0;var take:=mini(count,total)
	for k in range(take):
		no_hit*=maxf(0.,float(total-hits-k))/float(total-k)
	return {"chance":1.-no_hit,"expected":float(total_pips)*take/float(total)}

static func _advanced(o:Dictionary,g:RandomNumberGenerator)->Dictionary:
	var seat:int=o.seat;var own:Array=o.hands[seat]
	var known:=own.duplicate()
	for row:Dictionary in o.chain:known.append(row.tile)
	var unseen:Array=[]
	for tile in range(28):
		if not known.has(tile):unseen.append(tile)
	var best:=-INF;var picked:Dictionary=o.actions[0]
	for a:Dictionary in o.actions:
		if a.type not in ["place","multi"]:return a
		# The same public board transition as play, with only our own known hand.
		# No sampling or reconstruction of individual hidden hands.
		var b={"variant":o.variant,"hands":[own.duplicate()],"chain":o.chain.duplicate(true),
			"ends":o.ends.duplicate(),"last":o.last.duplicate(),"pass_count":0,
			"spinner":o.spinner,"spinner_pending":o.get("spinner_pending",[]).duplicate(),
			"spinner_arms":bool(o.get("spinner_arms",false))}
		for move:Dictionary in a.get("moves",[a]):_place(b,move,0)
		var remaining:Array=b.hands[0]
		if remaining.is_empty():return a
		var discarded:=_sum(own)-_sum(remaining)
		var ends:Array=b.ends.filter(func(x):return int(x)>=0)
		var support=0;var next_release=0
		for x:int in remaining:
			var p=pair(x)
			if ends.has(p[0]) or ends.has(p[1]):
				support+=1;next_release=maxi(next_release,p[0]+p[1])
		var value:=float(discarded)*(.8 if o.variant in ["kozel","osel"] else .6)
		value+=float(support)*1.8+float(next_release)*.25
		if support==0:value-=2.0+float(remaining.size())*.3
		if o.variant=="all_fives":
			var live:=_live_points(b)
			if live%5==0:value+=float(live)*2.0
		var own_pips:=_sum(remaining);var enemy_risk:=0.0
		for offset in range(1,o.hands.size()):
			var other:int=(seat+offset)%int(o.hands.size())
			var count:int=o.hands[other].size() # public tile count only
			var stats:=_possible_chance(unseen,o.passed[other],ends,count)
			var partner:bool=bool(o.teams) and other%2==seat%2
			var weight:=1.0 if offset==1 else .48
			# With one tile, a playable hand is far more dangerous (or useful to a partner).
			if count==1:weight*=2.0
			if partner:value+=float(stats.chance)*weight*7.0
			else:
				value+=(1.0-float(stats.chance))*weight*7.0
				enemy_risk+=float(stats.expected)
		if ends.is_empty() and not o.teams and own_pips>enemy_risk:value-=15.0
		if o.profile=="aggressive":value+=float(discarded)*.3
		if o.profile=="cautious":value+=float(support)*.6
		if o.profile=="zhuchka":value+=g.randf_range(-.8,.8)
		value+=g.randf_range(0.,.0001)
		if value>best:best=value;picked=a
	return picked
