extends SceneTree
const P=preload("res://scripts/intellectual/logic/provider.gd")
const SP=preload("res://scripts/intellectual/logic/sprouts.gd")
const EI=preload("res://scripts/intellectual/logic/einstein.gd")
var checks=0
var bad=[]
func ck(b:bool,m:String)->void:
	checks+=1
	if not b:bad.append(m)
func fixture(spots:Array,edges:Array)->Dictionary:
	# Hand-authored geometric fixtures deliberately not pretending to be
	# saved gameplay states. Their geometry isolates topology edge cases.
	var deg=[];deg.resize(spots.size());deg.fill(0)
	for e in edges:deg[e.a]+=1;deg[e.b]+=1
	return {"spots":spots,"degree":deg,"edges":edges}
func pair_exists(s:Dictionary,a:int,b:int)->bool:return SP.legal_pairs(s).has([mini(a,b),maxi(a,b)])
func edge(a:int,b:int,p:Array)->Dictionary:return {"a":a,"b":b,"points":p}
func topology()->void:
	var ring=fixture([[.25,.25],[.5,.5],[.1,.1],[.75,.75]],[
		edge(0,3,[[.25,.25],[.75,.25],[.75,.75]]),
		edge(3,0,[[.75,.75],[.25,.75],[.25,.25]])])
	ck(not pair_exists(ring,1,2),"closed ring separates interior and exterior")
	ck(pair_exists(ring,0,1) and pair_exists(ring,0,2),"boundary vertex has both incident regions")
	ck(SP.construct_curve(ring,1,2).is_empty(),"constructive path cannot cross ring")
	ck(not SP.construct_curve(ring,1,0).is_empty(),"constructive interior to boundary")
	ck(not SP.construct_curve(ring,2,0).is_empty(),"constructive exterior to boundary")
	var nested=fixture([[.2,.2],[.8,.8],[.35,.35],[.65,.65],[.5,.5],[.26,.26],[.1,.1]],[
		edge(0,1,[[.2,.2],[.8,.2],[.8,.8]]),edge(1,0,[[.8,.8],[.2,.8],[.2,.2]]),
		edge(2,3,[[.35,.35],[.65,.35],[.65,.65]]),edge(3,2,[[.65,.65],[.35,.65],[.35,.35]])])
	ck(not pair_exists(nested,4,5) and not pair_exists(nested,5,6) and not pair_exists(nested,4,6),"three regions from nested disconnected rings")
	ck(pair_exists(nested,2,5) and pair_exists(nested,0,5),"annulus shares both ring boundaries")
	ck(SP.construct_curve(nested,4,6).is_empty(),"nested ring path impossible")
	var bridge=fixture([[.2,.5],[.8,.5],[.5,.3],[.5,.7]],[
		edge(0,1,[[.2,.5],[.8,.5]])])
	ck(pair_exists(bridge,2,3),"bridge does not split a face")
	var route=SP.construct_curve(bridge,2,3)
	ck(not route.is_empty() and not SP._curve(bridge,2,3,route.get("points",[])).is_empty(),"constructive route round bridge")
	var choke=fixture([[.0256,.5],[.9744,.5],[.5,.2],[.5,.8]],[
		edge(0,1,[[.0256,.5],[.9744,.5]])])
	ck(pair_exists(choke,2,3),"sub-grid 0.0006-width gap remains topologically connected")
	route=SP.construct_curve(choke,2,3)
	ck(not route.is_empty() and not SP._curve(choke,2,3,route.get("points",[])).is_empty(),"constructive trapezoid path through sub-grid gap")
	if not route.is_empty():print("Narrow route ",route.points)
	# Connected ring with a dangling bridge: reversing the bridge in the
	# facial walk must cancel, not create a spurious additional region.
	var spur=fixture([[.25,.25],[.75,.75],[.48,.5],[.50,.6],[.51,.4],[.88,.5]],[
		edge(0,1,[[.25,.25],[.75,.25],[.75,.75]]),edge(1,0,[[.75,.75],[.25,.75],[.25,.25]]),
		edge(0,2,[[.25,.25],[.40,.43],[.48,.5]])])
	ck(pair_exists(spur,3,4) and not pair_exists(spur,3,5),"spur inside loop does not split inside or connect outside")
	ck(not SP.construct_curve(spur,3,4).is_empty(),"route around dangling branch")
	var two=fixture([[.1,.1],[.9,.9]],[])
	ck(SP._curve(two,0,1,[[.1,.1],[.4,.4],[.1,.1],[.9,.9]]).is_empty(),"backtracking overlap rejected")
	var loop_fixture=fixture([[.4,.4]],[])
	var tiny=[[.4,.4],[.4001,.4001],[.4002,.4],[.4001,.3999],[.4,.4]]
	ck(not SP._curve(loop_fixture,0,0,tiny).is_empty(),"arbitrarily small noncrossing loop is legal within numerical tolerance")
