extends RefCounted
## Coordinates use centered doubled integer lattice; orientation uses signed
## basis indices. All moves are exact determinant +1 permutations.
const GAMES=["rubik","ghost_cube","square1","hypercube4"]
const TITLES=["Кубик Рубика","Ghost Cube","Square-1","Гиперкуб 3⁴"]
const VARIANTS=[["2x2","3x3","4x4","5x5","6x6","7x7"],["classic"],["classic"],["3x3x3x3"]]
static func games()->Array:
	var out=[]
	for i in GAMES.size():
		var v=[]
		for id in VARIANTS[i]:v.append({"id":id,"title":id.replace("x","×") if id!="classic" else "Классический"})
		out.append({"id":GAMES[i],"title":TITLES[i],"variants":v,"players":1,"description":["Цветные слои и точные повороты","Асимметричные разрезы и восстановление формы","Угловые сегменты и центральный срез","Восемь трёхмерных ячеек в четырёх измерениях"][i],"difficulty":[3,4,4,5][i],"minutes":[15,30,30,60][i],"luck":0})
	return out
static func _coords(i:int,n:int,d:int)->Array:
	var p=[]
	for j in d:
		p.append((i%n)*2-(n-1));i/=n
	return p
static func _solved(game:String,variant:String,seed:int)->Dictionary:
	var d:=4 if game=="hypercube4" else 3
	var n:=int(variant[0]) if game=="rubik" else 3
	var s={"game":game,"variant":variant,"seed":seed,"status":"playing","turn":0,"n":n,"dim":d,"moves":0,"elapsed_ms":0,"history":[],"inverse":[],"scramble":[]}
	if game=="square1":
		s["top"]=[];s["bottom"]=[];s["middle"]=0
		for i in 8:
			for j in (2 if i%2==0 else 1):
				s.top.append(i);s.bottom.append(i+8)
	else:
		var pieces=[]
		for i in int(pow(n,d)):
			var p=_coords(i,n,d)
			if not p.has(n-1) and not p.has(1-n):continue
			pieces.append({"id":i,"home":p.duplicate(),"pos":p,"basis":range(1,d+1)})
		s["pieces"]=pieces
	return s
static func _move(a:int,b:int,layer:int,quarter:int,cell_axis:int=-1)->Dictionary:
	var id="turn:%d:%d:%d:%d:%d"%[a,b,layer,quarter,cell_axis]
	var names=["X","Y","Z","W"]
	var label=names[a]+names[b]+" "+str(layer)+(" +90°" if quarter>0 else " −90°")
	if cell_axis>=0:label=names[cell_axis]+("+" if layer>0 else "−")+" · "+names[a]+names[b]+(" +" if quarter>0 else " −")
	return {"id":id,"type":"turn","a":a,"b":b,"layer":layer,"q":quarter,"cell_axis":cell_axis,"label":label}
static func _slice_ok(s:Dictionary)->bool:
	return s.top[11]!=s.top[0] and s.top[5]!=s.top[6] and s.bottom[11]!=s.bottom[0] and s.bottom[5]!=s.bottom[6]
static func legal_actions(s:Dictionary,seat:int=0)->Array:
	var out=[]
	if seat!=0 or s.get("status","")!="playing":return out
	if s.game=="square1":
		for row in ["top","bottom"]:
			for step in range(-5,7):
				if step==0:continue
				out.append({"id":"%s:%d"%[row,step],"type":"rotate","row":row,"steps":step,"label":"%s %d"%[row,step]})
		if _slice_ok(s):out.append({"id":"slice","type":"slice","label":"/"})
	else:
		var d:int=s.dim;var edge:int=s.n-1
		for c in d:
			for layer in range(-edge,edge+1,2):
				for a in d:
					for b in range(a+1,d):
						if c in [a,b]:continue
						for q in [-1,1]:out.append(_move(a,b,layer,q,c))
	return out
static func _roll(a:Array,n:int)->Array:
	var result=[]
	for i in a.size():result.append(a[posmod(i-n,a.size())])
	return result
static func _inverse(a:Dictionary)->Dictionary:
	match a.type:
		"turn":return _move(a.a,a.b,a.layer,-a.q,a.cell_axis)
		"rotate":return {"id":"%s:%d"%[a.row,-a.steps if a.steps!=6 else 6],"type":"rotate","row":a.row,"steps":-a.steps if a.steps!=6 else 6,"label":"Обратный поворот"}
		_:return {"id":"slice","type":"slice","label":"/"}
