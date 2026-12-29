extends RefCounted

# Physical card IDs are preserved even in Spider with repeated visible suits.
const IDS = ["klondike","freecell","spider","yukon"]
const NAMES = ["Косынка","Свободная ячейка","Паук","Юкон"]
const VARIANTS = [["draw1","draw3"],["classic"],["1suit","2suit","4suit"],["classic"]]
const VT = [["По одной","По три"],["Классика"],["Одна масть","Две масти","Четыре масти"],["Классика"]]
const DESC = ["Раскройте семь колонн и разберите талон.","Все карты известны. Планируйте перенос через четыре свободных места.","Соберите восемь одномастных серий от короля до туза.","Перемещайте открытый хвост колонки, даже если его карты не упорядочены."]
const Deck = preload("res://scripts/cards/shared/deck.gd")
const CERT = preload("res://scripts/cards/classic/certificates.gd")

static func games()->Array:
	var result=[]
	for i in IDS.size():
		var v=[]
		for j in VARIANTS[i].size(): v.append({"id":VARIANTS[i][j],"title":VT[i][j]})
		result.append({"id":IDS[i],"title":NAMES[i],"variants":v,"players":1,"deck_sizes":[104 if i==2 else 52],"description":DESC[i],"difficulty":[2,3,4,4][i],"minutes":[10,14,24,16][i],"luck":[3,1,3,3][i]})
	return result

static func face_id(game:String,variant:String,card:int)->int:
	if card<0:return -1
	if game!="spider":return card%52
	var suits:int={"1suit":1,"2suit":2,"4suit":4}.get(variant,4)
	return (int(card/13)%suits)*13+card%13

static func _s(s,c)->int:return int(face_id(s.game,s.variant,c)/13)
static func _r(c)->int:return int(c)%13+1
static func _alt(s,a,b)->bool:return _s(s,a)%2!=_s(s,b)%2
static func _name(s,c)->String:
	var n=face_id(s.game,s.variant,c)
	return ["Т","2","3","4","5","6","7","8","9","10","В","Д","К"][n%13]+["♠","♥","♣","♦"][int(n/13)]
static func new_game(id:String,variant:String,seed:int,options:Dictionary={})->Dictionary:
	var k=IDS.find(id)
	if k<0 or not variant in VARIANTS[k]:return {}
	var mode=options.get("mode","random")
	if mode=="replay":mode=options.get("original_mode","random")
	var n=104 if id=="spider" else 52
	var cols=10 if id=="spider" else (8 if id=="freecell" else 7)
	var base={"game":id,"variant":variant,"seed":seed,"turn":0,"status":"playing","moves":0,"mode":mode,"rules_version":1,"zones":{},"hidden":{},"score":0}
	var z:Dictionary=base.zones
	var deck:Array=Deck.shuffled(n,seed)
	var rng=RandomNumberGenerator.new();rng.seed=seed
	for i in cols:
		var key="t"+str(i)
		var h=i
		var amount=i+1
		match id:
			"freecell":h=0;amount=7 if i<4 else 6
			"spider":amount=6 if i<4 else 5;h=amount-1
			"yukon":amount=1 if i==0 else i+5
		z[key]=deck.slice(0,amount);deck=deck.slice(amount);base.hidden[key]=h
	if id in ["spider","klondike"]:z["stock"]=deck; base.hidden.stock=deck.size()
	if id=="klondike":z["waste"]=[]
	for i in (8 if id=="spider" else 4):z["f"+str(i)]=[]
	if id=="freecell":
		for i in 4:z["c"+str(i)]=[]
	if mode=="solvable":
		if id=="freecell":return _bank_opening(base)
		if id!="spider":return _shuffled_certificate(base)
		rng.seed=posmod(seed,128)
		return CERT.construct(base,rng)
	if legal_actions(base).is_empty():base.status="lost"
	return base

