extends RefCounted
static func _mask(n:int,i:int)->int:
	var x=i%n;var y=floori(i/float(n))
	var m=1<<i
	if x>0:m|=1<<(i-1)
	if x<n-1:m|=1<<(i+1)
	if y>0:m|=1<<(i-n)
	if y<n-1:m|=1<<(i+n)
	return m
static func _count(v:int)->int:
	var k=0
	while v!=0:v&=v-1;k+=1
	return k
static func solve(n:int,board:int)->Dictionary:
	# Row-reduce A|b in GF(2); enumerate the affine nullspace exactly to
	# minimise Hamming weight. Largest supported board has 49 variables.
	var size=n*n
	var rows=[];var piv=[]
	for i in size:rows.append(_mask(n,i)|(((board>>i)&1)<<size))
	var row=0
	for col in size:
		var pivot=-1
		for j in range(row,size):
			if ((int(rows[j])>>col)&1)!=0:pivot=j;break
		if pivot<0:continue
		var tmp=rows[row];rows[row]=rows[pivot];rows[pivot]=tmp
		for j in size:
			if j!=row and ((int(rows[j])>>col)&1)!=0:rows[j]=int(rows[j])^int(rows[row])
		piv.append(col);row+=1
	for j in range(row,size):
		if ((int(rows[j])>>size)&1)!=0:return {"solvable":false}
	var particular=0
	for j in row:
		if ((int(rows[j])>>size)&1)!=0:particular|=1<<int(piv[j])
	var nulls=[]
	for c in size:
		if piv.has(c):continue
		var b=1<<c
		for j in row:
			if ((int(rows[j])>>c)&1)!=0:b|=1<<int(piv[j])
		nulls.append(b)
	var best=particular
	var weight=_count(best)
	for subset in (1<<nulls.size()):
		var x=particular
		for j in nulls.size():
			if ((subset>>j)&1)!=0:x^=int(nulls[j])
		var w=_count(x)
		if w<weight:weight=w;best=x
	var solution=[]
	for i in size:
		if ((best>>i)&1)!=0:solution.append(i)
	return {"solvable":true,"solution":solution,"minimum":weight,"nullity":nulls.size()}
static func start(v:String,seed:int,o:Dictionary)->Dictionary:
	var n=int(v.get_slice("x",0))
	if n not in [4,5,6,7]:return {}
	var level=clampi(int(o.get("difficulty",2)),1,3)
	var rng=RandomNumberGenerator.new();rng.seed=seed
	var target=[3,n,2*n][level-1]
	var best=0;var best_d=-1
	var optimal=0
	for attempt in 96:
		var b=0
		var p=[]
		while p.size()<mini(n*n,maxi(1,target+rng.randi_range(-1,3))):
			var i=rng.randi_range(0,n*n-1)
			if not p.has(i):p.append(i);b^=_mask(n,i)
		if b==0:continue
		var d=int(solve(n,b).minimum)
		if best_d<0 or absi(d-target)<best_d:best=b;best_d=absi(d-target);optimal=d
		if d==target:break
	if best==0:best=_mask(n,0);optimal=1
	return {"game":"lights_out","variant":v,"seed":seed,"status":"playing","turn":0,"moves":0,"n":n,"board":best,"initial":best,"optimal":optimal,"level":level}
static func actions(s:Dictionary)->Array:
	var a=[]
	for i in int(s.n)*int(s.n):a.append({"id":"press:"+str(i),"type":"press","cell":i,"label":"Переключить "+str(i+1)})
	return a
static func play(s:Dictionary,a:Dictionary)->Dictionary:
	var i=int(a.get("cell",-1))
	if a.get("type")!="press" or i<0 or i>=int(s.n)*int(s.n):return {}
	s.board=int(s.board)^_mask(s.n,i);s.moves=int(s.moves)+1
	if int(s.board)==0:s.status="won";s.winning_seats=[0]
	return s
static func valid(s:Dictionary)->bool:
	if s.get("game")!="lights_out" or int(s.get("n",0)) not in [4,5,6,7]:return false
	var limit=1<<(int(s.n)*int(s.n))
	return int(s.board)>=0 and int(s.board)<limit and int(s.initial)>0 and int(s.initial)<limit and int(s.moves)>=0 and ((s.status=="won")== (int(s.board)==0)) and bool(solve(s.n,s.board).solvable)
static func public_view(s:Dictionary,_seat:int)->Dictionary:
	var lit=[]
	for i in int(s.n)*int(s.n):lit.append(((int(s.board)>>i)&1)!=0)
	return {"n":s.n,"board":s.board,"lit":lit,"optimal":s.optimal,"level":s.level,"message":"Погасите все лампы"}
static func hint(v:Dictionary)->Dictionary:
	var h=solve(v.n,v.board)
	if not h.solvable or h.solution.is_empty():return {}
	return {"id":"press:"+str(h.solution[0]),"type":"press","cell":h.solution[0],"minimum":h.minimum,"explanation":"Первый ход кратчайшего GF(2) решения"}