static func _rot(p:Array,a:int,b:int,q:int)->void:
	var old:int=p[a];p[a]=-q*int(p[b]);p[b]=q*old
static func _rot_basis(p:Array,a:int,b:int,q:int)->void:
	for j in p.size():
		var v:int=p[j];var sg:=1 if v>0 else -1
		if abs(v)==a+1:p[j]=sg*q*(b+1)
		elif abs(v)==b+1:p[j]=-sg*q*(a+1)
static func _advance(s:Dictionary,a:Dictionary)->void:
	match a.type:
		"turn":
			for p in s.pieces:
				if p.pos[a.cell_axis]!=a.layer:continue
				_rot(p.pos,a.a,a.b,a.q);_rot_basis(p.basis,a.a,a.b,a.q)
		"rotate":s[a.row]=_roll(s[a.row],a.steps)
		"slice":
			var t=s.top.slice(0,6);var b=s.bottom.slice(0,6);t.reverse();b.reverse()
			s.top=b+s.top.slice(6);s.bottom=t+s.bottom.slice(6);s.middle=1-s.middle
static func new_game(game:String,variant:String,seed:int,options:Dictionary={})->Dictionary:
	if not game in GAMES:return {}
	var k=GAMES.find(game)
	if not variant in VARIANTS[k]:return {}
	var s=_solved(game,variant,seed)
	if options.has("setup_sequence"):
		if not game in ["rubik","ghost_cube"] or not options.setup_sequence is String:return {}
		var actions=parse_notation(s,options.setup_sequence)
		if actions.is_empty():return {}
		for a in actions:_advance(s,a);s.scramble.append(a.id);s.inverse.push_front(_inverse(a))
		return s
	if options.get("mode","random")=="solved":return s
	var rng=RandomNumberGenerator.new();rng.seed=seed
	var n=clampi(int(options.get("scramble_length",35 if game=="hypercube4" else (20 if game=="square1" else 15+int(s.n)*5))),1,120)
	var prev=""
	for i in n:
		var actions=legal_actions(s).filter(func(x):return x.id!=prev)
		if actions.is_empty():break
		var a=actions[rng.randi_range(0,actions.size()-1)]
		if game=="square1":
			# Uniformly picking among 22 ring turns and one slash would
			# overwhelmingly produce superficial rotations. Scramble with
			# actual aligned seams and repeated exchanges of angular sectors.
			var preferred=[]
			for candidate in actions:
				if candidate.type=="slice" and (i%3==2 or i==n-1):preferred=[candidate];break
				if candidate.type=="rotate" and candidate.row==("top" if i%3==0 else "bottom"):
					var row=_roll(s[candidate.row],candidate.steps)
					if row[11]!=row[0] and row[5]!=row[6]:preferred.append(candidate)
			if not preferred.is_empty():a=preferred[rng.randi_range(0,preferred.size()-1)]
		_advance(s,a);s.scramble.append(a.id);var rev=_inverse(a);s.inverse.push_front(rev);prev=rev.id
	if solved(s):
		var a=legal_actions(s)[0]
		if game=="square1":
			for candidate in legal_actions(s):
				if candidate.type=="slice":a=candidate;break
			if a.type!="slice":
				# Restore both seams first, then execute a nontrivial half turn.
				for row in ["top","bottom"]:
					for candidate in legal_actions(s):
						if candidate.type!="rotate" or candidate.row!=row:continue
						var p=_roll(s[row],candidate.steps)
						if p[11]==p[0] or p[5]==p[6]:continue
						_advance(s,candidate);s.scramble.append(candidate.id);s.inverse.push_front(_inverse(candidate));break
				a=legal_actions(s).back()
		_advance(s,a);s.scramble.append(a.id);s.inverse.push_front(_inverse(a))
	return s
