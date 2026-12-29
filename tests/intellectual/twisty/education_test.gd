extends SceneTree
const P=preload("res://scripts/intellectual/twisty/provider.gd")
const E=preload("res://scripts/intellectual/twisty/education.gd")
const T="R U R' U' R' F R2 U' R' U' R U R' F'"
const O="2R2 B2 U2 2L U2 2R' U2 2R U2 F2 2R F2 2L' B2 2R2"
const PLL4="2R2 U2 2R2 Uw2 2R2 Uw2 U2"
const PLL6="2R2 3R2 U2 2R2 3R2 3Uw2 2R2 3R2 3Uw2 U2"
const G180="R U R' U R U R' U R U R' U R U R' U R U R' U"
const G90="L' R F' B U' D L D' U B' F R' L U'"
var bad:=0
var checks:=0
func ck(ok:bool,label:String):
	checks+=1
	if not ok:bad+=1;printerr("FAIL ",label)
func clear_history(s:Dictionary):
	s.history=[];s.inverse=[];s.scramble=[];s.moves=0
func run_ids(s:Dictionary,ids:Array)->Dictionary:
	for id in ids:
		var r=P.apply_action(s,{"id":id})
		ck(r.ok,"action "+id)
		if not r.ok:return s
		s=r.state
	return s
func seq(s:Dictionary,sequence:String)->Dictionary:
	var a=P.parse_notation(s,sequence);ck(not a.is_empty(),"parse "+sequence)
	return run_ids(s,a.map(func(x):return x.id))
func changed(s:Dictionary,visible:bool)->Array:
	var out=[]
	for p in s.pieces:
		var different:bool=p.home!=p.pos or p.basis!=range(1,s.dim+1)
		if visible:
			different=false
			for j in s.dim:
				if absi(p.home[j])==s.n-1 and (p.basis[j]!=j+1 or p.pos[j]!=p.home[j]):different=true
		if different:out.append(p.home)
	return out
func macro(game:String,variant:String,formula:String,expected:int,repeats:int,visible:bool):
	var s=P.new_game(game,variant,7,{"setup_sequence":formula})
	ck(not s.is_empty() and P.validate(s),"exercise "+variant)
	if s.is_empty():return
	print(game," ",variant," effect ",changed(s,visible))
	ck(changed(s,visible).size()==expected,"effect count "+variant)
	clear_history(s)
	for _i in repeats:s=seq(s,formula)
	ck(P.solved(s),"forward macro solves "+variant)
func _initialize():
	macro("rubik","3x3",T,4,1,true)
	for n in range(4,8):
		macro("rubik","%dx%d"%[n,n],O,2,1,true)
		if n>=6:macro("rubik","%dx%d"%[n,n],O.replace("2R","3R").replace("2L","3L"),2,1,true)
	macro("rubik","4x4",PLL4,4,1,true)
	macro("rubik","6x6",PLL6,8,1,true)
	macro("ghost_cube","classic",G180,1,1,false)
	macro("ghost_cube","classic",G90,2,3,false)
	var parity=P.new_game("square1","classic",7,{"setup_actions":E.square_parity_ids()})
	ck(not parity.is_empty() and P.validate(parity),"square parity init")
	if not parity.is_empty():
		print("PARITY ",parity.top," / ",parity.bottom," middle ",parity.middle," info ",P._square_info(parity))
		ck(P._square_info(parity).permutation_mismatch,"square parity mismatch")
		clear_history(parity)
		ck(P.solved(run_ids(parity,E.square_parity_ids())),"forward parity solves")
		var example_found:=false
		for a in P.legal_actions(parity):
			var altered=parity.duplicate(true);P._advance(altered,a)
			if P._square_info(altered).cube_shaped:continue
			var path=E.shape_path(altered)
			if path.result!="shape":continue
			var restored=run_ids(altered,path.actions)
			if restored.top==parity.top and restored.bottom==parity.bottom and restored.middle==parity.middle:
				print("SHAPE_EXAMPLE ",a.id," => ",path," then parity")
				ck(P.solved(run_ids(restored,E.square_parity_ids())),"shape then parity")
				example_found=true;break
		ck(example_found,"shape example")
	var four=P.new_game("hypercube4","3x3x3x3",7,{"setup_actions":E.FOUR_COM})
	ck(not four.is_empty(),"four exercise")
	if not four.is_empty():
		print("FOUR changed ",changed(four,false))
		ck(changed(four,false).size()==15,"commutator 15 cubies")
		clear_history(four)
		var path=E.four_local_path(four,100000);print("FOUR_EXAMPLE ",path)
		ck(path.result=="solved","history-free four BFS")
		if path.result=="solved":ck(P.solved(run_ids(four,path.actions)),"four BFS exact solved")
	print("education ",checks-bad,"/",checks," passed")
	quit(bad)
