extends RefCounted

# A deal is a permutation of distinct slots. Build a witness on slots, then
# assign physical cards to slots. No shuffling until a solver "gets lucky".
static func _tie(a:Array,rng:RandomNumberGenerator):
	return a[rng.randi_range(0,a.size()-1)]
static func construct(base:Dictionary,rng:RandomNumberGenerator)->Dictionary:
	var map={};var proof=[];var work=base.zones.duplicate(true)
	if base.game!="spider":return {}
	var runs=[]
	for i in 8:runs.append(i)
	for j in range(7,0,-1):
		var k=rng.randi_range(0,j);var v=runs[k];runs[k]=runs[j];runs[j]=v
	for i in range(8):
		# Before the last deal conserve at least one open card per column.
		# This allows proof generation across genuine concealed layouts.
		while not work.stock.is_empty():
			var spare=0;var min_len=999
			for j in 10:
				var sz=work["t"+str(j)].size();spare+=sz-1;min_len=mini(sz,min_len)
			if i<4 and spare>=24 and min_len>=2 and rng.randi_range(0,2)==0:break
			proof.append("deal:stock:tableau:10:-1")
			for j in 10:work["t"+str(j)].append(work.stock.pop_back())
		var shortest=999;var cand=[]
		for j in 10:
			var p=work["t"+str(j)]
			if p.is_empty() or (not work.stock.is_empty() and p.size()<2):continue
			if p.size()<shortest:cand=[];shortest=p.size()
			if p.size()==shortest:cand.append(j)
		if cand.is_empty():return {}
		var dst="t"+str(_tie(cand,rng))
		var run=int(runs[i]);map[work[dst].back()]=run*13+12
		for r in range(11,-1,-1):
			var high=-1;var srcs=[]
			for j in 10:
				var key="t"+str(j);var p=work[key]
				if key==dst or p.size()<=(0 if work.stock.is_empty() else 1):continue
				if p.size()>high:srcs=[];high=p.size()
				if p.size()==high:srcs.append(key)
			if srcs.is_empty():return {}
			var src=_tie(srcs,rng);var c=run*13+r
			map[work[src].pop_back()]=c
			proof.append("move:%s:%s:1:%s"%[src,dst,c])
		work[dst].pop_back()
	for key in base.zones:
		var p=base.zones[key]
		for j in p.size():p[j]=map[p[j]]
	base.certificate={"algorithm":"constructive-v1","steps":proof}
	return base

