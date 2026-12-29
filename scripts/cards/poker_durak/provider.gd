extends RefCounted
const C=preload("res://scripts/cards/poker_durak/core.gd")
const P=preload("res://scripts/cards/poker_durak/poker.gd")
const D=preload("res://scripts/cards/poker_durak/durak.gd")
const FoolFish=preload("res://scripts/cards/poker_durak/foolfish_observer.gd")
const META={
	"holdem":["Техасский холдем","Безлимитный","2–9",52,"Две закрытые карты, пять общих и четыре круга торговли.",4,5,4],
	"five_card_draw":["Пятикарточный покер","С обменом","2–5",52,"Закрытая пятёрка и один обмен между двумя кругами торговли.",3,4,4],
	"durak":["Подкидной дурак","Подкидной","2–6",36,"Атакуй, отбивайся и подкидывай достоинства со стола.",2,12,3],
	"transfer_durak":["Переводной дурак","Переводной","2–6",36,"Переведи непокрытую атаку следующему игроку.",3,12,3]
}

static func games()->Array:
	var a=[]
	for id in META:
		var v=META[id]
		a.append({"id":id,"title":v[0],"variants":[{"id":"standard","title":v[1]}],"players":4 if _poker(id) else 3,"players_min":2,"players_max":9 if id=="holdem" else (5 if id=="five_card_draw" else 6),"player_range":v[2],"deck_sizes":[v[3]],"description":v[4],"difficulty":v[5],"minutes":v[6],"luck":v[7]})
	return a

static func new_game(id:String,variant:String,seed_:int,options:Dictionary={})->Dictionary:
	if not META.has(id) or variant!="standard":return {}
	return P.init(id,variant,seed_,options) if _poker(id) else D.init(id,variant,seed_,options)

static func _poker(id:String)->bool:return id=="holdem" or id=="five_card_draw"

# JSON.parse_string restores numbers as floats; card value membership is type-sensitive.
static func restore_numbers(v):
	if v is float:return int(v)
	if v is Array:
		var result=[]
		for x in v:result.append(restore_numbers(x))
		return result
	if v is Dictionary:
		var result={}
		for k in v:result[k]=restore_numbers(v[k])
		return result
	return v

static func _normal(s:Dictionary)->Dictionary:
	return restore_numbers(s) if s.get("n") is float else s

static func legal_actions(s:Dictionary,seat:int=0)->Array:
	s=_normal(s)
	return P.legal(s,seat) if _poker(s.game) else D.legal(s,seat)

static func apply_action(s:Dictionary,a:Dictionary)->Dictionary:
	s=_normal(s)
	if a.has("seat") and a.seat!=s.turn:return C.act_bad(s)
	return P.step(s,a) if _poker(s.game) else D.step(s,a)

static func view(s:Dictionary,seat:int=0)->Dictionary:
	s=_normal(s)
	if seat<0 or seat>=s.n:return {}
	return P.view_(s,seat) if _poker(s.game) else D.view_(s,seat)

static func validate(s:Dictionary)->bool:
	s=_normal(s)
	if not META.has(s.get("game","")):return false
	return P.valid(s) if _poker(s.game) else D.valid(s)

