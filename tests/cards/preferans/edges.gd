extends SceneTree
const P=preload("res://scripts/cards/preferans/provider.gd")
var checks=0
var broken=[]
func expect(value:bool,message:String)->void:
	checks+=1
	if not value: broken.append(message)
func move(s:Dictionary,id:String)->Dictionary:
	var r=P.apply_action(s,{"id":id})
	expect(r.ok,"denied "+id+" in "+s.phase)
	if r.ok: expect(P.validate(r.state),"invalid after "+id)
	return r.state
func exists(s:Dictionary,id:String)->bool:
	for a in P.legal_actions(s,s.turn):
		if a.id==id:return true
	return false
func bought(b:int,seed:int)->Dictionary:
	var s=P.new_game("preferans","sochi",seed,{"pool_target":20})
	s=move(s,"bid:"+str(b))
	s=move(s,"pass")
	s=move(s,"pass")
	for j in 2: s=move(s,"discard:"+str(s.hands[0][j]))
	return move(s,"declare:"+str(b))
func _initialize()->void:
	for b in 26:
		var s=bought(b,b)
		if b!=P.MIS:
			s=move(s,"whist")
			s=move(s,"whist")
		else:
			expect(not s.open and int(s.turn)==int(s.buyer),"misery: no premature disclosure")
		for i in 30:
			var a=P.legal_actions(s,s.turn)[0]
			s=move(s,a.id)
			if b==P.MIS and i==0:expect(s.open,"misery: expose after first card")
		expect(s.phase=="between" and s.played.size()==30,"contract fully completed "+str(b))
		var net=P.settle_thirds(s)
		expect(net[0]+net[1]+net[2]==0,"sum zero contract "+str(b))
	var s=bought(5,2)
	s=move(s,"pass")
	s=move(s,"half")
	var t=move(s,"accept")
	expect(t.pool[0]==4 and t.whist[2][0]==4,"half seven")
	s=move(s,"return")
	s=move(s,"open")
	expect(s.controller==1,"opened hand control")
	for i in 3:
		if s.actor!=s.buyer: expect(s.turn==1,"solo controls passed hand")
		s=move(s,P.legal_actions(s,s.turn)[0].id)
	s=bought(0,1)
	s=move(s,"pass");s=move(s,"pass")
	expect(s.pool[0]==2 and s.phase=="between","uncontested contract")
	s=P.new_game("preferans","sochi",4)
	s=move(s,"bid:0");s=move(s,"bid:1");s=move(s,"pass")
	expect(exists(s,"bid:1") and not exists(s,"bid:15"),"senior hold; misere must be first call")
	s=move(s,"bid:1")
	expect(not exists(s,"bid:1"),"junior cannot hold")
	s=P.new_game("preferans","sochi",4)
	s=move(s,"bid:15");s=move(s,"bid:16");s=move(s,"pass")
	expect(P.legal_actions(s,s.turn).size()==1,"captive misere cannot switch to ordinary bid")
	s=P.new_game("preferans","sochi",2)
	s=move(s,"pass");s=move(s,"pass");s=move(s,"pass")
	for i in 3:
		expect(s.leader==s.first,"first hand starts first three raspasy")
		if i<2: expect(P._lead(s)==P._suit(s.kitty[i]),"kitty sets lead")
		for j in 3:s=move(s,P.legal_actions(s,s.turn)[0].id)
	s=P.new_game("preferans","sochi",7,{"pool_target":10})
	s.pool=[10,9,7]
	P._credit(s,0,6)
	expect(s.pool==[10,10,10] and s.whist[0]==[0,10,30] and s.hill[0]==-2,"help fullest first then hill")
	s=P.new_game("preferans","sochi",0)
	var bad=s.duplicate(true); bad.hands[0][0]=bad.hands[1][0]
	expect(not P.validate(bad),"reject duplicate card")
	bad=s.duplicate(true);bad.buyer=8
	expect(not P.validate(bad),"reject malformed seat")
	expect(not P.apply_action(s,{"id":"bid:4","value":24}).ok,"forged bid denied")
	var obs=P.view(s,0)
	var other=s.duplicate(true)
	var swap=other.hands[1][2]
	other.hands[1][2]=other.hands[2][4]; other.hands[2][4]=swap
	other.seed=12345678
	expect(P.validate(other),"equivalent hidden world")
	expect(P.view(other,0)==obs,"invisible swap must not change observation")
	expect(P.ai_action(obs,491)==P.ai_action(P.view(other,0),491),"same public information same AI")
	print("Preferans edge assertions ",checks," failures ",broken)
	quit(0 if broken.is_empty() else 1)

