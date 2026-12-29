extends RefCounted
const TITLES={"fifteen":"Пятнашки","klotski":"Клоцки","peg_solitaire":"Пасьянс с колышками","hanoi":"Ханойская башня","soma":"Куб Сома"}
const VARIANTS={"fifteen":[["3x3","3 × 3"],["4x4","4 × 4"],["5x5","5 × 5"]],"klotski":[["classic","Классический Хуа Жун Дао"],["garden","Сад камней"],["courtyard","Внутренний двор"]],"peg_solitaire":[["english","Английская, 33 лунки · дерево"],["european","Европейская, 37 лунок · дерево"],["triangle","Треугольная, 15 лунок · дерево"],["english_metal","Английская, 33 лунки · латунь"],["european_metal","Европейская, 37 лунок · латунь"],["triangle_metal","Треугольная, 15 лунок · латунь"]],"hanoi":[["3","3 диска"],["4","4 диска"],["5","5 дисков"],["6","6 дисков"],["7","7 дисков"],["8","8 дисков"]],"soma":[["cube","Куб 3 × 3 × 3"],["stair","Ступенчатый монолит"]]}
const SHAPES=[
[[0,0,0],[1,0,0],[0,1,0]],[[0,0,0],[1,0,0],[2,0,0],[0,1,0]],[[0,0,0],[1,0,0],[2,0,0],[1,1,0]],[[0,0,0],[1,0,0],[1,1,0],[2,1,0]],[[0,0,0],[1,0,0],[0,1,0],[0,0,1]],[[0,0,0],[1,0,0],[1,1,0],[1,1,1]],[[0,0,0],[1,0,0],[1,1,0],[1,1,-1]]]
const DIRS=[[1,0],[-1,0],[0,1],[0,-1]]
static func _ints(value:Variant)->Variant:
	if value is float and is_finite(value) and value==floor(value):return int(value)
	if value is Array:
		var out=[]
		for x in value:out.append(_ints(x))
		return out
	if value is Dictionary:
		var out={}
		for k in value:out[k]=_ints(value[k])
		return out
	return value
static func restored(s:Dictionary)->Dictionary:
	# JSON decodes numbers as float. Convert integral coordinates before
	# comparing arrays or constructing bit masks, without mutating caller.
	return _ints(s) if s.get("seed") is float or s.get("moves") is float else s
static func games()->Array:
	var out=[]
	for g in TITLES:
		var v=[]
		for row in VARIANTS[g]:v.append({"id":row[0],"title":row[1]})
		out.append({"id":g,"title":TITLES[g],"variants":v,"players":1,"description":{"fifteen":"Верните числа в порядок, сдвигая плитки в пустую ячейку.","klotski":"Выведите большой блок через ворота.","peg_solitaire":"Перепрыгивайте через колышек и снимайте его.","hanoi":"Перенесите башню на крайний стержень.","soma":"Соберите заданный объём из семи поликубов."}[g],"difficulty":3,"minutes":10,"luck":0,"deck_sizes":[]})
	return out
static func _action(type:String,parts:Array,label:String)->Dictionary:
	var bits=[]
	for p in parts:bits.append(str(p))
	return {"type":type,"id":type+"/"+"/".join(bits),"label":label,"args":parts}