static func ai_action(o:Dictionary,seed_:int)->Dictionary:
	var actions:Array=o.get("actions",[])
	if actions.is_empty():return {}
	var g=RandomNumberGenerator.new();g.seed=seed_
	var e:Dictionary=o.extra;var own:Array=o.zones[e.seat].cards
	if e.profile=="novice" and g.randf()<0.16:return actions[g.randi_range(0,actions.size()-1)]
	if not _poker(o.game):
		var best=-INF;var pick={}
		for a in actions:
			var v=float(a.card);var rv=C.rank_(int(v)) if v>=0 else 0
			var weight=16-rv if v>=0 else 0
			if v>=0 and int(v)/13==e.trump:weight-=8 if e.stock>0 else 2
			match a.type:
				"transfer":weight+=5
				"take":weight=-5 if e.stock>0 else -15
				"pass":weight=2 if e.profile=="cautious" else -2
				"attack":
					if own.filter(func(x):return C.rank_(x)==rv).size()>1:weight+=2
					if e.profile=="aggressive":weight+=3
			if v>=0 and a.type in ["attack","transfer"]:
				for visible in e.known[e.defender]:
					if D.beats(int(visible),int(v),int(e.trump)) and e.profile in ["pro","calculating"]:weight-=2.2
				match str(e.profile):
					"pro":
						if e.stock==0:weight+=4*int(a.get("count",1))
						if e.stock>0 and int(v)/13==e.trump:weight-=3
					"risk_taking":
						if e.phase=="take":weight+=5
						if a.type=="transfer":weight+=2
					"aggressive":weight+=2*int(a.get("count",1))
					"cautious":
						if int(v)/13==e.trump:weight-=4
					"novice":weight+=g.randf_range(-4,4)
			var noisy=weight+g.randf_range(-1,1)
			if noisy>best:best=noisy;pick=a
		return pick
	if e.phase=="exchange":
		var chosen=_draw_choice(own)
		for a in actions:
			if a.cards==chosen:return a
		return actions[0]
	var board=[]
	for z in o.zones:
		if z.id=="board":board=z.cards
	var unknown=[]
	for c in range(52):
		if not own.has(c) and not board.has(c):unknown.append(c)
	var active=0
	for f in e.folded:
		if not f:active+=1
	var wins=0.0;var trials=24 if e.profile!="pro" else 48
	for k in range(trials):
		var pool=unknown.duplicate()
		var common=board.duplicate()
		if o.game=="holdem":
			while common.size()<5:common.append(_pop_random(pool,g))
		var player=C.poker_score(own+common);var ties=1;var beaten=false
		for j in range(active-1):
			var other=common.duplicate()
			for q in range(2 if o.game=="holdem" else 5):other.append(_pop_random(pool,g))
			var sc=C.poker_score(other)
			if sc>player:beaten=true;break
			if sc==player:ties+=1
		if not beaten:wins+=1.0/ties
	var eq=wins/trials
	var pot=0
	for x in e.spent:pot+=int(x)
	var owed=mini(int(e.stack[e.seat]),maxi(0,int(e.target)-int(e.street[e.seat])))
	var odds=float(owed)/maxi(1,pot+owed)
	var aggression={"aggressive":0.76,"cautious":0.25,"calculating":0.48,"risk_taking":0.89,"novice":0.37,"pro":0.58}.get(e.profile,0.5)
	var bluff=g.randf()<0.17*aggression
	var raise_=null;var normal=null;var fold=null;var all=null
	for a in actions:
		match a.type:
			"check","call":normal=a
			"raise":raise_=a
			"fold":fold=a
			"all_in":all=a
	if (eq>0.62-0.18*aggression or bluff) and (raise_!=null or all!=null):
		if raise_==null:return all
		var m=raise_.duplicate();m.amount=clampi(int(e.target)+int(maxi(int(e.blind),pot)*(0.35+aggression*g.randf())),int(m.min),int(m.max))
		return m
	if normal!=null and (owed==0 or eq+0.12*aggression>=odds):return normal
	return fold if fold!=null else actions[0]

static func _pop_random(pool:Array,g:RandomNumberGenerator)->int:
	var i=g.randi_range(0,pool.size()-1);var c=int(pool[i]);pool[i]=pool.back();pool.pop_back();return c

static func _draw_choice(hand:Array)->Array:
	var score=C.poker_score(hand);var cat=int(score/759375)
	if cat>=4:return []
	var keep=[]
	if cat>0:
		for c in hand:
			if hand.filter(func(x):return C.rank_(int(x))==C.rank_(int(c))).size()>1:keep.append(c)
	else:
		for su in range(4):
			var f=hand.filter(func(x):return int(x)/13==su)
			if f.size()==4:keep=f;break
		if keep.is_empty():
			for hi in range(14,4,-1):
				var r=[]
				for c in hand:
					var v=C.rank_(int(c))
					if (v<=hi and v>=hi-4) or (hi==5 and v==14):r.append(c)
				if r.size()==4:keep=r;break
		if keep.is_empty():
			for c in hand:
				if C.rank_(int(c))>=12:keep.append(c)
	return hand.filter(func(x):return not keep.has(x))
