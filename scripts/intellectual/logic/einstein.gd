extends RefCounted
const TITLES=["Житель","Фракция","Профессия","Напиток","Питомец"]
const VALUES=[["Барсук","Бобр","Крот","Енот","Выдра"],["Нейтралы","Лесорубы","Инженеры","Бобры","Изгои"],["Сторож","Рыбак","Копатель","Повар","Механик"],["Чай","Кофе","Вода","Какао","Сок"],["Пёс","Кот","Сова","Хомяк","Лиса"]]
static func _rng_perm(n:int,rng:RandomNumberGenerator)->Array:
	var v=range(n)
	for i in range(n-1,0,-1):
		var j=rng.randi_range(0,i);var t=v[i];v[i]=v[j];v[j]=t
	return v
static func _pop(m:int)->int:
	var count=0
	while m!=0:m&=m-1;count+=1
	return count
static func _single(m:int)->int:
	for i in 8:
		if m==1<<i:return i
	return -1
static func _match(t:String,x:int,y:int)->bool:
	match t:
		"same":return x==y
		"next":return absi(x-y)==1
		"left":return x+1==y
		"before":return x<y
		"not":return x!=y
	return false
static func _propagate(d:Array,n:int,k:int,clues:Array)->bool:
	var change=true
	while change:
		change=false
		for c in k:
			for i in n:
				var a=c*n+i
				if int(d[a])==0:return false
				if _pop(d[a])!=1:continue
				for j in n:
					if i==j:continue
					var b=c*n+j;var m=int(d[b])&~int(d[a])
					if m==0:return false
					if m!=int(d[b]):d[b]=m;change=true
			for h in n:
				var avail=[]
				for i in n:
					if ((int(d[c*n+i])>>h)&1)!=0:avail.append(c*n+i)
				if avail.is_empty():return false
				if avail.size()==1 and int(d[int(avail[0])])!=(1<<h):d[int(avail[0])]=1<<h;change=true
		for clue in clues:
			var a=int(clue.a)
			if clue.type=="at":
				var y=int(d[a])&(1<<int(clue.house))
				if y==0:return false
				if y!=int(d[a]):d[a]=y;change=true
				continue
			var b=int(clue.b)
			var left=0;var right=0
			for x in n:
				if ((int(d[a])>>x)&1)==0:continue
				for y in n:
					if ((int(d[b])>>y)&1)!=0 and _match(clue.type,x,y):left|=1<<x;right|=1<<y
			if left==0 or right==0:return false
			if left!=int(d[a]) or right!=int(d[b]):d[a]=left;d[b]=right;change=true
	return true
static func _search(d:Array,n:int,k:int,clues:Array,acc:Dictionary,limit:int,budget:int)->void:
	acc.visited=int(acc.visited)+1
	if int(acc.count)>=limit:return
	if int(acc.visited)>budget:acc.unknown=true;return
	if not _propagate(d,n,k,clues):return
	var best=-1;var weight=100
	for i in d.size():
		var w=_pop(d[i])
		if w>1 and w<weight:best=i;weight=w
	if best<0:
		acc.count=int(acc.count)+1
		if acc.solution.is_empty():
			for m in d:acc.solution.append(_single(m))
		return
	for x in n:
		if ((int(d[best])>>x)&1)==0:continue
		var copy=d.duplicate();copy[best]=1<<x
		_search(copy,n,k,clues,acc,limit,budget)
		if int(acc.count)>=limit or acc.unknown:return
static func solve(n:int,k:int,clues:Array,assign:Array=[],limit:int=2,budget:int=25000)->Dictionary:
	var d=[];d.resize(n*k);d.fill((1<<n)-1)
	if not assign.is_empty():
		for c in k:
			for h in n:
				var v=int(assign[c][h])
				if v>=0:d[c*n+v]&=1<<h
	var result={"count":0,"solution":[],"unknown":false,"visited":0}
	_search(d,n,k,clues,result,limit,budget)
	return result
static func _name(i:int,n:int)->String:return VALUES[floori(i/float(n))][i%n]
static func _text(c:Dictionary,n:int)->String:
	var x="«"+_name(c.a,n)+"»"
	match c.type:
		"at":return "Признак "+x+" относится к дому №"+str(int(c.house)+1)+"."
		"same":return x+" и «"+_name(c.b,n)+"» — в одном доме."
		"next":return x+" — сосед дома с признаком «"+_name(c.b,n)+"»."
		"left":return x+" непосредственно слева от дома «"+_name(c.b,n)+"»."
		"before":return x+" левее дома «"+_name(c.b,n)+"»."
		"not":return x+" не в доме с признаком «"+_name(c.b,n)+"»."
	return ""
