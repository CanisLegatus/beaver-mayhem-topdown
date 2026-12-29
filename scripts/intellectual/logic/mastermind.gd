extends RefCounted
static func start(v:String,seed:int,o:Dictionary)->Dictionary:
	var n=4 if v in ["code4","setter"] else (5 if v in ["code5","setter5"] else 6)
	var colors=n+2
	var rng=RandomNumberGenerator.new();rng.seed=seed
	var secret=[]
	for i in n:secret.append(rng.randi_range(0,colors-1))
	if v.begins_with("setter"):secret=[]
	return {"game":"mastermind","variant":v,"seed":seed,"status":"playing","turn":0,"moves":0,"n":n,"colors":colors,"limit":10 if n<=4 else 12,"secret":secret,"draft":[],"history":[],"stage":"set" if v.begins_with("setter") else "guess","winning_seats":[]}
static func feedback(a:Array,b:Array,k:int)->Array:
	var exact=0
	var x=[];x.resize(k);x.fill(0)
	var y=x.duplicate()
	for i in a.size():
		if int(a[i])==int(b[i]):exact+=1
		else:x[int(a[i])]+=1;y[int(b[i])]+=1
	var wrong=0
	for i in k:wrong+=mini(x[i],y[i])
	return [exact,wrong]
static func _code(a:Variant,n:int,k:int)->bool:
	if not a is Array or a.size()!=n:return false
	for c in a:
		if not (c is int or c is float) or int(c)!=c or int(c)<0 or int(c)>=k:return false
	return true
static func actions(s:Dictionary)->Array:
	if int(s.turn)==1:return [{"type":"guess","id":"guess","label":"Ход дешифровщика","parameter":"code"}]
	var a=[]
	for color in int(s.colors):
		if s.draft.size()<int(s.n):a.append({"type":"peg","id":"peg:"+str(color),"label":"Цвет "+str(color+1),"color":color})
	if not s.draft.is_empty():a.append({"id":"back","type":"back","label":"Убрать колышек"})
	if s.draft.size()==int(s.n):a.append({"id":"submit","type":"submit","label":"Зафиксировать"})
	return a
static func play(s:Dictionary,a:Dictionary)->Dictionary:
	var typ=String(a.get("type",""))
	if int(s.turn)==1:
		if typ!="guess" or not _code(a.get("code"),s.n,s.colors):return {}
		_guess(s,a.code)
		return s
	match typ:
		"peg":
			var c=int(a.get("color",-1))
			if c<0 or c>=int(s.colors) or s.draft.size()>=int(s.n):return {}
			s.draft.append(c)
		"back":
			if s.draft.is_empty():return {}
			s.draft.pop_back()
		"submit":
			if not _code(s.draft,s.n,s.colors):return {}
			if s.stage=="set":
				s.secret=s.draft.duplicate();s.draft=[];s.stage="guess";s.turn=1
			else:_guess(s,s.draft.duplicate());s.draft=[]
		_:return {}
	return s
static func _guess(s:Dictionary,g:Array)->void:
	var f=feedback(s.secret,g,s.colors)
	s.history.append({"code":g.duplicate(),"exact":f[0],"color":f[1]})
	s.moves=int(s.moves)+1
	if int(f[0])==int(s.n):
		s.status="lost" if String(s.variant).begins_with("setter") else "won";s.winning_seats=[1] if String(s.variant).begins_with("setter") else [0]
	elif s.history.size()>=int(s.limit):
		s.status="won" if String(s.variant).begins_with("setter") else "lost";s.winning_seats=[0] if String(s.variant).begins_with("setter") else [1]
static func valid(s:Dictionary)->bool:
	if s.get("game")!="mastermind" or int(s.get("n",0)) not in [4,5,6] or s.get("status") not in ["playing","won","lost"]:return false
	if int(s.colors)!=int(s.n)+2 or s.draft.size()>int(s.n):return false
	if not _code(s.draft,s.draft.size(),s.colors):return false
	if s.stage=="set":return String(s.variant).begins_with("setter") and s.secret.is_empty() and s.history.is_empty()
	if not _code(s.secret,s.n,s.colors) or s.history.size()>int(s.limit):return false
	for row in s.history:
		if not _code(row.code,s.n,s.colors) or feedback(s.secret,row.code,s.colors)!=[row.exact,row.color]:return false
	return true
static func public_view(s:Dictionary,seat:int)->Dictionary:
	var secret=s.secret.duplicate() if (String(s.variant).begins_with("setter") and seat==0 and s.stage!="set") or s.status!="playing" else []
	return {"n":s.n,"colors":s.colors,"limit":s.limit,"draft":s.draft.duplicate() if seat==int(s.turn) and seat==0 else [],"history":s.history.duplicate(true),"secret":secret,"stage":s.stage,"message":"Задайте секрет" if s.stage=="set" else "Чёрная: место и цвет; белая: только цвет"}
static func _decode(ind:int,n:int,k:int)->Array:
	var c=[]
	for i in n:c.append(ind%k);ind=floori(ind/float(k))
	return c
static func candidates(v:Dictionary)->PackedInt32Array:
	var out=PackedInt32Array()
	var total=int(pow(int(v.colors),int(v.n)))
	for i in total:
		var c=_decode(i,int(v.n),int(v.colors))
		var ok=true
		for row in v.history:
			if feedback(c,row.code,v.colors)!=[row.exact,row.color]:ok=false;break
		if ok:out.append(i)
	return out
static func ai(v:Dictionary,seed:int)->Dictionary:
	var c=candidates(v)
	if c.is_empty():return {}
	var rng=RandomNumberGenerator.new();rng.seed=seed
	var best=_decode(c[0],v.n,v.colors)
	var score=INF
	# Minimise expected remaining hypotheses under uniform prior. Bound
	# evaluating guesses to at most 64 candidate guesses by 512 hypotheses.
	var sample=[]
	for i in mini(512,c.size()):sample.append(_decode(c[floori(i*float(c.size())/mini(512,c.size()))],v.n,v.colors))
	for i in mini(64,c.size()):
		var g=_decode(c[posmod(floori(i*float(c.size())/mini(64,c.size()))+rng.randi_range(0,c.size()-1),c.size())],v.n,v.colors)
		var buckets={}
		for hypothesis in sample:
			var f=feedback(g,hypothesis,v.colors)
			var key=f[0]*10+f[1];buckets[key]=int(buckets.get(key,0))+1
		var cost=0
		for count in buckets.values():cost+=count*count
		if cost<score:score=cost;best=g
	return {"id":"guess","type":"guess","code":best}
static func hint(v:Dictionary)->Dictionary:
	if v.stage=="set":return {}
	var g=ai(v,42)
	if not g.has("code"):return {}
	if int(v.turn)==1:return g
	if v.draft.size()>=int(v.n):return {"type":"submit","id":"submit"}
	return {"type":"peg","id":"peg:"+str(g.code[v.draft.size()]),"color":g.code[v.draft.size()],"explanation":"Проверить гипотезу, совместимую с ответами"}


