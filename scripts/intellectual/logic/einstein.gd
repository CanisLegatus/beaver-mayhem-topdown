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
static func _houses(mask:int,n:int)->String:
	var list=PackedStringArray()
	for h in n:
		if ((mask>>h)&1)!=0:list.append("№"+str(h+1))
	return ", ".join(list) if not list.is_empty() else "ни одного"

static func _trace(trace:Variant,index:int,before:int,after:int,kind:String,reason:String,related:Array=[],clue:int=-1)->void:
	if trace is Array:
		trace.append({"variable":index,"before":before,"after":after,"kind":kind,"reason":reason,"related":related.duplicate(),"clue":clue})

static func _propagate(d:Array,n:int,k:int,clues:Array,trace:Variant=null)->bool:
	var change=true
	while change:
		change=false
		for c in k:
			for i in n:
				var a=c*n+i
				if int(d[a])==0:
					_trace(trace,a,0,0,"contradiction","У признака «"+_name(a,n)+"» не осталось ни одного дома.")
					return false
				if _pop(d[a])!=1:continue
				for j in n:
					if i==j:continue
					var b=c*n+j;var old=int(d[b]);var m=old&~int(d[a])
					if m!=old:
						_trace(trace,b,old,m,"different","«"+_name(a,n)+"» уже занимает дом "+_houses(d[a],n)+". В категории «"+TITLES[c]+"» два признака не могут стоять в одном доме; вычёркиваем этот дом у «"+_name(b,n)+"»." ,[a])
						if m==0:return false
						d[b]=m;change=true
			for h in n:
				var avail=[]
				for i in n:
					if ((int(d[c*n+i])>>h)&1)!=0:avail.append(c*n+i)
				if avail.is_empty():
					_trace(trace,-1,0,0,"contradiction","Для дома №"+str(h+1)+" не осталось ни одного признака категории «"+TITLES[c]+"».")
					return false
				if avail.size()==1 and int(d[int(avail[0])])!=(1<<h):
					var idx=int(avail[0]);var related=[]
					for i in n:
						if c*n+i!=idx:related.append(c*n+i)
					_trace(trace,idx,int(d[idx]),1<<h,"only_place","Дом №"+str(h+1)+" в категории «"+TITLES[c]+"» ещё свободен. Все остальные признаки уже исключены из этого дома; только «"+_name(idx,n)+"» может его занять.",related)
					d[idx]=1<<h;change=true
		for ci in clues.size():
			var clue:Dictionary=clues[ci];var a=int(clue.a)
			var line="Улика №"+str(ci+1)+": "+String(clue.get("text",_text(clue,n)))
			if clue.type=="at":
				var y=int(d[a])&(1<<int(clue.house))
				if y!=int(d[a]):
					_trace(trace,a,int(d[a]),y,"clue",line+" Поэтому допустим для «"+_name(a,n)+"» только дом "+str(int(clue.house)+1)+".",[],ci)
					if y==0:return false
					d[a]=y;change=true
				continue
			var b=int(clue.b)
			var old_a=int(d[a]);var old_b=int(d[b]);var left=0;var right=0
			for x in n:
				if ((old_a>>x)&1)==0:continue
				for y in n:
					if ((old_b>>y)&1)!=0 and _match(clue.type,x,y):left|=1<<x;right|=1<<y
			if left!=old_a:
				_trace(trace,a,old_a,left,"clue",line+" Для «"+_name(b,n)+"» остались дома "+_houses(old_b,n)+". Из вариантов для «"+_name(a,n)+"» убираем "+_houses(old_a&~left,n)+": ни один из этих домов не соответствует улике.",[b],ci)
			if right!=old_b:
				_trace(trace,b,old_b,right,"clue",line+" Для «"+_name(a,n)+"» остались дома "+_houses(old_a,n)+". Для «"+_name(b,n)+"» исключаем "+_houses(old_b&~right,n)+", поскольку они не образуют допустимую пару.",[a],ci)
			if left==0 or right==0:return false
			if left!=old_a or right!=old_b:d[a]=left;d[b]=right;change=true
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
# User-visible proof, not merely an answer returned by the solver. Every
# trace row records the actual domain modification and its concrete premise.
# The shared host displays label/message; longer traces remain available to
# a reader or training UI as explanation_steps.
static func _hint_result(n:int,i:int,h:int,steps:Array,label:String)->Dictionary:
	return {"id":"assign","type":"assign","category":floori(i/float(n)),"house":h,"value":i%n,"label":label,"message":label,"explanation":label,"explanation_steps":steps}

