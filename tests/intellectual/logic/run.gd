extends SceneTree
const P=preload("res://scripts/intellectual/logic/provider.gd")
const MM=preload("res://scripts/intellectual/logic/mastermind.gd")
const LO=preload("res://scripts/intellectual/logic/lights_out.gd")
const RR=preload("res://scripts/intellectual/logic/ricochet.gd")
const SP=preload("res://scripts/intellectual/logic/sprouts.gd")
const EI=preload("res://scripts/intellectual/logic/einstein.gd")
var checks=0
var bad=[]
func ck(x:bool,m:String)->void:
	checks+=1
	if not x:bad.append(m)
func mv(s:Dictionary,a:Dictionary)->Dictionary:
	var r=P.apply_action(s,a)
	ck(r.ok,"move "+str(a)+" in "+s.game)
	if r.ok:ck(P.validate(r.state),"post condition "+s.game)
	return r.state
func _initialize()->void:
	ck(MM.feedback([1,1,2,3],[1,2,1,1],6)==[1,2],"repeat scoring")
	for seed in 8:
		var s=P.new_game("mastermind","setter",seed)
		for c in [0,0,1,2]:s=mv(s,{"type":"peg","color":c})
		s=mv(s,{"type":"submit"})
		var n=0
		while s.status=="playing" and n<12:
			var o=P.view(s,1);ck(o.secret.is_empty() and not o.has("seed"),"no hidden code to AI")
			s=mv(s,P.ai_action(o,n));n+=1
		ck(s.status=="lost","AI broke repeated code")
	print("mastermind ",checks)
	for n in [4,5,6,7]:
		for seed in 4:
			var s=P.new_game("lights_out",str(n)+"x"+str(n),seed)
			ck(P.validate(s),"Lights init")
			var proof=LO.solve(n,s.board)
			ck(proof.solvable and proof.minimum==s.optimal,"lights optimal proof")
			for i in proof.solution:s=mv(s,{"type":"press","cell":i})
			ck(s.status=="won" and s.moves==s.optimal,"lights exact length")
	print("lights ",checks)
	for n in [8,10,12]:
		for seed in 2:
			var s=P.new_game("ricochet",str(n)+"x"+str(n),seed)
			ck(P.validate(s),"Ricochet init")
			var certificate=s.certificate.duplicate()
			for a in certificate:s=mv(s,a)
			ck(s.status=="won" and s.moves==s.optimal,"ricochet cert")
	print("ricochet ",checks)
	for v in ["easy","classic","hard"]:
		for seed in 2:
			var s=P.new_game("einstein",v,seed)
			ck(P.validate(s),"Einstein init")
			var proof=EI.solve(s.n,s.categories,s.clues)
			ck(proof.count==1 and not proof.unknown,"einstein exact unique")
			for i in proof.solution.size():s=mv(s,{"type":"assign","category":floori(i/float(s.n)),"house":proof.solution[i],"value":i%s.n})
			s=mv(s,{"type":"submit"})
			ck(s.status=="won","einstein complete")
	print("einstein ",checks)
	for seed in 4:
		var s=P.new_game("sprouts","normal" if seed%2==0 else "misere",seed,{"spots":3})
		var n=0
		while s.status=="playing" and n<12:
			var a=P.ai_action(P.view(s,s.turn),n)
			if not a.has("type"):ck(false,"sprouts unknown seed "+str(seed)+" move "+str(n));break
			s=mv(s,a);n+=1
		ck(s.status!="playing","sprouts completed")
	print("sprouts ",checks)
	print("LOGIC assertions=",checks," errors=",bad)
	quit(0 if bad.is_empty() else 1)

