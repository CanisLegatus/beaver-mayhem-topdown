extends SceneTree
const P=preload("res://scripts/cards/extra/provider.gd")
func _initialize():
	var trace={}
	for d in P.games():
		var s=P.new_game(d.id,"classic",20270101,{"mode":"solvable"})
		trace[d.id]=[]
		for id in s.proof.duplicate():
			var selected={}
			for a in P.legal_actions(s):
				if a.id==id:selected=a;break
			if selected.is_empty():quit(1);return
			var from=s.z.get(selected.from,[]).duplicate()
			var dest=s.z.get(selected.to,[]).duplicate()
			if selected.from=="stock":from=[-1]
			var change=P.apply_action(s,selected)
			s=change.state
			trace[d.id].append({"a":selected,"source":from.slice(maxi(0,from.size()-1)),"dest":dest.slice(maxi(0,dest.size()-1)),"after":s.z.get(selected.to,[]).slice(-1)})
		if s.status!="won":quit(1);return
	print(JSON.stringify(trace));quit()