static func solved(s:Dictionary)->bool:
	if s.game=="square1":
		# Exact cube-shaped reference including central equator. Whole-layer
		# rotations are solved if the ordered IDs are a cyclic solved ring.
		if s.middle!=0:return false
		var ref=_solved(s.game,s.variant,s.seed)
		return s.top==ref.top and s.bottom==ref.bottom
	for p in s.pieces:
		if s.game=="ghost_cube":
			if p.pos!=p.home or p.basis!=range(1,s.dim+1):return false
		else:
			# Face-colour equality, not identity of indistinguishable interior
			# centre cubies (important for 4×4 and larger).
			for j in s.dim:
				if abs(int(p.home[j]))!=int(s.n)-1:continue
				var norm:int=p.basis[j]*signi(p.home[j])
				if norm!=signi(p.home[j])*(j+1):return false
				if p.pos[j]!=p.home[j]:return false
	return true
static func apply_action(state:Dictionary,action:Dictionary)->Dictionary:
	if not validate(state):return {"ok":false,"state":state,"error":"Повреждённое состояние"}
	var found={}
	for a in legal_actions(state):
		if a.id==action.get("id",""):found=a;break
	if found.is_empty():return {"ok":false,"state":state,"error":"Недопустимый поворот"}
	for k in ["type","a","b","layer","q","cell_axis","row","steps"]:
		if action.has(k) and action[k]!=found.get(k):return {"ok":false,"state":state,"error":"Подмена параметров"}
	var s=state.duplicate(true);_advance(s,found);s.history.append(found.id);s.moves+=1
	var rev=_inverse(found)
	if not s.inverse.is_empty() and s.inverse.front().id==found.id:s.inverse.pop_front()
	else:s.inverse.push_front(rev)
	if action.has("elapsed_ms") and action.elapsed_ms is int:s.elapsed_ms=maxi(s.elapsed_ms,clampi(action.elapsed_ms,0,86400000))
	if solved(s):s.status="won"
	return {"ok":true,"state":s,"error":""}
static func suggest(s:Dictionary,seat:int=0)->Dictionary:
	if seat!=0 or s.status!="playing" or s.inverse.is_empty():return {}
	return s.inverse[0].duplicate(true)
static func view(s:Dictionary,seat:int=0)->Dictionary:
	if not validate(s):return {}
	var v=s.duplicate(true);v.erase("inverse")
	v["actions"]=legal_actions(s,seat);v["message"]="Повороты: "+str(s.moves)
	v["score"]={"moves":s.moves,"elapsed_ms":s.elapsed_ms}
	if s.game=="square1":v["shape"]=_square_info(s)
	v["notation"]=notation(s)
	return v
static func _basis_ok(b:Array,d:int)->bool:
	if b.size()!=d:return false
	var seen={};var inversions=0;var negative=0
	for i in d:
		if not b[i] is int or absi(b[i]) not in range(1,d+1) or seen.has(absi(b[i])):return false
		seen[absi(b[i])]=true
		if b[i]<0:negative+=1
		for j in range(i):
			if absi(b[j])>absi(b[i]):inversions+=1
	return (negative+inversions)%2==0
static func validate(s:Dictionary)->bool:
	if not s.get("game","") in GAMES:return false
	var k=GAMES.find(s.game)
	if not s.get("variant","") in VARIANTS[k] or not s.get("status","") in ["playing","won"]:return false
	if not s.get("moves",null) is int or s.moves<0 or s.get("turn")!=0:return false
	if not s.get("seed",null) is int or not s.get("elapsed_ms",null) is int or s.elapsed_ms<0:return false
	for field in ["history","inverse","scramble"]:
		if not s.get(field) is Array:return false
	if s.history.size()!=s.moves:return false
	if s.game=="square1":
		var seen={}
		for row in ["top","bottom"]:
			var p=s.get(row,[])
			if p.size()!=12:return false
			for i in 12:
				var x=p[i]
				if not x is int or x<0 or x>15:return false
				seen[x]=int(seen.get(x,0))+1
				if x%2==0 and p[posmod(i-1,12)]!=x and p[(i+1)%12]!=x:return false
		for i in 16:
			if seen.get(i,0)!=(2 if i%2==0 else 1):return false
		return s.get("middle") in [0,1] and (s.status!="won" or solved(s))
	var n:=int(s.get("n",0));var d:=int(s.get("dim",0))
	if d!=(4 if s.game=="hypercube4" else 3) or n!=(int(s.variant[0]) if s.game=="rubik" else 3):return false
	var expected=int(pow(n,d)-pow(n-2,d));var pieces=s.get("pieces",[])
	if pieces.size()!=expected:return false
	var ids={};var occupied={}
	for p in pieces:
		if not p.id is int or p.id<0 or p.id>=int(pow(n,d)) or ids.has(p.id):return false
		var home=_coords(p.id,n,d)
		if p.home!=home or p.pos.size()!=d or not home.has(n-1) and not home.has(1-n):return false
		if not _basis_ok(p.basis,d):return false
		var pos=p.pos;var key=str(pos)
		if occupied.has(key):return false
		for j in d:
			if not pos[j] is int or pos[j] not in range(1-n,n,2):return false
			var ax=absi(p.basis[j])-1
			if pos[ax]!=signi(p.basis[j])*home[j]:return false
		occupied[key]=true;ids[p.id]=true
	return true


