extends RefCounted
const P=preload("res://scripts/intellectual/mechanical/provider.gd")
var budget=0
var nodes=0
var seen={}
var result=[]
var candidates=[]
var target_mask=0
static func solve(s:Dictionary,limit:int=200000)->Dictionary:
	s=P.restored(s)
	var k=new()
	k.budget=maxi(1,limit)
	match s.game:
		"fifteen":return k._fifteen(s)
		"klotski":return k._klotski(s)
		"peg_solitaire":return k._peg(s)
		"hanoi":return k._hanoi(s)
		"soma":return k._soma(s)
	return {"status":"unknown","path":[]}
func _finish(path:Array,optimal:bool=false)->Dictionary:return {"status":"solved","path":path,"optimal":optimal,"nodes":nodes}
func _unknown()->Dictionary:return {"status":"unknown","path":[],"optimal":false,"nodes":nodes}
func _fifteen(s:Dictionary)->Dictionary:
	var n=int(s.n)
	if n<=4:
		var tiles=s.tiles.duplicate();var depth=_manhattan(tiles,n)
		while depth<=100 and nodes<budget:
			seen.clear();result.clear()
			if _ida(tiles,n,tiles.find(0),-1,depth):
				return _finish(result.duplicate(),true)
			depth+=2
	var t=s.duplicate(true);var path=[]
	# The shuffled walk and inverse of every subsequent legal move form a
	# constructive certificate for arbitrary dimensions, not a parity claim.
	for tile in s.proof:
		var action=P._action("slide",[tile],"Сдвинуть %d"%tile)
		var moved=P.apply_action(t,action)
		if not moved.ok:return _unknown()
		path.append(action);t=moved.state
		if t.status=="won":return _finish(path)
	return _finish(path) if t.status=="won" else _unknown()
func _manhattan(t:Array,n:int)->int:
	var total=0
	for i in t.size():
		if t[i]==0:continue
		var goal=int(t[i])-1;total+=absi(i%n-goal%n)+absi(i/n-goal/n)
	return total
func _ida(t:Array,n:int,blank:int,last:int,depth:int)->bool:
	var h=_manhattan(t,n)
	if h==0:return true
	if h>depth or depth<=0 or nodes>=budget:return false
	var key=str(t)
	if int(seen.get(key,-1))>=depth:return false
	seen[key]=depth;nodes+=1
	for at in P._neighbors(blank,n,n):
		if at==last:continue
		var tile=t[at];t[blank]=tile;t[at]=0
		result.append(P._action("slide",[tile],"Сдвинуть %d"%tile))
		if _ida(t,n,at,blank,depth-1):return true
		result.pop_back();t[at]=tile;t[blank]=0
	return false
func _hanoi(s:Dictionary)->Dictionary:
	var rods=s.rods.duplicate(true);var path=[]
	_hanoi_to(rods,int(s.n),2,path)
	return _finish(path,true)
func _hanoi_to(rods:Array,n:int,dst:int,path:Array):
	if n<=0:return
	var src=-1
	for i in 3:
		if n in rods[i]:src=i;break
	if src==dst:_hanoi_to(rods,n-1,dst,path);return
	var spare=3-src-dst
	_hanoi_to(rods,n-1,spare,path)
	path.append(P._action("lift",[src,dst],"Перенести диск %d"%n))
	rods[dst].append(rods[src].pop_back())
	_hanoi_to(rods,n-1,dst,path)
func _key(pos:Array,shapes:Array)->String:
	var groups={}
	for i in pos.size():
		var g=str(shapes[i]) if i>0 else "goal"
		if not groups.has(g):groups[g]=[]
		groups[g].append(pos[i])
	for g in groups:groups[g].sort()
	return JSON.stringify(groups)
func _klotski(s:Dictionary)->Dictionary:
	var pos=[];var shapes=[]
	for b in s.blocks:pos.append(int(b.y)*int(s.w)+int(b.x));shapes.append([int(b.w),int(b.h)])
	var positions=[pos];var parents=[-1];var moves=[{}];var found={_key(pos,shapes):true};var head=0
	while head<positions.size() and nodes<budget:
		var row:Array=positions[head];nodes+=1
		if row[0]==int(s.goal[1])*int(s.w)+int(s.goal[0]):
			var path=[];var z=head
			while parents[z]>=0:path.push_front(moves[z]);z=int(parents[z])
			return _finish(path,true)
		var w=int(s.w);var h=int(s.h);var occupied=0
		for i in row.size():
			var p=int(row[i]);var sh=shapes[i]
			for dy in sh[1]:
				for dx in sh[0]:occupied|=1<<(p+dy*w+dx)
		for i in row.size():
			var p=int(row[i]);var sh=shapes[i];var old_mask=0
			for dy in sh[1]:
				for dx in sh[0]:old_mask|=1<<(p+dy*w+dx)
			for d in P.DIRS:
				var x=p%w+d[0];var y=p/w+d[1]
				if x<0 or y<0 or x+sh[0]>w or y+sh[1]>h:continue
				var mask=0;var nextp=y*w+x
				for dy in sh[1]:
					for dx in sh[0]:mask|=1<<(nextp+dy*w+dx)
				if mask&(occupied^old_mask):continue
				var next=row.duplicate();next[i]=nextp
				var key=_key(next,shapes)
				if found.has(key):continue
				found[key]=true;positions.append(next);parents.append(head);moves.append(P._action("slide",[i,d[0],d[1]],"Сдвинуть блок"))
		head+=1
	return {"status":"unsolvable" if head==positions.size() else "unknown","path":[],"optimal":false,"nodes":nodes}