static func _act(kind,f,t,num,c,label)->Dictionary:
	return {"type":kind,"from":f,"to":t,"count":num,"card":c,"id":"%s:%s:%s:%s:%s"%[kind,f,t,num,c],"label":label}

static func _group(s,src:String,pos:int)->bool:
	var pile=s.zones[src]
	if pos<int(s.hidden.get(src,0)):return false
	if s.game=="yukon":return true
	for j in range(pos+1,pile.size()):
		if _r(pile[j-1])!=_r(pile[j])+1:return false
		if s.game=="spider":
			if _s(s,pile[j-1])!=_s(s,pile[j]):return false
		elif not _alt(s,pile[j-1],pile[j]):return false
	return true

static func legal_actions(s:Dictionary,seat:int=0)->Array:
	var out=[]
	if s.get("status","")!="playing" or seat!=0:return out
	var z=s.zones
	var tabs=[];var cells=[];var sources=[];var emptyc=0;var emptyt=0
	for key in z:
		if key.begins_with("t"):
			tabs.append(key);sources.append(key)
			if z[key].is_empty():emptyt+=1
		elif key.begins_with("c"):
			cells.append(key);sources.append(key)
			if z[key].is_empty():emptyc+=1
		elif key=="waste" or (s.game=="klondike" and key.begins_with("f")):sources.append(key)
	if s.game=="klondike":
		if not z.stock.is_empty():
			out.append(_act("draw","stock","waste",mini(z.stock.size(),3 if s.variant=="draw3" else 1),-1,"Открыть талон"))
		elif not z.waste.is_empty():
			out.append(_act("recycle","waste","stock",z.waste.size(),-1,"Перевернуть сброс"))
	if s.game=="spider" and z.stock.size()>=10 and emptyt==0:out.append(_act("deal","stock","tableau",10,-1,"Раздать ряд"))
	for key in sources:
		var p=z[key]
		if p.is_empty():continue
		var tab=key.begins_with("t")
		for pos in range(p.size()-1,-1,-1):
			if pos<p.size()-1 and not tab:break
			if tab and not _group(s,key,pos):break
			var c=int(p[pos]);var count=p.size()-pos
			if count==1 and s.game!="spider" and not key.begins_with("f"):
				var dest="f"+str(_s(s,c))
				if z[dest].size()+1==_r(c):
					out.append(_act("move",key,dest,1,c,"На базу: "+_name(s,c)))
			if count==1 and not key.begins_with("c"):
				for cell in cells:
					if z[cell].is_empty():out.append(_act("move",key,cell,1,c,"В ячейку: "+_name(s,c)))
			for dest in tabs:
				if key==dest:continue
				var target=z[dest]
				if target.is_empty():
					if s.game in ["klondike","yukon"] and _r(c)!=13:continue
				else:
					var d=target.back()
					if _r(d)!=_r(c)+1:continue
					if s.game!="spider" and not _alt(s,d,c):continue
				if s.game=="freecell" and count>(emptyc+1)*(1<<(emptyt-(1 if target.is_empty() else 0))):continue
				out.append(_act("move",key,dest,count,c,"%s → %s"%[_name(s,c),dest]))
		if s.game=="freecell" and key.begins_with("c"):
			for cell in cells:
				if z[cell].is_empty():out.append(_act("move",key,cell,1,p.back(),"Переложить в ячейку"))
	return out

static func _uncover(s,key):
	var p=s.zones[key]
	if not p.is_empty() and int(s.hidden.get(key,0))>=p.size():s.hidden[key]=p.size()-1

static func _collect(s):
	for i in 10:
		var key="t"+str(i);var p=s.zones[key]
		while p.size()>=13 and _r(p.back())==1 and _r(p[p.size()-13])==13 and _group(s,key,p.size()-13):
			for j in 8:
				var goal="f"+str(j)
				if s.zones[goal].is_empty():
					s.zones[goal]=p.slice(p.size()-13)
					p.resize(p.size()-13)
					s.hidden[key]=mini(int(s.hidden[key]),p.size())
					_uncover(s,key)
					break

