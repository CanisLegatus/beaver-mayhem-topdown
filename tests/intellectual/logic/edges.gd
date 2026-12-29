extends SceneTree
const P=preload("res://scripts/intellectual/logic/provider.gd")
const MM=preload("res://scripts/intellectual/logic/mastermind.gd")
const LO=preload("res://scripts/intellectual/logic/lights_out.gd")
const SP=preload("res://scripts/intellectual/logic/sprouts.gd")
const RR=preload("res://scripts/intellectual/logic/ricochet.gd")
const EI=preload("res://scripts/intellectual/logic/einstein.gd")
var checks=0
var bad=[]
func ck(b:bool,m:String)->void:
	checks+=1
	if not b:bad.append(m)
func _initialize()->void:
	ck(MM.feedback([0,0,1,2],[0,1,0,0],6)==[1,2],"manual repeated-color example")
	ck(MM.feedback([0,0,0,0],[1,1,1,1],6)==[0,0],"no color match")
	ck(MM.feedback([0,0,0,0],[0,0,0,0],6)==[4,0],"all exact")
	for variant in ["setter","setter5","setter6"]:
		var m=P.new_game("mastermind",variant,3)
		ck(m.stage=="set" and m.secret.is_empty(),"human is codemaker "+variant)
		for j in m.n:m=P.apply_action(m,{"type":"peg","color":j%m.colors}).state
		m=P.apply_action(m,{"type":"submit"}).state
		ck(m.turn==1 and P.view(m,1).secret.is_empty(),"AI receives no secret "+variant)
	var board=LO._mask(4,0)^LO._mask(4,6)^LO._mask(4,9)^LO._mask(4,12)
	var min_weight=99
	for mask in 1<<16:
		var b=0
		for i in 16:
			if ((mask>>i)&1)!=0:b^=LO._mask(4,i)
		if b==board:min_weight=mini(min_weight,LO._count(mask))
	ck(int(LO.solve(4,board).minimum)==min_weight,"GF2 exact optimum matches full 65536 candidate brute force")
	var s=P.new_game("sprouts","normal",7,{"spots":4})
	var old=s.duplicate(true)
	var r=P.apply_action(s,{"type":"curve","a":0,"b":2,"points":[s.spots[0],s.spots[2]]})
	ck(r.ok,"first chord")
	s=r.state
	var illegal=P.apply_action(s,{"type":"curve","a":1,"b":3,"points":[s.spots[1],s.spots[3]]})
	ck(not illegal.ok and illegal.state==s,"crossing diagonal rejected without mutation")
	illegal=P.apply_action(old,{"type":"curve","a":0,"b":0,"points":[old.spots[0],[.5,.5],old.spots[0]]})
	ck(not illegal.ok,"collapsed loop rejected")
	var tampered=s.duplicate(true);tampered.edges[0].points.insert(1,old.spots[1])
	ck(not P.validate(tampered),"restore rejects tampered curve through other spot")
	var rr=P.new_game("ricochet","8x8",71,{"difficulty":1})
	ck(RR.solve(rr.n,rr.walls,rr.robots,rr.target_robot,rr.target,0).status=="unknown","no false impossibility when budget exhausted")
	ck(rr.optimal==2,"published Ricochet lesson shortest 2")
	var sol=RR.solve(rr.n,rr.walls,rr.robots,rr.target_robot,rr.target)
	ck(sol.status=="solved" and sol.minimum==rr.optimal,"BFS optimum independently replayed")
	var ei=P.new_game("einstein","easy",2)
	var inconsistent=ei.clues.duplicate(true);inconsistent.append({"type":"at","a":0,"house":0})
	ck(EI.solve(ei.n,ei.categories,inconsistent).count==0,"contradictory clues")
	ck(EI.solve(ei.n,ei.categories,[]).count==2,"ambiguous puzzle detected")
	ck(EI.solve(ei.n,ei.categories,ei.clues).solution==[1,3,0,2,2,3,1,0,2,3,1,0],"published Einstein lesson solution")
	var lo=P.new_game("lights_out","5x5",17,{"difficulty":1})
	ck(LO.solve(5,lo.board).solution==[6,8,21],"published Lights lesson proof")
	for g in P.games():
		var id:String=g.id;var variant:String=g.variants[0].id
		var st=P.new_game(id,variant,7)
		var restored=bytes_to_var(var_to_bytes(st))
		ck(P.validate(restored) and P.view(restored,0)==P.view(st,0),"native restore "+id)
		var a:Dictionary={}
		match id:
			"mastermind":a={"type":"peg","color":2}
			"lights_out":a={"type":"press","cell":0}
			"sprouts":a=P.ai_action(P.view(st,0),3)
			"ricochet":a=st.certificate.front()
			"einstein":a={"type":"assign","category":0,"house":0,"value":0}
		var left=P.apply_action(st,a);var right=P.apply_action(restored,a)
		ck(left.ok and right.ok and left.state==right.state,"next action after native restore "+id)
		ck(P.validate(JSON.parse_string(JSON.stringify(st))),"JSON-safe state "+id)
		var invalid=P.apply_action(st,{"type":"invalid"})
		ck(not invalid.ok and invalid.state==st,"reject forged action "+id)
	print("Logic edge tests ",checks," failure ",bad)
	quit(0 if bad.is_empty() else 1)