func games()->void:
	var count=0;var longest=0
	for n in range(1,7):
		for variant in ["normal","misere"]:
			for seed in (3 if n<=4 else 1):
				var s=P.new_game("sprouts",variant,seed+125,{"spots":n})
				var turns=0
				while s.status=="playing" and turns<3*n:
					var v=P.view(s,s.turn)
					if n<=3:
						var pairs=SP.legal_pairs(v)
						for i in v.spots.size():
							for j in range(i,v.spots.size()):
								if int(v.degree[i])+(2 if i==j else 1)>3 or (i!=j and int(v.degree[j])>=3):continue
								var route=SP.construct_curve(v,i,j)
								ck(pairs.has([i,j])==not route.is_empty(),"legal region agrees with constructive path")
					var a=P.ai_action(v,seed+turns*7919)
					if not a.has("type"):ck(false,"AI route unknown %d %s %d move %d"%[n,variant,seed,turns]);break
					var r=P.apply_action(s,a)
					ck(r.ok,"AI actual legal path")
					if not r.ok:break
					s=r.state;turns+=1
				var done=s.status!="playing"
				ck(done,"AI played to genuine no-move terminal")
				if done:
					longest=maxi(turns,longest);count+=1
					ck(SP.legal_pairs(s).is_empty(),"terminal iff no shared live region")
					ck(turns>=2*n and turns<=3*n-1,"Sprouts proven ply bounds")
					var expected=int(s.turn) if variant=="misere" else 1-int(s.turn)
					ck(s.winning_seats==[expected],"correct normal/misere last move winner")
					var restored=bytes_to_var(var_to_bytes(s))
					ck(P.validate(restored),"complete geometric replay from save")
	print("Completed ",count," games; longest ",longest)
func trace_valid(v:Dictionary,steps:Array)->bool:
	var n=int(v.n);var k=int(v.categories)
	var d=[];d.resize(n*k);d.fill((1<<n)-1)
	for e in steps:
		if e.kind=="refuted":continue
		var i=int(e.variable)
		if i<0:continue
		var before=int(e.before);var after=int(e.after)
		if before!=int(d[i]) or (after&~before)!=0:return false
		if e.kind=="clue":
			var c=v.clues[e.clue]
			if c.type=="at":
				if after!=(before&(1<<int(c.house))):return false
			else:
				var removed=before&~after
				var other=int(c.b) if i==int(c.a) else int(c.a)
				for x in n:
					if ((removed>>x)&1)==0:continue
					for y in n:
						if ((int(d[other])>>y)&1)==0:continue
						if (EI._match(c.type,x,y) if i==int(c.a) else EI._match(c.type,y,x)):return false
		elif e.kind=="different":
			var other=int(e.related[0])
			if EI._pop(d[other])!=1 or after!=(before&~int(d[other])):return false
		elif e.kind=="only_place":
			var h=EI._single(after)
			if h<0:return false
			for other in e.related:
				if ((int(d[other])>>h)&1)!=0:return false
		d[i]=after
	return true
func hints()->void:
	var count=0;var branch=0
	for variant in ["easy","classic","hard"]:
		for seed in range(5):
			var s=P.new_game("einstein",variant,seed+2)
			var n=int(s.n);var k=int(s.categories)
			for i in n*k:
				var v=P.view(s,0)
				var h=P.suggest(s,0)
				ck(h.get("type","")=="assign" and not String(h.get("label","")).is_empty(),"actual user-facing deduced placement")
				if h.get("type","")!="assign":break
				var steps:Array=h.explanation_steps
				ck(not steps.is_empty() and trace_valid(v,steps),"ordered trace deductions independently consistent")
				for e in steps:
					if e.kind=="refuted":branch+=1
				var c=int(h.category);var house=int(h.house);var val=int(h.value)
				# Every alternative position for this value must be disproven
				# against the complete clue system and current assignments.
				for other_house in n:
					if other_house==house:continue
					var d=s.grid.duplicate(true)
					if int(d[c][other_house])>=0 and int(d[c][other_house])!=val:continue
					for j in n:
						if int(d[c][j])==val:d[c][j]=-1
					d[c][other_house]=val
					var proof=EI.solve(n,k,s.clues,d,1,25000)
					ck(not proof.unknown and int(proof.count)==0,"hint forced by clues, not a stored solution")
				var next=P.apply_action(s,h);ck(next.ok,"hint can actually place token")
				if not next.ok:break
				s=next.state;count+=1
			var result=P.apply_action(s,{"type":"submit"})
			ck(result.ok and result.state.status=="won","hints complete actual playable puzzle")
	print("Explained ",count," placements, contradiction branches ",branch)
func _initialize()->void:
	topology();games();hints()
	print("Deep logic ",checks," failures ",bad)
	quit(0 if bad.is_empty() else 1)