static func _advance(s,a):
	var z=s.zones;var src=a.from;var dst=a.to
	match a.type:
		"draw":
			for j in a.count:z.waste.append(z.stock.pop_back())
		"recycle":
			z.stock=z.waste.duplicate();z.stock.reverse();z.waste.clear()
		"deal":
			for i in 10:z["t"+str(i)].append(z.stock.pop_back())
		"move":
			var p=z[src];var idx=p.size()-int(a.count)
			z[dst].append_array(p.slice(idx));p.resize(idx)
			if src.begins_with("t"):_uncover(s,src)
	if z.has("stock"):s.hidden.stock=z.stock.size()
	if s.game=="spider":_collect(s)
	s.moves+=1;s.score=0
	for i in (8 if s.game=="spider" else 4):s.score+=z["f"+str(i)].size()
	if s.score==(104 if s.game=="spider" else 52):s.status="won"

static func apply_action(state:Dictionary,action:Dictionary)->Dictionary:
	var id=action.get("id","")
	for a in legal_actions(state):
		if a.id!=id:continue
		var mismatch=false
		for k in ["from","to","count","card","type"]:
			if action.has(k) and action[k]!=a[k]:mismatch=true
		if mismatch:break
		var next=state.duplicate(true);_advance(next,a)
		if next.status=="playing" and legal_actions(next).is_empty():next.status="lost"
		return {"ok":true,"state":next,"error":""}
	return {"ok":false,"state":state,"error":"Недопустимый ход"}

static func validate(s:Dictionary)->bool:
	if not IDS.has(s.get("game","")) or not VARIANTS[IDS.find(s.game)].has(s.get("variant","")):return false
	if not s.get("zones") is Dictionary or not s.get("hidden") is Dictionary:return false
	if not s.get("status") in ["playing","lost","won"] or s.get("turn")!=0 or not s.get("moves") is int or s.moves<0:return false
	if not s.get("score") is int or not s.get("seed") is int:return false
	var seen={};var total=104 if s.game=="spider" else 52
	var cols=10 if s.game=="spider" else (8 if s.game=="freecell" else 7)
	var expected=[]
	for i in cols:expected.append("t"+str(i))
	for i in (8 if s.game=="spider" else 4):expected.append("f"+str(i))
	if s.game=="freecell":
		for i in 4:expected.append("c"+str(i))
	if s.game in ["klondike","spider"]:expected.append("stock")
	if s.game=="klondike":expected.append("waste")
	if expected.size()!=s.zones.size():return false
	var score=0
	for key in expected:
		if not s.zones.has(key) or not s.zones[key] is Array:return false
		var p=s.zones[key]
		if key.begins_with("c") and p.size()>1:return false
		if not s.hidden.get(key,0) is int:return false
		var h=int(s.hidden.get(key,0))
		if (key.begins_with("f") or key.begins_with("c") or key=="waste" or s.game=="freecell") and h!=0:return false
		if h<0 or h>p.size() or (key.begins_with("t") and h>0 and h==p.size()):return false
		if key=="stock" and (h!=p.size() or (s.game=="spider" and p.size()%10!=0)):return false
		for j in p.size():
			if not p[j] is int:return false
			var c=int(p[j])
			if c<0 or c>=total or seen.has(c):return false
			seen[c]=1
			if key.begins_with("f"):
				score+=1
				if s.game=="spider":
					if p.size()!=13 or _r(c)!=13-j or _s(s,c)!=_s(s,p[0]):return false
				elif _r(c)!=j+1 or _s(s,c)!=int(key.substr(1)):return false
	return seen.size()==total and score==int(s.get("score",-1)) and (s.status=="won")== (score==total)

