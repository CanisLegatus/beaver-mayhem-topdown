extends RefCounted
## Pure serializable patience rules. Arrays are bottom to top; the last card is exposed.
const Deck=preload("res://scripts/cards/shared/deck.gd")
const TITLES = {"pyramid":"Пирамида","tripeaks":"Три пика","scorpion":"Скорпион","forty_thieves":"Сорок разбойников","canfield":"Кэнфилд","golf":"Гольф"}
const SUMMARY = {"pyramid":"Снимайте свободные карты парами на тринадцать.","tripeaks":"Разберите три перекрывающихся пика соседними рангами.","scorpion":"Переносите даже неупорядоченные хвосты, чтобы собрать масти.","forty_thieves":"Две колоды, десять столбцов, только одиночные ходы.","canfield":"Освободите резерв и выстройте четыре масти от случайной стартовой карты.","golf":"Сыграйте лунку: каждая оставшаяся карта стоит одно очко."}
static func games()->Array:
	var out=[]
	for g in TITLES:
		out.append({"id":g,"title":TITLES[g],"variants":[{"id":"classic","title":{"pyramid":"Один проход, до вершины","golf":"Король завершает цепь"}.get(g,"Классический")}],"players":1,"deck_sizes":[104 if g=="forty_thieves" else 52],"description":SUMMARY[g],"difficulty":4 if g in ["scorpion","forty_thieves","canfield"] else 2,"minutes":20 if g in ["scorpion","forty_thieves","canfield"] else 7,"luck":3})
	return out
static func _t(i:int)->String: return "t%d"%i
static func _f(i:int)->String: return "f%d"%i
static func _r(c)->int: return int(c)%13+1
static func _s(c)->int: return (int(c)%52)/13
static func _top(z:Array)->int: return -1 if z.is_empty() else int(z.back())
static func _n(g:String)->int: return {"golf":7,"tripeaks":28,"pyramid":28,"scorpion":7,"forty_thieves":10,"canfield":4}[g]
static func _nf(g:String)->int: return 8 if g=="forty_thieves" else (4 if g in ["scorpion","canfield"] else 0)
static func _shuffle(a:Array, rng:RandomNumberGenerator):
	for i in range(a.size()-1,0,-1):
		var j=rng.randi_range(0,i)
		var x=a[i]
		a[i]=a[j]
		a[j]=x
static func _deps(g:String,i:int)->Array:
	if g=="tripeaks":
		if i<3: return [3+2*i,4+2*i]
		if i<9:
			var q=9+(i-3)/2*3+(i-3)%2
			return [q,q+1]
		if i<18:return [18+i-9,19+i-9]
	elif g=="pyramid" and i<21:
		var row=0
		while (row+1)*(row+2)/2<=i:row+=1
		return [i+row+1,i+row+2]
	return []
static func _free(st:Dictionary,i:int)->bool:
	for x in _deps(st.game,i):
		if not st.z[_t(x)].is_empty():return false
	return true
static func _a(kind:String,src:String,dst:String,num:int=1,card:int=-1)->Dictionary:
	return {"type":kind,"from":src,"to":dst,"count":num,"card":card,"id":"%s/%s/%s/%d"%[kind,src,dst,num],"label":{"move":"Переместить","take":"Снять","pair":"Снять пару","draw":"Открыть запас","recycle":"Перевернуть сброс","deal":"Раздать три","undo":"Отменить ход"}[kind]}
static func new_game(id:String,variant:String,seed:int,options:Dictionary={})->Dictionary:
	if not TITLES.has(id) or variant not in ["classic",""]: return {}
	var mode=options.get("mode","random")
	if mode=="replay":mode=options.get("original_mode","random")
	var st={"game":id,"variant":"classic","seed":seed,"mode":mode,"turn":0,"status":"playing","v":1,"host_undo":bool(options.get("host_undo",false)),"moves":0,"base":1,"z":{"stock":[],"waste":[],"out":[]},"h":{},"undo":[]}
	var rng=RandomNumberGenerator.new()
	rng.seed=seed
	var deck:Array=Deck.shuffled(104 if id=="forty_thieves" else 52,seed)
	var z:Dictionary=st.z
	for i in _n(id):
		var k=_t(i)
		z[k]=[]
		st.h[k]=3 if id=="scorpion" and i<4 else 0
	for i in _nf(id):z[_f(i)]=[]
	if id=="canfield":
		z.reserve=[]
		for j in 13:z.reserve.append(deck.pop_back())
		z.f0.append(deck.pop_back())
		st.base=_r(z.f0.back())
	var rows={"golf":5,"scorpion":7,"forty_thieves":4}.get(id,1)
	for j in rows:
		for i in _n(id):z[_t(i)].append(deck.pop_back())
	if id in ["golf","tripeaks"]:z.waste.append(deck.pop_back())
	z.stock=deck
	if mode=="solvable":
		var bank=load("res://scripts/cards/extra/certified.gd")
		if bank==null:return {}
		st=bank.opening(st,rng)
	return st