static func _block(x:int,y:int,w:int,h:int)->Dictionary:return {"x":x,"y":y,"w":w,"h":h}
static func new_game(game:String,variant:String,seed:int,options:Dictionary={})->Dictionary:
	if not TITLES.has(game):return {}
	if variant=="":variant=VARIANTS[game][0][0]
	if not VARIANTS[game].any(func(v):return v[0]==variant):return {}
	var s={"game":game,"variant":variant,"seed":seed,"status":"playing","turn":0,"moves":0,"seconds":0.0}
	var rng=RandomNumberGenerator.new();rng.seed=seed
	match game:
		"fifteen":
			var n=int(variant[0]);s.n=n;s.tiles=range(1,n*n)+[0];s.proof=[]
			var last=-1
			for i in 55+n*12:
				var blank=s.tiles.find(0);var cand=_neighbors(blank,n,n)
				if cand.size()>1:cand.erase(last)
				var choice=cand[rng.randi_range(0,cand.size()-1)]
				s.proof.push_front(s.tiles[choice]);s.tiles[blank]=s.tiles[choice];s.tiles[choice]=0;last=blank
		"klotski":
			s.w=4;s.h=5;s.goal=[1,3]
			s.blocks=[_block(1,0,2,2),_block(0,0,1,2),_block(3,0,1,2),_block(0,2,1,2),_block(3,2,1,2),_block(1,2,2,1),_block(1,3,1,1),_block(2,3,1,1),_block(0,4,1,1),_block(3,4,1,1)]
			if variant!="classic":
				for i in (27 if variant=="garden" else 71):
					var moves=_klotski(s)
					var a=moves[rng.randi_range(0,moves.size()-1)].args
					s.blocks[a[0]].x+=a[1];s.blocks[a[0]].y+=a[2]
		"peg_solitaire":
			s.holes=_holes(variant);s.pegs=[];s.ball_material=str(options.get("ball_material","brass" if variant.ends_with("_metal") else "wood"))
			if not s.ball_material in ["wood","brass","steel"]:s.ball_material="wood"
			var shape=peg_shape(variant)
			var start=[0,0] if shape=="triangle" else ([2,0] if shape=="european" else [3,3])
			for p in s.holes:s.pegs.append(p!=start)
		"hanoi":
			s.n=int(variant);s.rods=[[],[],[]]
			for i in range(s.n,0,-1):s.rods[0].append(i)
		"soma":
			s.target=[]
			for y in 3:
				for x in 3:
					for z in 3:s.target.append([x+(1 if variant=="stair" and y==2 else 0),y,z])
			s.pieces=[]
			for i in 7:s.pieces.append({"placed":false,"rot":0,"at":[0,0,0]})
	return s
static func _neighbors(i:int,w:int,h:int)->Array:
	var out=[]
	for d in DIRS:
		var x=i%w+d[0];var y=i/w+d[1]
		if x>=0 and x<w and y>=0 and y<h:out.append(y*w+x)
	return out
static func peg_shape(variant:String)->String:return variant.trim_suffix("_metal")
static func _holes(variant:String)->Array:
	variant=peg_shape(variant)
	var out=[]
	if variant=="triangle":
		for y in 5:
			for x in y+1:out.append([x,y])
	else:
		for y in 7:
			for x in 7:
				if x in [2,3,4] or y in [2,3,4] or (variant=="european" and x in [1,5] and y in [1,5]):out.append([x,y])
	return out
static func _klotski(s:Dictionary)->Array:
	var out=[]
	for i in s.blocks.size():
		var b=s.blocks[i]
		for d in DIRS:
			var x=int(b.x)+d[0];var y=int(b.y)+d[1]
			if x<0 or y<0 or x+int(b.w)>int(s.w) or y+int(b.h)>int(s.h):continue
			var ok=true
			for j in s.blocks.size():
				if j==i:continue
				var c=s.blocks[j]
				if x<int(c.x)+int(c.w) and x+int(b.w)>int(c.x) and y<int(c.y)+int(c.h) and y+int(b.h)>int(c.y):ok=false;break
			if ok:out.append(_action("slide",[i,d[0],d[1]],"Сдвинуть блок %d"%[i+1]))
	return out
static func _peg(s:Dictionary)->Array:
	var out=[];var dirs=DIRS.duplicate()
	if peg_shape(s.variant)=="triangle":dirs=[[1,0],[-1,0],[0,1],[0,-1],[1,1],[-1,-1]]
	for i in s.holes.size():
		if not s.pegs[i]:continue
		var p=s.holes[i]
		for d in dirs:
			var m=s.holes.find([p[0]+d[0],p[1]+d[1]])
			var j=s.holes.find([p[0]+2*d[0],p[1]+2*d[1]])
			if m>=0 and j>=0 and s.pegs[m] and not s.pegs[j]:out.append(_action("jump",[i,m,j],"Перепрыгнуть %d → %d"%[i+1,j+1]))
	return out
