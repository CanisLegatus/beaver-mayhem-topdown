extends RefCounted
## Constructive witness: scalable family of deals and exact move list, independently replayed in CI.
static func _t(i:int)->String:return "t%d"%i
static func _emit(st:Dictionary,ty:String,src:String,dst:String,n:int=1):
	st.proof.append("%s/%s/%s/%d"%[ty,src,dst,n])
static func _shuffle(a:Array,rng:RandomNumberGenerator):
	for i in range(a.size()-1,0,-1):
		var j=rng.randi_range(0,i);var v=a[i];a[i]=a[j];a[j]=v
static func _id(r:int,s:int)->int:return 13*s+r-1
static func opening(st:Dictionary,rng:RandomNumberGenerator)->Dictionary:
	var g:String=st.game
	var lesson=int(st.seed)==20270101
	var z:Dictionary=st.z
	for k in z:z[k]=[]
	st.proof=[]
	var suits=[0,1,2,3]
	_shuffle(suits,rng)
	if g=="scorpion":
		var srcs=[0,1,2]
		var dests=[4,5,6]
		var spares=[10,9,8]
		if not lesson:_shuffle(srcs,rng);_shuffle(dests,rng);_shuffle(spares,rng)
		for i in 4:
			var src=srcs[i] if i<3 else 3
			for r in range(1,8):z[_t(src)].append(_id(r,suits[i]))
		for i in 3:
			var dst=dests[i]
			z[_t(dst)].append(_id(spares[i],suits[3]))
			for r in range(13,7,-1):z[_t(dst)].append(_id(r,suits[i]))
			for j in 7:_emit(st,"move",_t(srcs[i]),_t(dst))
		z.stock=[_id(11,suits[3]),_id(12,suits[3]),_id(13,suits[3])]
		_emit(st,"deal","stock","table",3)
		_emit(st,"move","t1","t0");_emit(st,"move","t2","t0")
		for r in [10,9,8]:_emit(st,"move",_t(dests[spares.find(r)]),"t0")
		for i in 7:_emit(st,"move","t3","t0")
	elif g=="forty_thieves":
		var slots=[]
		for i in 10:
			for j in 4:slots.append(i)
		_shuffle(slots,rng)
		for r in range(1,14):
			var fs=range(8);_shuffle(fs,rng)
			for f in fs:
				var c=_id(r,suits[f%4])+52*(f/4)
				var src="waste"
				if not slots.is_empty():
					src=_t(slots.pop_back());z[src].push_front(c)
				else:
					z.stock.push_front(c);_emit(st,"draw","stock","waste")
				_emit(st,"move",src,"f%d"%f)
	elif g=="canfield":
		st.base=rng.randi_range(1,13)
		var sequence=[]
		for i in 13:
			var r=(int(st.base)+i-1)%13+1
			var lane=suits.duplicate()
			if not lesson and i>0:_shuffle(lane,rng)
			for s in lane:sequence.append(_id(r,s))
		z.f0=[sequence.pop_front()]
		for n in 13:
			var c=int(sequence.pop_front());z.reserve.push_front(c)
			_emit(st,"move","reserve","f%d"%suits.find((c%52)/13))
		for i in 4:
			var c=int(sequence.pop_front());z[_t(i)]=[c]
			_emit(st,"move",_t(i),"f%d"%suits.find((c%52)/13))
		while not sequence.is_empty():
			var batch=sequence.slice(0,mini(3,sequence.size()))
			_emit(st,"draw","stock","waste",batch.size())
			z.stock=batch+z.stock
			for c in batch:
				sequence.pop_front();_emit(st,"move","waste","f%d"%suits.find((int(c)%52)/13))
	elif g=="pyramid":
		var board=[]
		var partners={}
		for r in range(1,7):
			var s1=suits.duplicate();var s2=suits.duplicate();_shuffle(s1,rng);_shuffle(s2,rng)
			for j in 4:
				var a=_id(r,s1[j]);var b=_id(13-r,s2[j])
				if rng.randi_range(0,1)==1:var tmp=a;a=b;b=tmp
				board.append(a);partners[a]=b
		for s in suits:board.append(_id(13,s))
		_shuffle(board,rng)
		for i in range(27,-1,-1):
			var c=int(board[i]);z[_t(i)]=[c]
			if partners.has(c):
				z.stock.push_front(partners[c]);_emit(st,"draw","stock","waste");_emit(st,"pair",_t(i),"waste")
			else:_emit(st,"take",_t(i),"out")
	else:
		var remain=range(52)
		var order=[]
		if g=="golf":
			for i in 7:
				for j in 5:order.append(i)
			_shuffle(order,rng)
		else:
			if lesson:
				for i in range(27,-1,-1):order.append(i)
			else:
				var available=range(28)
				var removed={}
				while not available.is_empty():
					var free=[]
					for i in available:
						var blockers=[]
						if i<3:blockers=[3+i*2,4+i*2]
						elif i<9:
							var b=9+(i-3)/2*3+(i-3)%2;blockers=[b,b+1]
						elif i<18:blockers=[i+9,i+10]
						if blockers.all(func(j):return removed.has(j)):free.append(i)
					var choice=free[rng.randi_range(0,free.size()-1)]
					available.erase(choice);removed[choice]=true;order.append(choice)
		var draws=[]
		for n in order.size():
			var batch=n/12
			if n%12==0:
				var a=_id(1,suits[batch]);remain.erase(a)
				if n==0:z.waste=[a]
				else:draws.append(a);_emit(st,"draw","stock","waste")
			var c=_id(n%12+2,suits[batch]);remain.erase(c)
			var k=_t(order[n]);z[k].push_front(c);_emit(st,"take",k,"waste")
		_shuffle(remain,rng)
		draws.reverse();z.stock=remain+draws
	return st