static func _active(st:Dictionary)->Array:
	var g:String=st.game
	var z:Dictionary=st.z
	var a=[]
	if g in ["golf","tripeaks","pyramid"]:
		var exposed=[]
		for i in _n(g):
			var k=_t(i)
			if not z[k].is_empty() and _free(st,i):exposed.append(k)
		if g=="pyramid":
			if not z.waste.is_empty():exposed.append("waste")
			for j in exposed.size():
				var k=exposed[j]
				var c=_top(z[k])
				if _r(c)==13:a.append(_a("take",k,"out",1,c))
				for m in range(j+1,exposed.size()):
					if _r(c)+_r(_top(z[exposed[m]]))==13:
						a.append(_a("pair",k,exposed[m],1,c));a.append(_a("pair",exposed[m],k,1,_top(z[exposed[m]])))
		else:
			var r=_r(_top(z.waste))
			for k in exposed:
				var c=_top(z[k])
				var d=absi(_r(c)-r)
				if (d==1 and (g!="golf" or r!=13)) or (d==12 and g=="tripeaks"):a.append(_a("take",k,"waste",1,c))
	else:
		var srcs=[]
		for i in _n(g):srcs.append(_t(i))
		if g!="scorpion":srcs.append("waste")
		if g=="canfield":srcs.append("reserve")
		for src in srcs:
			var p:Array=z[src]
			if p.is_empty():continue
			var start=p.size()-1
			var table=src.begins_with("t")
			if g=="scorpion":start=int(st.h[src])
			if g=="canfield" and table:start=0
			for j in range(start,p.size()):
				if g=="canfield" and table and j not in [0,p.size()-1]:continue
				var c=int(p[j])
				var count=p.size()-j
				if count==1 and g!="scorpion":
					for i in _nf(g):
						var dst=_f(i)
						var f:Array=z[dst]
						if f.size()>=13:continue
						if (f.is_empty() and _r(c)==int(st.base)) or (not f.is_empty() and _s(c)==_s(f.back()) and _r(c)==_r(f.back())%13+1):a.append(_a("move",src,dst,1,c))
				for i in _n(g):
					var dst=_t(i)
					if dst==src:continue
					var d=_top(z[dst])
					var fits=false
					if d<0:
						fits=g=="forty_thieves" or (g=="canfield" and z.reserve.is_empty()) or (g=="scorpion" and _r(c)==13)
						
					elif g=="canfield":fits=_s(d)%2!=_s(c)%2 and _r(d)==_r(c)%13+1
					else:fits=_s(d)==_s(c) and _r(d)==_r(c)+1
					if fits:a.append(_a("move",src,dst,count,c))
	if not z.stock.is_empty():
		a.append(_a("deal","stock","table",3) if g=="scorpion" else _a("draw","stock","waste",mini(3,z.stock.size()) if g=="canfield" else 1))
	elif g=="canfield" and not z.waste.is_empty():a.append(_a("recycle","waste","stock",z.waste.size()))
	return a
static func legal_actions(state:Dictionary,seat:int=0)->Array:
	if seat!=0 or not TITLES.has(state.get("game","")):return []
	var a=_active(state) if state.status=="playing" else []
	if not state.undo.is_empty():a.append(_a("undo","","",0))
	return a