static func orientations(piece:int)->Array:
	var out=[];var seen={}
	var perms=[[0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]
	for p in perms:
		var inversions=0
		for i in 3:
			for j in range(i+1,3):
				if p[i]>p[j]:inversions+=1
		for a in [-1,1]:
			for b in [-1,1]:
				for c in [-1,1]:
					if a*b*c!=(-1 if inversions%2 else 1):continue
					var cells=[];var lo=[100,100,100]
					for v in SHAPES[piece]:
						var q=[v[p[0]]*a,v[p[1]]*b,v[p[2]]*c]
						for j in 3:lo[j]=mini(lo[j],q[j])
						cells.append(q)
					for v in cells:
						for j in 3:v[j]-=lo[j]
					cells.sort()
					var key=JSON.stringify(cells)
					if not seen.has(key):seen[key]=true;out.append(cells)
	return out
static func rotate_index(piece:int,rot:int,axis:int,dir:int=1)->int:
	var rs=orientations(piece)
	if rot<0 or rot>=rs.size() or axis<0 or axis>2:return 0
	var out=[];var lo=[100,100,100]
	for c in rs[rot]:
		var q=c.duplicate();var a=(axis+1)%3;var b=(axis+2)%3
		q[a]=-dir*int(c[b]);q[b]=dir*int(c[a])
		for j in 3:lo[j]=mini(lo[j],q[j])
		out.append(q)
	for q in out:
		for j in 3:q[j]-=lo[j]
	out.sort();return rs.find(out)
static func cells(piece:int,rot:int,at:Array)->Array:
	var rs=orientations(piece)
	if rot<0 or rot>=rs.size():return []
	var out=[]
	for p in rs[rot]:out.append([p[0]+int(at[0]),p[1]+int(at[1]),p[2]+int(at[2])])
	return out
static func _occupied(s:Dictionary,exclude:int=-1)->Dictionary:
	var out={}
	for i in 7:
		if i==exclude or not s.pieces[i].placed:continue
		for p in cells(i,int(s.pieces[i].rot),s.pieces[i].at):out[str(p)]=true
	return out
static func can_place(s:Dictionary,piece:int,rot:int,at:Array)->bool:
	if piece<0 or piece>=7 or at.size()!=3:return false
	var occupied=_occupied(s,piece)
	var cs=cells(piece,rot,at)
	if cs.is_empty():return false
	for p in cs:
		if not p in s.target or occupied.has(str(p)):return false
	return true
static func _soma(s:Dictionary)->Array:
	var out=[]
	var occupied=_occupied(s)
	for i in 7:
		if s.pieces[i].placed:
			out.append(_action("remove",[i],"Вынуть деталь %d"%[i+1]))
			continue
		var rs=orientations(i)
		for rot in rs.size():
			for at in s.target:
				var ok=true
				for p in rs[rot]:
					var q=[p[0]+at[0],p[1]+at[1],p[2]+at[2]]
					if not q in s.target or occupied.has(str(q)):ok=false;break
				if ok:out.append(_action("place",[i,rot,at[0],at[1],at[2]],"Установить деталь %d"%[i+1]))
	return out
static func legal_actions(s:Dictionary,seat:int=0)->Array:
	s=restored(s)
	if seat!=0 or s.get("status","")!="playing":return []
	var out=[]
	match s.game:
		"fifteen":
			var n=int(s.n);var blank=s.tiles.find(0)
			for i in s.tiles.size():
				if i==blank:continue
				if i in _neighbors(blank,n,n):out.append(_action("slide",[s.tiles[i]],"Сдвинуть %d"%s.tiles[i]))
				elif i%n==blank%n or i/n==blank/n:out.append(_action("slide_line",[s.tiles[i]],"Сдвинуть ряд до %d"%s.tiles[i]))
		"klotski":return _klotski(s)
		"peg_solitaire":return _peg(s)
		"hanoi":
			for i in 3:
				if s.rods[i].is_empty():continue
				for j in 3:
					if i!=j and (s.rods[j].is_empty() or s.rods[i].back()<s.rods[j].back()):out.append(_action("lift",[i,j],"Стержень %d → %d"%[i+1,j+1]))
		"soma":return _soma(s)
	return out
static func apply_action(state:Dictionary,action:Dictionary)->Dictionary:
	var original=state;state=restored(state);action=_ints(action)
	if state.get("status","")!="playing":return {"ok":false,"state":original,"error":"finished"}
	var a={}
	# Placement checked directly instead of generating thousands of alternatives.
	if state.game=="soma":
		var arg=action.get("args",[])
		if action.get("type")=="place" and arg is Array and arg.size()==5 and arg.all(func(v):return v is int) and can_place(state,int(arg[0]),int(arg[1]),arg.slice(2)):
			a=_action("place",arg,"")
		elif action.get("type")=="remove" and arg is Array and arg.size()==1 and arg[0] is int and int(arg[0]) in range(7) and state.pieces[int(arg[0])].placed:a=_action("remove",arg,"")
		if not a.is_empty() and a.id!=action.get("id",""):a={}
	else:
		for candidate in legal_actions(state):
			if candidate.id==action.get("id",""):
				if action.has("args") and candidate.args!=action.args:break
				a=candidate;break
	if a.is_empty():return {"ok":false,"state":original,"error":"illegal move"}
	var s=state.duplicate(true);var q=a.args
	s.moves=int(s.moves)+1
	match s.game:
		"fifteen":
			var blank=s.tiles.find(0);var target=s.tiles.find(q[0]);var n=int(s.n)
			var delta=signi(target-blank) if target/n==blank/n else signi(target-blank)*n
			var moved=0
			while blank!=target:
				var at=blank+delta;var tile=s.tiles[at]
				s.tiles[blank]=tile;s.tiles[at]=0;blank=at;moved+=1
				if not s.proof.is_empty() and s.proof[0]==tile:s.proof.pop_front()
				else:s.proof.push_front(tile)
			if s.proof.size()>4096:s.proof=[]
			s.moves+=moved-1
			if s.tiles==range(1,n*n)+[0]:s.status="won"
		"klotski":
			s.blocks[q[0]].x+=q[1];s.blocks[q[0]].y+=q[2]
			if [s.blocks[0].x,s.blocks[0].y]==s.goal:s.status="won"
		"peg_solitaire":
			s.pegs[q[0]]=false;s.pegs[q[1]]=false;s.pegs[q[2]]=true
			if s.pegs.count(true)==1:s.status="won"
			elif _peg(s).is_empty():s.status="lost"
		"hanoi":
			s.rods[q[1]].append(s.rods[q[0]].pop_back())
			if s.rods[2].size()==int(s.n):s.status="won"
		"soma":
			var i=int(q[0])
			if a.type=="remove":s.pieces[i].placed=false
			else:s.pieces[i]={"placed":true,"rot":int(q[1]),"at":q.slice(2)}
			if s.pieces.all(func(p):return p.placed):s.status="won"
	return {"ok":true,"state":s,"error":""}
static func validate(s:Dictionary)->bool:
	s=restored(s)
	if not TITLES.has(s.get("game","")) or s.get("status","") not in ["playing","won","lost"] or not s.get("moves") is int or int(s.moves)<0:return false
	if not VARIANTS[s.game].any(func(v):return v[0]==s.get("variant","")):return false
	match s.game:
		"fifteen":
			var n=int(s.n);var a=s.tiles.duplicate();a.sort()
			return n in [3,4,5] and a==range(n*n) and solvable(s.tiles,n) and s.proof is Array and s.proof.size()<=4096
		"klotski":
			if s.blocks.size()!=10 or s.w!=4 or s.h!=5 or s.goal!=[1,3]:return false
			if [s.blocks[0].w,s.blocks[0].h]!=[2,2]:return false
			var used={}
			for b in s.blocks:
				if b.w<1 or b.h<1 or not [b.w,b.h] in [[1,1],[1,2],[2,1],[2,2]]:return false
				if b.x<0 or b.y<0 or b.x+b.w>s.w or b.y+b.h>s.h:return false
				for x in range(int(b.x),int(b.x+b.w)):
					for y in range(int(b.y),int(b.y+b.h)):
						var key="%d/%d"%[x,y]
						if used.has(key):return false
						used[key]=true
			return used.size()==18
		"peg_solitaire":
			return s.get("ball_material","brass" if str(s.variant).ends_with("_metal") else "wood") in ["wood","brass","steel"] and s.holes==_holes(s.variant) and s.pegs.size()==s.holes.size() and s.pegs.all(func(p):return p is bool) and s.pegs.count(true)>0
		"hanoi":
			if s.rods.size()!=3 or int(s.n) not in range(3,9):return false
			var all=[]
			for rod in s.rods:
				for i in rod.size():
					if i>0 and rod[i]>=rod[i-1]:return false
					all.append(rod[i])
			all.sort();return all==range(1,int(s.n)+1)
		"soma":
			if s.pieces.size()!=7 or s.target.size()!=27:return false
			var goal=[]
			for y in 3:
				for x in 3:
					for z in 3:goal.append([x+(1 if s.variant=="stair" and y==2 else 0),y,z])
			if goal!=s.target:return false
			for i in 7:
				if s.pieces[i].placed and not can_place(s,i,int(s.pieces[i].rot),s.pieces[i].at):return false
			return true
	return false
static func solvable(tiles:Array,n:int)->bool:
	var inv=0
	for i in tiles.size():
		if tiles[i]==0:continue
		for j in range(i+1,tiles.size()):
			if tiles[j]!=0 and tiles[i]>tiles[j]:inv+=1
	return inv%2==0 if n%2 else (inv+n-tiles.find(0)/n)%2==1
static func view(s:Dictionary,seat:int=0)->Dictionary:
	s=restored(s)
	var obs=s.duplicate(true);obs.erase("proof")
	obs.actions=legal_actions(s,seat) if s.game!="soma" else []
	obs.message=TITLES[s.game];obs.score={"moves":s.moves}
	if s.game=="hanoi":obs.optimum=(1<<int(s.n))-1
	if s.game=="soma":
		obs.shapes=SHAPES;obs.orientations=[]
		for i in 7:obs.orientations.append(orientations(i))
	return obs
## Worker-only complete proof. Uses unit tile slides (slide_line counts all
## its unit slides), individual jumps/disc transfers/block shifts/placements.
## minimum=-1 means no optimum proof; a timeout is never an impossibility proof.
static func solution(state:Dictionary,seat:int=0)->Dictionary:
	var s:=restored(state)
	var unknown:={"status":"unknown","path":[],"optimal":false,"nodes":0,"minimum":-1}
	if seat!=0 or not validate(s):return unknown
	if s.status=="won":return {"status":"solved","path":[],"optimal":true,"nodes":0,"minimum":0}
	if s.status=="lost":return {"status":"unsolvable","path":[],"optimal":false,"nodes":0,"minimum":-1}
	var solver=load("res://scripts/intellectual/mechanical/solver.gd")
	var result:Dictionary=solver.solve(s,200000)
	# Exact cover initially treats existing placements as fixed. That is a
	# useful hint, not proof this physical puzzle cannot be solved: removing
	# pieces is legal. Recover with a constructive reset (no magical new deal).
	if s.game=="soma" and result.get("status")!="solved":
		var t=s;var prefix=[]
		for i in 7:
			if not t.pieces[i].placed:continue
			var a=_action("remove",[i],"Вынуть деталь %d"%[i+1]);var r=apply_action(t,a)
			if not r.ok:return unknown
			prefix.append(a);t=r.state
		if not prefix.is_empty():
			var recovery:Dictionary=solver.solve(t,200000)
			var nodes_used=int(result.get("nodes",0))+int(recovery.get("nodes",0))
			if recovery.get("status")=="solved":
				result={"status":"solved","path":prefix+recovery.path,"optimal":false,"nodes":nodes_used,"note":"Существующие детали можно вынуть; кратчайший путь не доказан."}
			else:result={"status":"unknown","path":[],"optimal":false,"nodes":nodes_used}
	# A complete certificate is checked through the very same public actions
	# used by the physical surface, including actual terminal state.
	var path:Array=result.get("path",[])
	if result.get("status")=="solved":
		var t=s
		for a in path:
			var r=apply_action(t,a)
			if not r.ok:return unknown
			t=r.state
		if t.status!="won":return unknown
	result.minimum=path.size() if result.get("status")=="solved" and result.get("optimal",false) else -1
	return result
static func suggest(s:Dictionary,seat:int=0)->Dictionary:
	var result=solution(s,seat)
	return {} if result.get("path",[]).is_empty() else result.path[0]