static func view(s:Dictionary,seat:int=0)->Dictionary:
	var zones=[]
	for key in s.zones:
		var cards=[];var shown=[];var down=[];var p=s.zones[key]
		for i in p.size():
			var c=int(p[i])
			if i<int(s.hidden.get(key,0)) or (key=="waste" and i<maxi(0,p.size()-(3 if s.variant=="draw3" else 1))):
				c=-1;down.append(i)
			cards.append(c);shown.append(face_id(s.game,s.variant,c))
		var label="Колонка "+str(int(key.substr(1))+1)
		if key=="stock":label="Талон"
		elif key=="waste":label="Сброс"
		elif key.begins_with("c"):label="Ячейка "+str(int(key.substr(1))+1)
		elif key.begins_with("f"):label="Серия" if s.game=="spider" else ["Пики","Червы","Трефы","Бубны"][int(key.substr(1))]
		zones.append({"id":key,"label":label,"cards":cards,"display_cards":shown,"face_down":down,"layout":"fan" if key.begins_with("t") else "pile"})
	return {"game":s.game,"variant":s.variant,"status":s.status,"turn":0,"zones":zones,"actions":legal_actions(s,seat),"message":"Ходов: %d"%s.moves,"score":s.score}

static func suggest(s:Dictionary,seat:int=0)->Dictionary:
	var best={};var val=-9999
	for a in legal_actions(s,seat):
		var v=0
		if a.type!="move":v=-5 if a.type!="recycle" else -10
		else:
			if a.to.begins_with("f"):v+=15
			if a.from.begins_with("f"):v-=50
			if a.to.begins_with("c"):v-=5
			if a.from.begins_with("c"):v+=4
			if a.from.begins_with("t") and a.count==s.zones[a.from].size()-int(s.hidden[a.from]) and s.hidden[a.from]>0:v+=20
			if a.to.begins_with("t") and s.zones[a.to].is_empty() and a.count==s.zones[a.from].size():v-=40
			if s.game=="spider" and not s.zones[a.to].is_empty() and _s(s,a.card)==_s(s,s.zones[a.to].back()):v+=9
		if v>val:best=a;val=v
	return best

# Conservative: only schedule moves when ALL remaining cards are already exposed
# in foundation order. Failure to find a completion is not proof of deadlock.
static func auto_complete(s:Dictionary)->Array:
	var cur=s.duplicate(true);var path=[]
	if s.game=="spider":
		if not cur.zones.stock.is_empty():return []
		for key in cur.hidden:
			if int(cur.hidden[key])>0:return []
		# Only return a verified winning path; a cutoff isn't a loss.
		return _bounded(cur,96).get("actions",[])
	while cur.status=="playing" and path.size()<52:
		var choice={}
		for a in legal_actions(cur):
			if a.type=="move" and a.to.begins_with("f"):choice=a;break
		if choice.is_empty():return []
		path.append(choice);_advance(cur,choice)
	return path if cur.status=="won" else []


# Shared legacy data only. No dependency on guard nodes, its scene, timers or payroll.
static func _bank_opening(base:Dictionary)->Dictionary:
	var bank=load("res://scripts/jobs/freecell_bank_r15.gd")
	if bank==null:return {}
	var rows=bank.LEVELS[0];var entry=rows[posmod(int(base.seed),rows.size())]
	var alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";var offset=0
	for i in 8:
		var col=base.zones["t"+str(i)]
		for j in col.size():
			col[j]=alphabet.find(entry[0][offset]);offset+=1
	var work=base.duplicate(true);var ids=[]
	for i in range(0,entry[1].length(),3):
		var src=int(entry[1].unicode_at(i))-65;var index=int(entry[1].unicode_at(i+1))-65;var dest=int(entry[1].unicode_at(i+2))-65
		var f="t"+str(src) if src<8 else "c"+str(src-8)
		var t="t"+str(dest) if dest<8 else ("c"+str(dest-8) if dest<12 else "f"+str(dest-12))
		var pile=work.zones[f];var start=index if src<8 else 0
		var c=pile[start];var count=pile.size()-start
		var a=_act("move",f,t,count,c,"");ids.append(a.id);_advance(work,a)
	base.certificate={"algorithm":"r15-classic-bank","steps":ids}
	return base