static func _settle(st:Dictionary):
	var z:Dictionary=st.z
	var g:String=st.game
	if g=="canfield":
		for i in 4:
			if z[_t(i)].is_empty() and not z.reserve.is_empty():z[_t(i)].append(z.reserve.pop_back())
	if g=="scorpion":
		for i in 7:
			var k=_t(i)
			st.h[k]=maxi(0,mini(int(st.h[k]),z[k].size()-1))
		for i in 7:
			var k=_t(i)
			var p:Array=z[k]
			while p.size()-int(st.h[k])>=13:
				var start=p.size()-13
				var ok=true
				for j in 13:
					if _r(p[start+j])!=13-j or _s(p[start+j])!=_s(p[start]):ok=false;break
				if not ok:break
				var dst=_f(_s(p[start]))
				z[dst]=p.slice(start)
				p.resize(start)
				st.h[k]=maxi(0,mini(int(st.h[k]),p.size()-1))

	var won=true
	if g in ["scorpion","canfield","forty_thieves"]:
		for i in _nf(g):
			if z[_f(i)].size()!=13:won=false;break
	else:
		for i in _n(g):
			if not z[_t(i)].is_empty():won=false;break
	if won:st.status="won"
	elif _active(st).is_empty() or (g=="canfield" and _dry_cycle(st)):st.status="lost"

## A stock-only cycle is a proof only if all exposed non-draw actions are vacuous.
## This does not classify unexplored positions as lost. <= 2 complete passes.
static func _dry_cycle(st:Dictionary)->bool:
	var probe={"game":st.game,"z":st.z.duplicate(true),"h":st.h,"base":st.base}
	var seen={}
	for i in 45:
		var sig=JSON.stringify([probe.z.stock,probe.z.waste])
		if seen.has(sig):return true
		seen[sig]=true
		var stock_action={}
		for a in _active(probe):
			if a.type in ["draw","recycle"]:stock_action=a
			elif not (a.from.begins_with("t") and a.to.begins_with("t") and probe.z[a.to].is_empty() and int(a.count)==probe.z[a.from].size() and probe.z.reserve.is_empty()):return false
		if stock_action.is_empty():return true
		if stock_action.type=="recycle":
			while not probe.z.waste.is_empty():probe.z.stock.append(probe.z.waste.pop_back())
		else:
			for n in int(stock_action.count):probe.z.waste.append(probe.z.stock.pop_back())
	return false

static func apply_action(state:Dictionary,action:Dictionary)->Dictionary:
	var id=action.get("id","")
	var move={}
	for a in legal_actions(state):
		if a.id==id:
			for field in ["type","from","to","count","card"]:
				if action.has(field) and a[field]!=action[field]:return {"ok":false,"state":state,"error":"action_mismatch"}
			move=a
			break
	if move.is_empty():return {"ok":false,"state":state,"error":"illegal_action"}
	var st=state.duplicate(false)
	st.z=state.z.duplicate(true);st.h=state.h.duplicate();st.undo=state.undo.duplicate()
	var z:Dictionary=st.z
	if move.type=="undo":
		var old=st.undo.pop_back()
		for k in old.z:z[k]=old.z[k]
		st.h=old.h;st.status=old.status;st.moves=old.get("moves",int(st.moves)-1)
	else:
		match move.type:
			"take","draw","deal","move":
				var dst:String=move.to
				if move.type=="deal":
					for i in 3:z[_t(i)].append(z.stock.pop_back())
				elif move.type=="draw":
					for i in int(move.count):z.waste.append(z.stock.pop_back())
				else:
					var src:Array=z[move.from]
					var at=src.size()-int(move.count)
					z[dst].append_array(src.slice(at));src.resize(at)
			"recycle":
				while not z.waste.is_empty():z.stock.append(z.waste.pop_back())
			"pair":z.out.append(z[move.from].pop_back());z.out.append(z[move.to].pop_back())
		_settle(st)
		if not st.get("host_undo",false):
			var delta={"z":{},"h":state.h,"status":state.status,"moves":state.moves}
			for k in z:
				if z[k]!=state.z[k]:delta.z[k]=state.z[k]
			st.undo.append(delta)
			if st.undo.size()>256:st.undo.pop_front()
		st.moves=int(st.moves)+1
	return {"ok":true,"state":st,"error":""}