static func start(v:String,seed:int,o:Dictionary)->Dictionary:
	var n=4 if v=="easy" else 5
	var k=3 if v=="easy" else 5
	var rng=RandomNumberGenerator.new();rng.seed=seed
	var sol=[]
	for c in k:sol.append_array(_rng_perm(n,rng))
	var clues=[]
	# Start from a complete, proven unique specification. Replace many fixed
	# clues with relational constraints (same house, adjacency, order).
	for house in n:
		for c in range(1,k):
			var a=sol.find(house);var b=sol.slice(c*n,(c+1)*n).find(house)+c*n
			clues.append({"type":"same","a":a,"b":b})
	for a in n:clues.append({"type":"at","a":a,"house":sol[a]})
	for i in (15 if v=="easy" else 32):
		var a=rng.randi_range(0,n*k-1);var b=rng.randi_range(0,n*k-1)
		if a==b:continue
		var x=int(sol[a]);var y=int(sol[b]);var typ="same" if x==y else ("left" if x+1==y else ("next" if absi(x-y)==1 else ("before" if x<y else "not")))
		var c={"type":typ,"a":a,"b":b}
		if not clues.has(c):clues.append(c)
	# Try removal of direct clues first, then relational. Retain a clue if
	# uniqueness isn't positively proved within the budget.
	var order=[]
	for i in clues.size():
		if clues[i].type=="at":order.append(clues[i])
	for i in range(clues.size()-1,-1,-1):
		if clues[i].type!="at":order.append(clues[i])
	if v!="easy":
		for c in order:
			var trial=clues.duplicate(true);trial.erase(c)
			var proof=solve(n,k,trial,[],2,8000)
			if proof.count==1 and not proof.unknown:clues=trial
			if v=="classic" and clues.size()<=k*n:break
	var proof=solve(n,k,clues,[],2)
	if int(proof.count)!=1 or proof.unknown:return {}
	for c in clues:c.text=_text(c,n)
	var grid=[];var notes=[]
	for c in k:
		var row=[];row.resize(n);row.fill(-1);grid.append(row)
		var nr=[];nr.resize(n);nr.fill((1<<n)-1);notes.append(nr)
	return {"game":"einstein","variant":v,"seed":seed,"status":"playing","turn":0,"moves":0,"n":n,"categories":k,"clues":clues,"grid":grid,"notes":notes,"proof_nodes":proof.visited}
static func actions(s:Dictionary)->Array:
	return [{"id":"assign","type":"assign","label":"Поставить фишку","parameters":["category","house","value"]},{"id":"note","type":"note","label":"Пометка","parameters":["category","house","value"]},{"id":"submit","type":"submit","label":"Проверить решение"}]
static func play(s:Dictionary,a:Dictionary)->Dictionary:
	var typ=String(a.get("type",""));var n=int(s.n);var k=int(s.categories)
	if typ=="submit":
		for row in s.grid:
			if row.has(-1):return {}
		var proof=solve(n,k,s.clues,s.grid,1)
		if int(proof.count)!=1 or proof.unknown:return {}
		s.status="won";s.winning_seats=[0];return s
	var c=int(a.get("category",-1));var h=int(a.get("house",-1));var v=int(a.get("value",-2))
	if c<0 or c>=k or h<0 or h>=n or v< -1 or v>=n:return {}
	if typ=="note":
		if v<0:return {}
		s.notes[c][h]=int(s.notes[c][h])^(1<<v)
	elif typ=="assign":
		if v>=0:
			for i in n:
				if i!=h and int(s.grid[c][i])==v:s.grid[c][i]=-1
		s.grid[c][h]=v
	else:return {}
	s.moves=int(s.moves)+1;return s
static func valid(s:Dictionary)->bool:
	if s.get("game")!="einstein" or int(s.get("n",0)) not in [4,5] or int(s.get("categories",0)) not in [3,5]:return false
	var n=int(s.n);var k=int(s.categories)
	if s.grid.size()!=k or s.notes.size()!=k or not s.clues is Array:return false
	for c in k:
		if s.grid[c].size()!=n or s.notes[c].size()!=n:return false
		var seen={}
		for i in n:
			var v=int(s.grid[c][i])
			if v< -1 or v>=n or (v>=0 and seen.has(v)):return false
			if v>=0:seen[v]=true
			if int(s.notes[c][i])<0 or int(s.notes[c][i])>=(1<<n):return false
	for clue in s.clues:
		if int(clue.a)<0 or int(clue.a)>=n*k:return false
		if clue.type=="at":
			if int(clue.house)<0 or int(clue.house)>=n:return false
		elif not clue.type in ["same","next","left","before","not"] or int(clue.b)<0 or int(clue.b)>=n*k:return false
	return true
static func public_view(s:Dictionary,_seat:int)->Dictionary:
	var vals=[]
	for c in int(s.categories):vals.append(VALUES[c].slice(0,int(s.n)))
	return {"n":s.n,"categories":s.categories,"category_titles":TITLES.slice(0,int(s.categories)),"values":vals,"grid":s.grid.duplicate(true),"notes":s.notes.duplicate(true),"clues":s.clues.duplicate(true),"message":"Разместите каждое свойство ровно один раз"}
static func hint(v:Dictionary)->Dictionary:
	var n=int(v.n);var k=int(v.categories)
	var d=[];d.resize(n*k);d.fill((1<<n)-1)
	for c in k:
		for h in n:
			var x=int(v.grid[c][h])
			if x>=0:d[c*n+x]&=1<<h
	if not _propagate(d,n,k,v.clues):return {"explanation":"Противоречие: проверьте ранее поставленные фишки."}
	var proof=solve(n,k,v.clues,v.grid)
	if proof.unknown:return {"explanation":"Расчёт не завершён в пределах бюджета."}
	if proof.count==0:return {"explanation":"Противоречие: ни один вариант не удовлетворяет всем уликам."}
	for i in d.size():
		var c=floori(i/float(n));var h=_single(d[i])
		if h>=0 and int(v.grid[c][h])<0:return {"id":"assign","type":"assign","category":c,"house":h,"value":i%n,"explanation":_name(i,n)+" может относиться только к дому "+str(h+1)+" после исключения вариантов."}
	if proof.count==1:
		for i in proof.solution.size():
			var c=floori(i/float(n));var h=int(proof.solution[i])
			if int(v.grid[c][h])<0:return {"id":"assign","type":"assign","category":c,"house":h,"value":i%n,"explanation":"Перебор согласованных вариантов доказывает единственность: другие позиции для "+_name(i,n)+" приводят к противоречию."}
	return {}