static func hint(v:Dictionary)->Dictionary:
	var n=int(v.n);var k=int(v.categories)
	var d=[];d.resize(n*k);d.fill((1<<n)-1)
	var trace=[]
	var original=[]
	for c in k:
		for h in n:
			var x=int(v.grid[c][h])
			if x>=0:
				d[c*n+x]&=1<<h
				_trace(trace,c*n+x,(1<<n)-1,1<<h,"given","На столе вы уже поставили «"+_name(c*n+x,n)+"» в дом №"+str(h+1)+".")
	original=d.duplicate()
	if not _propagate(d,n,k,v.clues,trace):
		var why="Выбранные фишки несовместимы с уликами."
		if not trace.is_empty():why+=" "+String(trace.back().reason)+" Проверьте прежние фишки."
		return {"id":"contradiction","label":why,"message":why,"explanation":why,"explanation_steps":trace}
	# Earliest genuinely forced placement, with actual chronological premises.
	for ti in trace.size():
		var entry:Dictionary=trace[ti];var i=int(entry.variable);var h=_single(int(entry.after))
		if i<0 or h<0 or entry.kind=="given":continue
		if int(v.grid[floori(i/float(n))][h])>=0:continue
		var why=String(entry.reason)+" Остался только дом №"+str(h+1)+" для «"+_name(i,n)+"»."
		return _hint_result(n,i,h,trace.slice(0,ti+1),why)
	var proof=solve(n,k,v.clues,v.grid)
	if proof.unknown:
		return {"id":"unknown","label":"Расчёт не завершён в пределах бюджета: подсказка не доказана.","message":"Расчёт не завершён в пределах бюджета: подсказка не доказана."}
	if proof.count==0:return {"id":"contradiction","label":"Ни один вариант не удовлетворяет всем уликам. Проверьте расстановку.","message":"Ни один вариант не удовлетворяет всем уликам. Проверьте расстановку."}
	if proof.count!=1:return {"id":"ambiguous","label":"Есть несколько согласованных вариантов. Однозначный ход из имеющихся условий не подтверждён."}
	var best=-1;var weight=100
	for i in d.size():
		var w=_pop(d[i])
		if w>1 and w<weight and int(v.grid[floori(i/float(n))][int(proof.solution[i])])<0:best=i;weight=w
	if best<0:return {}
	var goal=int(proof.solution[best])
	var branches=[]
	var reason_lines=PackedStringArray()
	# Refute each alternative separately, exposing actual contradictions
	# produced by propagation or a complete bounded search of that premise.
	for h in n:
		if h==goal or ((int(d[best])>>h)&1)==0:continue
		var branch=d.duplicate();branch[best]=1<<h
		var branch_trace=[]
		var premise="Допустим, «"+_name(best,n)+"» в доме №"+str(h+1)+"."
		_trace(branch_trace,best,int(d[best]),1<<h,"assumption",premise)
		if not _propagate(branch,n,k,v.clues,branch_trace):
			var cause=String(branch_trace.back().reason)
			branches.append({"variable":best,"assumption_house":h,"kind":"refuted","reason":premise+" "+cause+" Противоречие.","steps":branch_trace})
			reason_lines.append(premise+" "+cause+" Противоречие.")
		else:
			var res={"count":0,"solution":[],"unknown":false,"visited":0}
			_search(branch,n,k,v.clues,res,1,25000)
			if res.unknown or int(res.count)>0:return {"id":"unknown","label":"Одна из альтернатив не опровергнута в пределах проверки; однозначный ход не показан."}
			var cause=premise+" Полный поиск согласованных продолжений проверил "+str(res.visited)+" состояний; ни одного решения нет."
			branches.append({"variable":best,"assumption_house":h,"kind":"refuted","reason":cause,"steps":branch_trace,"visited":res.visited})
			reason_lines.append(cause)
	trace.append_array(branches)
	var why=" ".join(reason_lines)+" Остаётся дом №"+str(goal+1)+" для «"+_name(best,n)+"»."
	return _hint_result(n,best,goal,trace,why)