static func validate(state:Dictionary)->bool:
	if not TITLES.has(state.get("game","")) or state.get("variant")!="classic" or state.get("v")!=1:return false
	if state.get("status","") not in ["playing","won","lost"] or state.get("turn")!=0:return false
	if typeof(state.get("seed")) not in [TYPE_INT,TYPE_FLOAT] or typeof(state.get("moves")) not in [TYPE_INT,TYPE_FLOAT] or state.moves<0:return false
	if typeof(state.get("z"))!=TYPE_DICTIONARY or typeof(state.get("h"))!=TYPE_DICTIONARY or typeof(state.get("undo"))!=TYPE_ARRAY or state.undo.size()>256:return false
	for delta in state.undo:
		if typeof(delta)!=TYPE_DICTIONARY or typeof(delta.get("z"))!=TYPE_DICTIONARY or typeof(delta.get("h"))!=TYPE_DICTIONARY or delta.get("status") not in ["playing","won","lost"]:return false
	var seen={}
	var g:String=state.game
	var n=104 if g=="forty_thieves" else 52
	var keys=["stock","waste","out"]
	if g=="canfield":keys.append("reserve")
	for i in _n(g):keys.append(_t(i))
	for i in _nf(g):keys.append(_f(i))
	if state.z.size()!=keys.size():return false
	for k in keys:
		if typeof(state.z.get(k))!=TYPE_ARRAY:return false
		for c in state.z[k]:
			if typeof(c) not in [TYPE_INT,TYPE_FLOAT] or float(c)!=int(c) or int(c)<0 or int(c)>=n or seen.has(int(c)):return false
			seen[int(c)]=true
	if seen.size()!=n or int(state.get("base",0)) not in range(1,14):return false
	if state.h.size()!=_n(g):return false
	for i in _n(g):
		var k=_t(i)
		if typeof(state.h.get(k)) not in [TYPE_INT,TYPE_FLOAT] or int(state.h[k])<0 or int(state.h[k])>state.z[k].size():return false
		if g!="scorpion" and int(state.h[k])!=0:return false
		if g in ["pyramid","tripeaks"] and state.z[k].size()>1:return false
	for i in _nf(g):
		var f:Array=state.z[_f(i)]
		if f.size()>13:return false
		if g=="scorpion" and f.size() not in [0,13]:return false
		for j in f.size():
			var rank=13-j if g=="scorpion" else ((int(state.base)-1+j)%13)+1
			if _r(f[j])!=rank or _s(f[j])!=_s(f[0]):return false
	if g=="scorpion" and state.z.stock.size() not in [0,3]:return false
	if g=="canfield" and state.z.reserve.size()>13:return false
	if g!="pyramid" and not state.z.out.is_empty():return false
	return true
static func suggest(state:Dictionary,seat:int=0)->Dictionary:
	if state.get("status","")!="playing" or seat!=0:return {}
	var a=_active(state)
	for m in a:
		if m.to.begins_with("f") or m.type in ["pair","take"]:return m
	for m in a:
		if m.from in ["reserve","waste"]:return m
	return {} if a.is_empty() else a[0]
static func view(st:Dictionary,seat:int=0)->Dictionary:
	var zones=[]
	var g:String=st.game
	for k in st.z:
		if k=="out":continue
		var vals:Array=st.z[k].duplicate()
		var hidden=[]
		var count=int(st.h.get(k,0))
		var table=k.begins_with("t")
		if k=="stock":count=vals.size()
		if k=="reserve":count=maxi(0,vals.size()-1)
		if g=="tripeaks" and table and not _free(st,int(k.substr(1))):count=vals.size()
		for j in count:vals[j]=-1;hidden.append(j)
		var label={"stock":"Запас","waste":"Сброс","reserve":"Резерв"}.get(k,"")
		if label=="":label=("Столбец " if table else "База ")+str(int(k.substr(1))+1)
		var zone={"id":k,"label":label,"cards":vals,"face_down":hidden,"layout":"fan" if table else "pile"}
		if table and g in ["tripeaks","pyramid"]:zone.layout="grid";zone.covers=_deps(g,int(k.substr(1)))
		zones.append(zone)
	var left=0
	for i in _n(g):left+=st.z[_t(i)].size()
	var actions=legal_actions(st,seat)
	for a in actions:
		var face=Deck.face(int(a.card))
		if a.type=="pair":a.label="%s + %s"%( [face,Deck.face(_top(st.z[a.to]))] )
		elif a.type=="move":a.label="%s%s → %s"%[face," +%d"%(int(a.count)-1) if int(a.count)>1 else "",_zone_name(a.to)]
		elif a.type=="take":a.label="Снять "+face
	return {"game":g,"variant":st.variant,"status":st.status,"turn":0,"zones":zones,"actions":actions,"message":SUMMARY[g],"score":left if g=="golf" else ({"cards_left":left,"moves":st.moves})}
static func _zone_name(k:String)->String:
	if k.begins_with("t"):return "столбец %d"%(int(k.substr(1))+1)
	if k.begins_with("f"):return "база %d"%(int(k.substr(1))+1)
	return {"stock":"запас","waste":"сброс","reserve":"резерв","out":"снятые"}.get(k,k)