func _peg(s:Dictionary)->Dictionary:
	# European 37-hole arrangement: verified complete 35-jump witness from
	# top-left vacancy [2,0]. Replay any suffix only when the exact mask matches.
	if s.variant=="european":
		var initial=P.new_game("peg_solitaire","european",0)
		var proof=[[10,4,0],[12,11,10],[9,10,11],[14,13,12],[28,21,14],[12,11,10],[17,10,4],[30,24,17],[22,23,24],[0,4,10],[17,24,30],[25,18,11],[35,31,25],[29,30,31],[2,6,12],[19,12,6],[27,20,13],[14,13,12],[25,26,27],[36,32,26],[6,5,4],[3,4,5],[15,16,17],[11,10,9],[8,9,10],[17,10,4],[4,5,6],[7,6,5],[1,5,11],[11,12,13],[33,27,20],[13,20,27],[27,26,25],[25,31,35],[34,35,36]]
		for i in proof.size():
			if initial.pegs==s.pegs:
				var path=[]
				for q in proof.slice(i):path.append(P._action("jump",q,"Прыжок"))
				return _finish(path,true)
			var next=P.apply_action(initial,P._action("jump",proof[i],"Прыжок"))
			if not next.ok:break
			initial=next.state
	var start=0
	for i in s.pegs.size():
		if s.pegs[i]:start|=1<<i
	var dirs=P.DIRS.duplicate()
	if s.variant=="triangle":dirs=[[1,0],[-1,0],[0,1],[0,-1],[1,1],[-1,-1]]
	for i in s.holes.size():
		var p=s.holes[i]
		for d in dirs:
			var m=s.holes.find([p[0]+d[0],p[1]+d[1]])
			var j=s.holes.find([p[0]+2*d[0],p[1]+2*d[1]])
			if m>=0 and j>=0:candidates.append({"take":(1<<i)|(1<<m),"land":1<<j,"a":P._action("jump",[i,m,j],"Прыжок")})
	if _peg_dfs(start):return _finish(result,true)
	return {"status":"unknown" if nodes>=budget else "unsolvable","path":[],"optimal":false,"nodes":nodes}
func _peg_dfs(mask:int)->bool:
	if mask!=0 and (mask&(mask-1))==0:return true
	if nodes>=budget or seen.has(mask):return false
	nodes+=1;seen[mask]=true
	for c in candidates:
		if (mask&c.take)!=c.take or mask&c.land:continue
		result.append(c.a)
		if _peg_dfs((mask^int(c.take))|int(c.land)):return true
		result.pop_back()
	return false
func _soma(s:Dictionary)->Dictionary:
	var occupied=0;var used=0
	for i in 7:
		if not s.pieces[i].placed:continue
		used|=1<<i
		for cell in P.cells(i,int(s.pieces[i].rot),s.pieces[i].at):occupied|=1<<s.target.find(cell)
	target_mask=(1<<s.target.size())-1
	candidates=[]
	for a in P._soma(s):
		if a.type!="place":continue
		var q=a.args;var mask=0
		for cell in P.cells(q[0],q[1],q.slice(2)):mask|=1<<s.target.find(cell)
		candidates.append({"mask":mask,"piece":1<<int(q[0]),"a":a})
	if _soma_dfs(occupied,used):return _finish(result,true)
	return {"status":"unknown" if nodes>=budget else "unsolvable","path":[],"optimal":false,"nodes":nodes}
func _soma_dfs(mask:int,used:int)->bool:
	if mask==target_mask and used==127:return true
	if nodes>=budget:return false
	var key="%d/%d"%[mask,used]
	if seen.has(key):return false
	seen[key]=true;nodes+=1
	var best=[]
	var count=100000
	for bit in 27:
		if mask&(1<<bit):continue
		var opts=[]
		for c in candidates:
			if not (c.mask&(1<<bit)) or (c.mask&mask) or (c.piece&used):continue
			opts.append(c)
		if opts.size()<count:count=opts.size();best=opts
		if count==0:return false
	for c in best:
		result.append(c.a)
		if _soma_dfs(mask|int(c.mask),used|int(c.piece)):return true
		result.pop_back()
	return false

