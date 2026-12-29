extends SceneTree
const P=preload("res://scripts/intellectual/mechanical/provider.gd")
var checks:=0
var failures:=0
func ck(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL "+msg)
func replay(s:Dictionary,r:Dictionary)->Dictionary:
	var initial=s.duplicate(true)
	ck(r.status=="solved","solution proof")
	ck(r.minimum==r.path.size() if r.optimal else r.minimum==-1,"certified minimum only")
	for a in r.path:
		var step=P.apply_action(s,a)
		ck(step.ok and P.validate(step.state),"solution action is legal/valid")
		if not step.ok:break
		s=step.state
	ck(s.status=="won","public solution wins")
	ck(initial!=s or initial.status=="won","played solution")
	return s
func _initialize():
	for info in P.games():
		for v in info.variants:
			var state=P.new_game(info.id,v.id,9027)
			var original=state.duplicate(true)
			var r=P.solution(state)
			print(info.id,"/",v.id," ",r.status," steps=",r.path.size()," min=",r.minimum," nodes=",r.nodes)
			ck(state==original,"pure solution")
			if info.id in ["klotski","peg_solitaire","hanoi","soma"] or (info.id=="fifteen" and v.id=="3x3"):ck(r.optimal,"known exact minimum")
			if info.id=="hanoi":ck(r.minimum==(1<<int(v.id))-1,"Hanoi theoretical minimum")
			if info.id=="peg_solitaire":ck(r.minimum==state.pegs.count(true)-1,"every jump removes one")
			if info.id=="soma":ck(r.minimum==7,"seven mandatory placements")
			if info.id=="klotski" and v.id=="classic":ck(r.minimum==116,"classic unit-block BFS optimum")
			var won=replay(state,r)
			var zero=P.solution(won)
			ck(zero.status=="solved" and zero.minimum==0 and zero.path.is_empty(),"already won")
	# Actual bad fixed branch from the printed exact-cover lesson. It remains
	# physically solvable by withdrawing pieces; no false unsolvable claim.
	var partial=P.new_game("soma","cube",9027)
	for a in P.solution(partial).path.slice(0,4):partial=P.apply_action(partial,a).state
	partial=P.apply_action(partial,P._action("place",[4,7,0,0,1],"wrong")).state
	partial=P.apply_action(partial,P._action("place",[6,6,1,0,1],"forced")).state
	var recovery=P.solution(partial)
	ck(recovery.status=="solved" and not recovery.optimal and recovery.minimum==-1,"physical recovery not falsely optimal")
	replay(partial,recovery)
	var lost=P.new_game("peg_solitaire","english",9027)
	lost.status="lost"
	ck(P.solution(lost).status=="unsolvable" and P.solution(lost).minimum==-1,"terminal loss not optimal")
	ck(P.solution(P.new_game("hanoi","3",1),1).status=="unknown","seat validation")
	print("SOLUTION API ",checks," checks, ",failures," failures")
	quit(int(failures>0))