# Call the deeper bounded pass on the session worker. Never inspect a hidden
# card to suggest a move: stop the branch where new information would appear.
static func _bounded(start:Dictionary,budget:int)->Dictionary:
	if start.status=="won":return {"result":"won","actions":[]}
	var q=[{"s":start,"path":[]}];var seen={};var visits=0;var pos=0;var uncertain=false
	var ceiling=clampi(budget,1,128);var maxqueued=ceiling*3
	while pos<q.size() and visits<ceiling:
		var frame=q[pos];pos+=1
		var s=frame.s
		var fingerprint=JSON.stringify([s.zones,s.hidden])
		if seen.has(fingerprint):continue
		seen[fingerprint]=true;visits+=1
		for a in legal_actions(s):
			# A draw or exposure branches on information not public to the player.
			if a.type in ["draw","deal"] or (a.from.begins_with("t") and a.type=="move" and s.hidden[a.from]>0 and s.zones[a.from].size()-a.count==s.hidden[a.from]):
				uncertain=true;continue
			if a.type=="move" and a.to.begins_with("t") and s.zones[a.to].is_empty() and a.from.begins_with("t") and s.zones[a.from].size()==a.count:continue
			if a.from.begins_with("c") and a.to.begins_with("c"):continue
			var child=s.duplicate(true);_advance(child,a)
			if s.game=="spider" and child.hidden!=s.hidden:
				uncertain=true;continue
			var path=frame.path.duplicate();path.append(a)
			if child.status=="won":return {"result":"won","actions":path}
			if q.size()-pos<maxqueued:q.append({"s":child,"path":path})
			else:uncertain=true
		# Release already processed dictionaries without keeping the board alive.
		q[pos-1]=null
	return {"result":"unknown" if uncertain or pos<q.size() else "deadlock","actions":[]}

static func deadlock(s:Dictionary,node_budget:int=32)->String:
	if s.status=="won":return "won"
	if s.status=="lost":return "deadlock"
	return _bounded(s,node_budget).result

# Original shuffled deals solved offline (35 Yukon, 34 draw-one, 16 draw-three).
# Colour-preserving or colour-swapping suit relabels keep all legal moves valid.
static func _shuffled_certificate(base:Dictionary)->Dictionary:
	var bank=load("res://scripts/cards/classic/shuffle_bank.gd")
	if bank==null:return {}
	var group="yukon" if base.game=="yukon" else String(base.variant)
	var rows=bank.ROWS[group];var n=posmod(int(base.seed),rows.size()*8)
	var row=rows[n%rows.size()];var perm=int(n/rows.size())
	var black=[0,2];var red=[1,3]
	if perm&1:black.reverse()
	if perm&2:red.reverse()
	if perm&4:
		var old=black;black=red;red=old
	var suits=[black[0],red[0],black[1],red[1]]
	var s=new_game(base.game,base.variant,int(row[0]),{"mode":"random"})
	for key in s.zones:
		var p=s.zones[key]
		for i in p.size():p[i]=suits[int(p[i]/13)]*13+int(p[i])%13
	s.seed=base.seed;s.mode="solvable"
	var w=s.duplicate(true);var ids=[];var keys=["t0","t1","t2","t3","t4","t5","t6","f0","f1","f2","f3","stock","waste"]
	for i in range(0,row[1].length(),3):
		var src=keys[row[1].unicode_at(i)-65];var dst=keys[row[1].unicode_at(i+1)-65];var count=row[1].unicode_at(i+2)-65
		if dst.begins_with("f"):dst="f"+str(suits[int(dst.substr(1))])
		var kind="draw" if src=="stock" else ("recycle" if dst=="stock" else "move")
		var c=-1 if kind!="move" else int(w.zones[src][w.zones[src].size()-count])
		var a=_act(kind,src,dst,count,c,"");ids.append(a.id);_advance(w,a)
	s.certificate={"algorithm":"offline-shuffle-bank-v1","steps":ids}
	return s
