extends RefCounted
## Teaching search paths are reconstructed from visible mathematical state,
## never from scramble, inverse or history. Bounds are honest (unknown).
const P=preload("res://scripts/intellectual/twisty/provider.gd")
const SQUARE_PARITY=[[3,-3],[1,0],[-2,2],[2,0],[2,-2],[-1,0],[-3,3],[-2,0],[3,-3],[3,0],[-1,1],[-3,0],[1,-1],[-4,3]]
const FOUR_COM=["turn:1:2:-2:1:0","turn:2:3:-2:1:1","turn:1:2:-2:-1:0","turn:2:3:-2:-1:1"]

static func square_parity_ids()->Array:
	var out=[]
	for i in SQUARE_PARITY.size():
		out.append("slice")
		var t:Array=SQUARE_PARITY[i]
		if t.is_empty():continue
		if t[0]!=0:out.append("top:%d"%t[0])
		if t[1]!=0:out.append("bottom:%d"%t[1])
	return out

static func _mask(row:Array)->int:
	var m:=0
	for i in 12:
		if row[i]!=row[posmod(i-1,12)]:m|=1<<i
	return m

static func _shape_key(s:Dictionary)->int:return _mask(s.top)|(_mask(s.bottom)<<12)|(int(s.middle)<<24)

static func shape_path(state:Dictionary,budget:=18000)->Dictionary:
	if state.get("game")!="square1" or not P.validate(state):return {"result":"invalid","actions":[]}
	var s:Dictionary={"game":"square1","status":"playing","top":state.top.duplicate(),"bottom":state.bottom.duplicate(),"middle":state.middle}
	var goal:=_shape_key(P.new_game("square1","classic",0,{"mode":"solved"}))
	var start:=_shape_key(s)
	var queue:Array=[{"board":s,"key":start,"prev":-1,"action":""}]
	var seen:Dictionary={start:0};var index:=0
	while index<queue.size() and queue.size()<=clampi(budget,1,100000):
		var node:Dictionary=queue[index]
		if node.key==goal:
			var route=[]
			while index>=0 and int(queue[index].prev)>=0:
				route.push_front(queue[index].action);index=queue[index].prev
			return {"result":"shape","actions":route,"visited":seen.size()}
		for a in P.legal_actions(node.board):
			var board:Dictionary=node.board.duplicate(true);P._advance(board,a)
			var key:=_shape_key(board)
			if seen.has(key):continue
			seen[key]=queue.size();queue.append({"board":board,"key":key,"prev":index,"action":a.id})
		index+=1
	return {"result":"unknown","actions":[],"visited":seen.size()}

static func _sticker_slot(pos:Array,norm:int)->String:return str(pos)+"@"+str(norm)
static func _sticker_index(initial:Dictionary)->Dictionary:
	var map={}
	for p in initial.pieces:
		for axis in 4:
			if absi(int(p.home[axis]))!=2:continue
			map[_sticker_slot(p.home,(axis+1)*signi(p.home[axis]))]=map.size()
	return map
static func _permutation(s:Dictionary,map:Dictionary)->PackedByteArray:
	var arr:=PackedByteArray();arr.resize(map.size())
	for p in s.pieces:
		for axis in 4:
			if absi(int(p.home[axis]))!=2:continue
			var sg:=signi(p.home[axis]);var from:=_sticker_slot(p.home,(axis+1)*sg)
			var dest:=_sticker_slot(p.pos,int(p.basis[axis])*sg)
			arr[map[from]]=map[dest]
	return arr
static func _multiply(a:PackedByteArray,b:PackedByteArray)->PackedByteArray:
	var result:=PackedByteArray();result.resize(a.size())
	for i in a.size():result[i]=b[a[i]]
	return result
static func _inverse_id(id:String)->String:
	var bits:=id.split(":");bits[4]=str(-int(bits[4]));return ":".join(bits)
static func _route(current:PackedByteArray,start:PackedByteArray,parents:Dictionary)->Array:
	var result=[]
	while current!=start:
		var parent:Dictionary=parents[current]
		result.push_front(parent.move)
		current=parent.parent
	return result

static func four_local_path(state:Dictionary,budget:=10000)->Dictionary:
	## Bidirectional sticker-permutation search. Complete if allowed to exhaust
	## the reachable graph; Android caller should use a bounded worker ticket.
	if state.get("game")!="hypercube4" or not P.validate(state):return {"result":"invalid","actions":[]}
	var initial:=P.new_game("hypercube4","3x3x3x3",0,{"mode":"solved"})
	var slots:=_sticker_index(initial)
	var start:=_permutation(state,slots);var goal:=_permutation(initial,slots)
	if start==goal:return {"result":"solved","actions":[],"visited":1}
	var moves=[]
	for a in P.legal_actions(initial):
		var next:=initial.duplicate(true);P._advance(next,a)
		moves.append({"id":a.id,"perm":_permutation(next,slots)})
	var parents_a:Dictionary={start:{}}
	var parents_b:Dictionary={goal:{}}
	var frontier_a:Array=[start];var frontier_b:Array=[goal]
	var limit:=clampi(budget,2,100000)
	while not frontier_a.is_empty() and not frontier_b.is_empty():
		var from_start:=frontier_a.size()<=frontier_b.size()
		var frontier:Array=frontier_a if from_start else frontier_b
		var own:Dictionary=parents_a if from_start else parents_b
		var other:Dictionary=parents_b if from_start else parents_a
		var next_frontier=[]
		for here:PackedByteArray in frontier:
			for m:Dictionary in moves:
				var next:=_multiply(here,m.perm)
				if own.has(next):continue
				own[next]={"parent":here,"move":m.id}
				if other.has(next):
					var forward:=_route(next,start,parents_a)
					var backward:=_route(next,goal,parents_b)
					backward.reverse()
					for id in backward:forward.append(_inverse_id(id))
					return {"result":"solved","actions":forward,"visited":parents_a.size()+parents_b.size()}
				if parents_a.size()+parents_b.size()>=limit:return {"result":"unknown","actions":[],"visited":parents_a.size()+parents_b.size()}
				next_frontier.append(next)
		if from_start:frontier_a=next_frontier
		else:frontier_b=next_frontier
	return {"result":"unknown","actions":[],"visited":parents_a.size()+parents_b.size()}
