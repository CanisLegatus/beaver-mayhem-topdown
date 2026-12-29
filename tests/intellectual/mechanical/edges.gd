extends SceneTree
const P=preload("res://scripts/intellectual/mechanical/provider.gd")
const S=preload("res://scripts/intellectual/mechanical/solver.gd")
var checks=0
var failures=0
func ck(v:bool,msg:String):
	checks+=1
	if not v:failures+=1;printerr("FAIL "+msg)
func _initialize():
	var bad=range(1,16)+[0];bad[13]=15;bad[14]=14
	ck(not P.solvable(bad,4),"swapped 14/15 impossible")
	var s=P.new_game("fifteen","4x4",32);var original=s.duplicate(true)
	var line={}
	for a in P.legal_actions(s):
		if a.type=="slide_line":line=a;break
	ck(not line.is_empty(),"row sequence")
	var a=P.apply_action(s,line);ck(a.ok and a.state.moves>1 and s==original,"multi tile actual count immutable")
	var h=P.new_game("hanoi","3",11);h=P.apply_action(h,P._action("lift",[0,1],"")).state
	ck(not P.apply_action(h,P._action("lift",[0,1],"")).ok,"no larger over smaller")
	var peg=P.new_game("peg_solitaire","english",1)
	ck(not P.apply_action(peg,P._action("jump",[4,5,6],"")).ok,"no illegal peg")
	var soma=P.new_game("soma","cube",1)
	var sol=S.solve(soma,200000);ck(sol.status=="solved","cube exact cover")
	var first=sol.path[0];var placed=P.apply_action(soma,first).state
	for i in 7:
		var rot=0
		for j in 4:rot=P.rotate_index(i,rot,0)
		ck(rot==0,"four rotations return original")
	ck(not P.apply_action(placed,P._action("place",[int(first.args[0]),0,99,0,0],"")).ok,"out of bounds")
	# Proper global rotation of solved cube yields another accepted complete packing.
	var alternate=[]
	for entry in sol.path:
		var q=entry.args;var abs=P.cells(q[0],q[1],q.slice(2));var rotated=[];var lo=[100,100,100]
		for v in abs:
			var p=[2-v[2],v[1],v[0]]
			for axis in 3:lo[axis]=mini(lo[axis],p[axis])
			rotated.append(p)
		for p in rotated:
			for axis in 3:p[axis]-=lo[axis]
		rotated.sort();var idx=P.orientations(q[0]).find(rotated)
		ck(idx>=0,"proper rotation")
		alternate.append(P._action("place",[q[0],idx,lo[0],lo[1],lo[2]],""))
	ck(alternate!=sol.path,"distinct placement sequence")
	for entry in alternate:
		var next=P.apply_action(soma,entry);ck(next.ok,"second cube assembly legal");soma=next.state
	ck(soma.status=="won","second valid solution")
	print("edge ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)

