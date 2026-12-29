extends RefCounted
const DX=[0,1,0,-1]
const DY=[-1,0,1,0]
static func _step(n:int,p:int,d:int)->int:
	var x=p%n+int(DX[d]);var y=floori(p/float(n))+int(DY[d])
	return -1 if x<0 or y<0 or x>=n or y>=n else y*n+x
static func _wall(w:Array,n:int,p:int,d:int)->void:
	var q=_step(n,p,d)
	w[p]=int(w[p])|(1<<d)
	if q>=0:w[q]=int(w[q])|(1<<((d+2)%4))
static func _slide(n:int,w:Array,r:Array,i:int,d:int)->int:
	var p=int(r[i])
	while ((int(w[p])>>d)&1)==0:
		var q=_step(n,p,d)
		if q<0 or r.any(func(value):return int(value)==q):break
		p=q
	return p
static func _pack(r:Array)->int:
	var k=0
	for i in r.size():k|=int(r[i])<<(8*i)
	return k
static func _unpack(k:int)->Array:
	var r=[]
	for i in 4:r.append((k>>(i*8))&255)
	return r
static func solve(n:int,w:Array,r:Array,robot:int,target:int,budget:int=180000)->Dictionary:
	# Uniform-cost BFS over all four labeled robot positions. First found
	# goal is mathematically optimal. Budget exit is UNKNOWN, never "impossible".
	var start=_pack(r)
	var queue=[start];var parents={start:-1};var moves={}
	var head=0
	var goal=-1
	while head<queue.size() and head<budget:
		var key:int=queue[head];head+=1
		var pos=_unpack(key)
		if int(pos[robot])==target:goal=key;break
		for i in 4:
			for d in 4:
				var p=_slide(n,w,pos,i,d)
				if p==pos[i]:continue
				var next=(key&~(255<<(8*i)))|(p<<(8*i))
				if parents.has(next):continue
				parents[next]=key;moves[next]=i*4+d;queue.append(next)
				if queue.size()>budget*2:
					return {"status":"unknown","visited":head,"reason":"memory_budget"}
	if goal<0:return {"status":"unreachable" if head==queue.size() else "unknown","visited":head}
	var steps=[]
	var walk=goal
	while walk!=start:
		var a=int(moves[walk]);steps.push_front({"id":"slide:"+str(a),"type":"slide","robot":floori(a/4.0),"direction":a%4})
		walk=int(parents[walk])
	return {"status":"solved","actions":steps,"minimum":steps.size(),"visited":head}
static func start(v:String,seed:int,o:Dictionary)->Dictionary:
	var n=int(v.get_slice("x",0))
	if n not in [8,10,12]:return {}
	var rng=RandomNumberGenerator.new();rng.seed=seed
	var level=clampi(int(o.get("difficulty",2)),1,3)
	var w=[];w.resize(n*n);w.fill(0)
	for i in n*n:
		for d in 4:
			if _step(n,i,d)<0:_wall(w,n,i,d)
	# Rectangular board with authored wall corners, reciprocal wall bits.
	for i in n+2:
		var p=rng.randi_range(n+1,n*n-n-2)
		var d=rng.randi_range(0,3)
		_wall(w,n,p,d);_wall(w,n,p,(d+1)%4)
	var best={}
	var best_distance=-1
	for attempt in 26:
		var r=[]
		while r.size()<4:
			var p=rng.randi_range(0,n*n-1)
			if not r.has(p):r.append(p)
		var walk=r.duplicate()
		var last=0
		for j in 3+level:
			var avail=[]
			for i in 4:
				for d in 4:
					var dest=_slide(n,w,walk,i,d)
					if dest!=walk[i]:avail.append([i,dest])
			if avail.is_empty():break
			var a=avail[rng.randi_range(0,avail.size()-1)]
			last=int(a[0]);walk[last]=a[1]
		var target=int(walk[last])
		if target==int(r[last]):continue
		var sol=solve(n,w,r,last,target,45000)
		if sol.status!="solved":continue
		if int(sol.minimum)>best_distance:
			best={"game":"ricochet","variant":v,"seed":seed,"status":"playing","turn":0,"moves":0,"n":n,"walls":w.duplicate(),"robots":r.duplicate(),"original":r.duplicate(),"target_robot":last,"target":target,"optimal":int(sol.minimum),"certificate":sol.actions,"level":level}
			best_distance=int(sol.minimum)
		if best_distance>=maxi(2,level+1):break
	if not best.is_empty():return best
	# Fallback is still a genuine generated puzzle and actual optimal path.
	var r=[0,n-1,n*(n-1),n*n-1]
	for i in 4:
		for d in 4:
			var dst=_slide(n,w,r,i,d)
			if dst!=r[i]:return {"game":"ricochet","variant":v,"seed":seed,"status":"playing","turn":0,"moves":0,"n":n,"walls":w,"robots":r,"original":r.duplicate(),"target_robot":i,"target":dst,"optimal":1,"certificate":[{"type":"slide","id":"slide:"+str(i*4+d),"robot":i,"direction":d}],"level":level}
	return {}
static func actions(s:Dictionary)->Array:
	var a=[]
	for i in 4:
		for d in 4:
			if _slide(s.n,s.walls,s.robots,i,d)!=int(s.robots[i]):a.append({"type":"slide","id":"slide:"+str(i*4+d),"robot":i,"direction":d,"label":"Робот "+str(i+1)+" "+["↑","→","↓","←"][d]})
	return a
static func play(s:Dictionary,a:Dictionary)->Dictionary:
	if a.get("type")!="slide":return {}
	var i=int(a.get("robot",-1));var d=int(a.get("direction",-1))
	if i<0 or i>3 or d<0 or d>3:return {}
	var dst=_slide(s.n,s.walls,s.robots,i,d)
	if dst==int(s.robots[i]):return {}
	s.robots[i]=dst;s.moves=int(s.moves)+1
	if int(s.robots[int(s.target_robot)])==int(s.target):s.status="won";s.winning_seats=[0]
	return s
static func valid(s:Dictionary)->bool:
	if s.get("game")!="ricochet" or int(s.get("n",0)) not in [8,10,12]:return false
	var n=int(s.n)
	if s.walls.size()!=n*n or s.robots.size()!=4 or int(s.target_robot)<0 or int(s.target_robot)>3 or int(s.target)<0 or int(s.target)>=n*n:return false
	var seen={}
	for p in s.robots:
		if int(p)<0 or int(p)>=n*n or seen.has(int(p)):return false
		seen[int(p)]=true
	for p in n*n:
		for d in 4:
			var q=_step(n,p,d);var wall=((int(s.walls[p])>>d)&1)!=0
			if q<0:
				if not wall:return false
			elif wall!=(((int(s.walls[q])>>((d+2)%4))&1)!=0):return false
	return (s.status=="won")== (int(s.robots[int(s.target_robot)])==int(s.target))
static func public_view(s:Dictionary,_seat:int)->Dictionary:
	return {"n":s.n,"walls":s.walls.duplicate(),"robots":s.robots.duplicate(),"target_robot":s.target_robot,"target":s.target,"optimal":s.optimal,"message":"Доставьте указанного робота на цель"}
static func hint(v:Dictionary)->Dictionary:
	var r=solve(v.n,v.walls,v.robots,v.target_robot,v.target)
	if r.status!="solved" or r.actions.is_empty():return {"status":r.status}
	var a:Dictionary=r.actions[0];a.minimum=r.minimum;return a

