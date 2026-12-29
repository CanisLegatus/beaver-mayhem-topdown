extends SceneTree
const P=preload("res://scripts/intellectual/mechanical/provider.gd")
const S=preload("res://scripts/intellectual/mechanical/solver.gd")
func _initialize():
	var all={}
	for d in P.games():
		all[d.id]={}
		for v in d.variants:
			if d.id=="hanoi" and v.id!="3":continue
			var state=P.new_game(d.id,v.id,9027)
			var solution=S.solve(state,180000)
			if solution.status!="solved":printerr("no teaching solution ",d.id,v.id);quit(1);return
			var path=[]
			for a in solution.path:
				var entry={"args":a.args,"type":a.type}
				if d.id=="peg_solitaire":
					entry.from=state.holes[a.args[0]];entry.over=state.holes[a.args[1]];entry.to=state.holes[a.args[2]]
				elif d.id=="klotski":
					var b=state.blocks[a.args[0]];entry.from=[b.x,b.y];entry.to=[b.x+a.args[1],b.y+a.args[2]]
				elif d.id=="soma":entry.cells=P.cells(a.args[0],a.args[1],a.args.slice(2))
				elif d.id=="hanoi":entry.disk=state.rods[a.args[0]].back()
				var q=P.apply_action(state,a)
				if not q.ok:quit(1);return
				state=q.state;path.append(entry)
			if state.status!="won":quit(1);return
			all[d.id][v.id]={"path":path,"optimal":solution.optimal}
	print(JSON.stringify(all));quit()

