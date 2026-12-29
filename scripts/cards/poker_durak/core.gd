extends RefCounted

const PROFILES=["aggressive","cautious","calculating","risk_taking","novice","pro"]
const RANKS=["Т","2","3","4","5","6","7","8","9","10","В","Д","К"]
const SUITS=["♠","♥","♣","♦"]

static func rank_(c:int)->int:
	var r=c%13+1
	return 14 if r==1 else r

static func name_(c:int)->String:
	return str(RANKS[c%13])+str(SUITS[c/13])

const Deck=preload("res://scripts/cards/shared/deck.gd")
static func deck(seed_:int,short_:bool=false)->Array:
	return Array(Deck.shuffled(36 if short_ else 52,seed_))

static func action(t:String,label:String,card:int=-1,from_:String="",to_:String="")->Dictionary:
	return {"type":t,"id":t+":"+str(card)+":"+to_,"label":label,"card":card,"from":from_,"to":to_,"count":1}

static func zone(id:String,label:String,cards:Array,layout:String="fan")->Dictionary:
	return {"id":id,"label":label,"cards":cards.duplicate(),"layout":layout}

static func hidden(n:int)->Array:
	var a=[];a.resize(n);a.fill(-1);return a

static func full_deck(groups:Array,short_:bool)->bool:
	var seen={}
	for group in groups:
		for val in group:
			var c=int(val)
			if val!=c or c<0 or c>51 or (short_ and rank_(c)<6) or seen.has(c):return false
			seen[c]=true
	return seen.size()==(36 if short_ else 52)

# Scores are base-15 encodings of category followed by lexicographic kickers.
# Direct evaluation of best five of 5–7; equivalent to max over all five-card subsets.
static func poker_score(hand:Array)->int:
	var ranks=[];ranks.resize(15);ranks.fill(0)
	var suited=[[],[],[],[]]
	for v in hand:
		var c=int(v);var r=rank_(c);ranks[r]+=1;suited[c/13].append(r)
	var ordered=[];var quads=[];var trips=[];var pairs=[]
	for r in range(14,1,-1):
		if ranks[r]>0:ordered.append(r)
		if ranks[r]>=4:quads.append(r)
		if ranks[r]>=3:trips.append(r)
		if ranks[r]>=2:pairs.append(r)
	var fl=[]
	for su in suited:
		if su.size()>=5:fl=su.duplicate();fl.sort();fl.reverse();break
	var st=_straight(ordered);var sf=_straight(fl)
	if sf>0:return pack_(8,[sf])
	if quads:
		var q=int(quads[0]);ordered.erase(q);return pack_(7,[q,ordered[0]])
	if trips and pairs.size()>=2:
		var t=int(trips[0]);pairs.erase(t);return pack_(6,[t,pairs[0]])
	if fl:return pack_(5,fl.slice(0,5))
	if st>0:return pack_(4,[st])
	if trips:
		var t=int(trips[0]);ordered.erase(t);return pack_(3,[t]+ordered.slice(0,2))
	if pairs.size()>=2:
		var p=int(pairs[0]);var p2=int(pairs[1]);ordered.erase(p);ordered.erase(p2)
		return pack_(2,[p,p2,ordered[0]])
	if pairs:
		var p=int(pairs[0]);ordered.erase(p);return pack_(1,[p]+ordered.slice(0,3))
	return pack_(0,ordered.slice(0,5))

static func _straight(a:Array)->int:
	for h in range(14,4,-1):
		var ok=true
		for k in range(5):
			var r=h-k
			if not a.has(14 if r==1 else r):ok=false;break
		if ok:return h
	return 0

static func pack_(cat:int,vals:Array)->int:
	var x=cat
	for k in range(5):x=15*x+(int(vals[k]) if k<vals.size() else 0)
	return x

static func act_ok(s:Dictionary)->Dictionary:return {"ok":true,"state":s,"error":""}
static func act_bad(s:Dictionary)->Dictionary:return {"ok":false,"state":s,"error":"Недопустимое действие"}