static func _pieces(row:Array)->Array:
	var out=[]
	for i in 12:
		if row[i]!=row[posmod(i-1,12)]:out.append(row[i])
	return out
static func _parity(a:Array)->int:
	var count=0
	for i in a.size():
		for j in range(i):
			if a[j]>a[i]:count+=1
	return count%2
static func _square_info(s:Dictionary)->Dictionary:
	var corners=[];var edges=[];var shape:=true
	for row in [s.top,s.bottom]:
		var ordered=_pieces(row)
		if ordered.size()!=8:shape=false
		else:
			for i in 8:
				if ordered[i]%2==ordered[(i+1)%8]%2:shape=false
			# Align to a corner to make permutation parity unambiguous at
			# a cube-shape seam, independent of whole-ring rotations.
			if ordered[0]%2!=0:ordered=_roll(ordered,1)
		for id in ordered:
			if id%2==0:corners.append(id)
			else:edges.append(id)
	return {"cube_shaped":shape,"slice_allowed":_slice_ok(s),"permutation_mismatch":(_parity(corners)!=_parity(edges)) if shape else null}

static func notation(s:Dictionary)->Array:
	var out=[]
	for id in s.history:
		var b=str(id).split(":")
		if b[0]=="slice":out.append("/")
		elif b[0] in ["top","bottom"]:out.append("(%s,%s)"%[b[1] if b[0]=="top" else "0",b[1] if b[0]=="bottom" else "0"])
		elif b.size()==6:
			var a=int(b[1]);var x=int(b[2]);var layer=int(b[3]);var q=int(b[4]);var c=int(b[5])
			if s.dim==4:out.append("%s%s:%s%s%s"%["XYZW"[c],"+" if layer>0 else ("−" if layer<0 else "0"),"XYZW"[a],"XYZW"[x],"+" if q>0 else "−"])
			elif abs(layer)==s.n-1:
				var name=[["L","R"],["D","U"],["B","F"]][c][1 if layer>0 else 0]
				var clockwise=signi(layer)*q*(1 if ((a+1)%3==x) else -1)<0
				out.append(name if clockwise else name+"'")
			else:out.append("%s[%d]%s"%["XYZ"[c],(layer+s.n-1)/2+1,"+" if q>0 else "−"])
	return out


# Standard outer-face notation and Rw-style multi-slice turns for exercises.
# Wide turns are exact commuting single-layer quarter turns in the model.
static func parse_notation(s:Dictionary,sequence:String)->Array:
	var out=[]
	if sequence.length()>4096:return []
	for token in sequence.replace("
"," ").split(" ",false):
		var name:=token
		var double:=name.ends_with("2")
		var rev:=name.ends_with("'")
		if double or rev:name=name.substr(0,name.length()-1)
		var wide:=1
		if name.ends_with("w"):wide=2;name=name.substr(0,name.length()-1)
		var axis:Dictionary={"R":[0,1],"L":[0,-1],"U":[1,1],"D":[1,-1],"F":[2,1],"B":[2,-1]}
		if not axis.has(name) or wide>=s.n:return []
		var c:int=axis[name][0];var sg:int=axis[name][1];var ab=[]
		for j in 3:
			if j!=c:ab.append(j)
		var q:int=-sg*(1 if ((ab[0]+1)%3==ab[1]) else -1)*(-1 if rev else 1)
		for count in (2 if double else 1):
			for i in wide:out.append(_move(ab[0],ab[1],sg*(s.n-1-2*i),q,c))
	return out
