extends SceneTree
const P=preload("res://scripts/intellectual/mechanical/provider.gd")
const S=preload("res://scripts/intellectual/mechanical/solver.gd")
func _initialize():
	var initial=P.new_game("soma","cube",9027)
	var proof=S.solve(initial,180000).path
	var state=initial
	for i in range(proof.size()-1):
		state=P.apply_action(state,proof[i]).state
		if i<2:continue
		var used=P._occupied(state)
		var all=P.legal_actions(state).filter(func(a):return a.type=="place")
		var best=[];var best_cell=[];var count=100000
		for cell in state.target:
			if used.has(str(cell)):continue
			var opts=all.filter(func(a):return cell in P.cells(a.args[0],a.args[1],a.args.slice(2)))
			if opts.size()<count:count=opts.size();best=opts;best_cell=cell
		print("PREFIX ",i+1," CELL ",best_cell," COUNT ",count)
		if count>12:continue
		for a in best:
			var next=P.apply_action(state,a)
			var solution=S.solve(next.state,180000)
			print(" CHOICE ",a.args," cells=",P.cells(a.args[0],a.args[1],a.args.slice(2))," status=",solution.status," nodes=",solution.nodes)
			if solution.status=="unsolvable":
				var next_used=P._occupied(next.state)
				var remainder=P.legal_actions(next.state).filter(func(b):return b.type=="place")
				for cell in next.state.target:
					if next_used.has(str(cell)):continue
					var opts=remainder.filter(func(b):return cell in P.cells(b.args[0],b.args[1],b.args.slice(2)))
					if opts.is_empty():print(" DEAD CELL ",cell);break
				if i==3:
					var next_best=[];var next_cell=[];var next_count=100000
					for q in next.state.target:
						if next_used.has(str(q)):continue
						var opts=remainder.filter(func(b):return q in P.cells(b.args[0],b.args[1],b.args.slice(2)))
						if opts.size()<next_count:next_count=opts.size();next_best=opts;next_cell=q
					print("  NEXT CELL ",next_cell," OPTIONS ",next_count)
					for b in next_best:
						var dead=P.apply_action(next.state,b).state
						var dead_used=P._occupied(dead)
						var dead_options=P.legal_actions(dead).filter(func(z):return z.type=="place")
						for q in dead.target:
							if dead_used.has(str(q)):continue
							if not dead_options.any(func(z):return q in P.cells(z.args[0],z.args[1],z.args.slice(2))):
								print("  FORCED ",b.args," cells=",P.cells(b.args[0],b.args[1],b.args.slice(2))," DEAD ",q);break
	quit()
