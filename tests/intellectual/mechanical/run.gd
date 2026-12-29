extends SceneTree
const P=preload("res://scripts/intellectual/mechanical/provider.gd")
const S=preload("res://scripts/intellectual/mechanical/solver.gd")
var failures=0
var checks=0
func ck(ok:bool,label:String):
	checks+=1
	if not ok:failures+=1;printerr("FAIL "+label)
func _initialize():
	for info in P.games():
		for v in info.variants:
			var state=P.new_game(info.id,v.id,9027)
			ck(P.validate(state),info.id+" initial")
			var copy=state.duplicate(true)
			ck(not P.apply_action(state,{"id":"invalid","args":[]}).ok,info.id+" rejects")
			var solution=S.solve(state,700000)
			print(info.id,"/",v.id," ",solution.status," ",solution.get("path",[]).size()," steps / ",solution.nodes," nodes")
			ck(solution.status=="solved",info.id+" constructive solve")
			for a in solution.path:
				var next=P.apply_action(state,a)
				ck(next.ok,info.id+" proof action legal")
				if not next.ok:break
				state=next.state
				ck(P.validate(state),info.id+" checked state")
			ck(state.status=="won",info.id+" won by engine")
			ck(P.new_game(info.id,v.id,9027)==copy,info.id+" stable seed")
			if info.id=="hanoi":ck(solution.path.size()==(1<<int(v.id))-1,"optimal length")
	var rotated={}
	for i in 7:
		var rs=P.orientations(i)
		for shape in rs:
			var key=JSON.stringify(shape)
			ck(not rotated.has(key),"distinct proper Soma polycube");rotated[key]=true
	print(checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)

