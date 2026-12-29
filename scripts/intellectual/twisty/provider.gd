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
			var c:int=a.cell_axis;var layer:int=a.layer;var x:int=a.a;var y:int=a.b;var q:int=a.q
			for p in s.pieces:
				var pos:Array=p.pos
				if pos[c]!=layer:continue
				_rot(pos,x,y,q);_rot_basis(p.basis,x,y,q)
		"rotate":s[a.row]=_roll(s[a.row],a.steps)
		"slice":
			var t=s.top.slice(0,6);var b=s.bottom.slice(0,6);t.reverse();b.reverse()
			s.top=b+s.top.slice(6);s.bottom=t+s.bottom.slice(6);s.middle=1-s.middle
static func new_game(game:String,variant:String,seed:int,options:Dictionary={})->Dictionary:
	if not game in GAMES:return {}
	var k=GAMES.find(game)
	if not variant in VARIANTS[k]:return {}
	var s=_solved(game,variant,seed)
	# Exact authored exercise states from legal IDs, independent of any
	# stored player history. Each step is revalidated by normal rules.
	if options.has("setup_actions"):
		var sequence:Variant=options.setup_actions
		if not sequence is Array or sequence.is_empty() or sequence.size()>2048:return {}
		for id in sequence:
			var a:=_find_action(s,id)
			if a.is_empty():return {}
			_advance(s,a);s.scramble.append(a.id);s.inverse.push_front(_inverse(a))
		return s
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
	# Lattice turns are independent of puzzle state. Reuse immutable action
	# dictionaries for one scramble, preserving exact old ordering and RNG.
	var lattice_actions:=legal_actions(s) if game!="square1" else []
	for i in n:
		var actions=(legal_actions(s) if game=="square1" else lattice_actions).filter(func(x):return x.id!=prev)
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
	var d:int=s.dim;var edge:int=s.n-1;var ghost:bool=s.game=="ghost_cube"
	var identity:=range(1,d+1)
	for p in s.pieces:
		if ghost:
			if p.pos!=p.home or p.basis!=identity:return false
		else:
			# Face-colour equality, not identity of indistinguishable interior
			# centre cubies (important for 4×4 and larger).
			for j in d:
				if absi(p.home[j])!=edge:continue
				var norm:int=p.basis[j]*signi(p.home[j])
				if norm!=signi(p.home[j])*(j+1):return false
				if p.pos[j]!=p.home[j]:return false
	return true
static func _find_action(s:Dictionary,id:Variant)->Dictionary:
	if not id is String or s.status!="playing":return {}
	if s.game=="square1":
		for a in legal_actions(s):
			if a.id==id:return a
		return {}
	var bits:=str(id).split(":")
	if bits.size()!=6 or bits[0]!="turn":return {}
	for i in range(1,6):
		if not bits[i].is_valid_int():return {}
	var a:=int(bits[1]);var b:=int(bits[2]);var layer:=int(bits[3]);var q:=int(bits[4]);var c:=int(bits[5])
	var d:int=s.dim;var edge:int=s.n-1
	if a<0 or b<=a or b>=d or c<0 or c>=d or c==a or c==b:return {}
	if absi(layer)>edge or (layer+edge)%2!=0 or absi(q)!=1:return {}
	var action:=_move(a,b,layer,q,c)
	return action if action.id==id else {}

static func apply_action(state:Dictionary,action:Dictionary)->Dictionary:
	if not validate(state):return {"ok":false,"state":state,"error":"Повреждённое состояние"}
	var found:=_find_action(state,action.get("id",""))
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
	var v:=s.duplicate();v.erase("inverse");v=v.duplicate(true)
	v["actions"]=legal_actions(s,seat);v["message"]="Повороты: "+str(s.moves)
	v["score"]={"moves":s.moves,"elapsed_ms":s.elapsed_ms}
	if s.game=="square1":v["shape"]=_square_info(s)
	v["notation"]=notation(s)
	return v
static func _basis_ok(b:Array,d:int)->bool:
	if b.size()!=d:return false
	var seen:=0;var parity:=0
	for i in d:
		if not b[i] is int:return false
		var v:int=b[i];var ax:=absi(v)
		if ax<1 or ax>d:return false
		var bit:=1<<(ax-1)
		if seen&bit:return false
		seen|=bit
		if v<0:parity^=1
		for j in range(i):
			if absi(b[j])>ax:parity^=1
	return parity==0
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
	var total:=int(pow(n,d));var expected:=total-int(pow(n-2,d))
	var pieces:Variant=s.get("pieces",[])
	if not pieces is Array or pieces.size()!=expected:return false
	var ids:=PackedByteArray();ids.resize(total)
	var occupied:=PackedByteArray();occupied.resize(total)
	var edge:=n-1
	for p in pieces:
		if not p is Dictionary:return false
		var id:Variant=p.get("id")
		if not id is int or id<0 or id>=total or ids[id]!=0:return false
		var home:Variant=p.get("home");var pos:Variant=p.get("pos");var basis:Variant=p.get("basis")
		if not home is Array or not pos is Array or not basis is Array or home.size()!=d or pos.size()!=d or not _basis_ok(basis,d):return false
		var remainder:int=id;var position_id:=0;var stride:=1;var on_surface:=false
		for j in d:
			var h:int=(remainder%n)*2-edge;remainder/=n
			if not home[j] is int or home[j]!=h:return false
			if absi(h)==edge:on_surface=true
			var axis:int=basis[j];var dest:=absi(axis)-1
			if not pos[dest] is int or pos[dest]!=signi(axis)*h:return false
			# Compute the target's mixed-radix identity in fixed axis order.
			if not pos[j] is int or absi(pos[j])>edge or (pos[j]+edge)%2!=0:return false
			position_id+=int((pos[j]+edge)/2)*stride;stride*=n
		if not on_surface or occupied[position_id]!=0:return false
		ids[id]=1;occupied[position_id]=1
	return s.status!="won" or solved(s)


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
	if sequence.length()>4096 or s.get("dim")!=3:return []
	var lex:=RegEx.new()
	if lex.compile("^([0-9]*)([RLUDFB])(w?)(2|')?$")!=OK:return []
	var axis:Dictionary={"R":[0,1],"L":[0,-1],"U":[1,1],"D":[1,-1],"F":[2,1],"B":[2,-1]}
	for token in sequence.replace("\n"," ").split(" ",false):
		var match_=lex.search(token)
		if match_==null:return []
		var prefix:=match_.get_string(1);var name:=match_.get_string(2);var wide:=match_.get_string(3)=="w"
		var suffix:=match_.get_string(4)
		var count:=int(prefix) if not prefix.is_empty() else (2 if wide else 1)
		if count<1 or count>=s.n:return []
		var c:int=axis[name][0];var sg:int=axis[name][1];var ab=[]
		for j in 3:
			if j!=c:ab.append(j)
		var q:int=-sg*(1 if ((ab[0]+1)%3==ab[1]) else -1)*(-1 if suffix=="'" else 1)
		for _repeat in (2 if suffix=="2" else 1):
			for i in (range(count) if wide else [count-1]):
				out.append(_move(ab[0],ab[1],sg*(s.n-1-2*i),q,c))
	return out
