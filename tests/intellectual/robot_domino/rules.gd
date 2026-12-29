extends SceneTree
const G=preload("res://scripts/intellectual/robot_domino/provider.gd")
const R=preload("res://scripts/intellectual/robot_domino/robot.gd")
var checks=0;var bad=[]
func ck(b:bool,m:String):
	checks+=1
	if not b:bad.append(m);if bad.size()<8:push_error(m)
func act(s:Dictionary,id:String,extra:Dictionary={})->Dictionary:
	var a={}
	for candidate in G.legal_actions(s,int(s.turn)):
		if candidate.id==id:a=candidate.duplicate();break
	a.merge(extra,true)
	var r=G.apply_action(s,a);ck(r.ok,id);return r.state
func _initialize():
	for v in G.games()[1].variants:
		for k in range(8):
			var s=G.new_game("domino",v.id,k+4,{"players":2 if k%2==0 else 4,"limit":35});var j=0
			while s.status=="playing" and j<1500:
				ck(G.validate(s),"valid "+v.id)
				var o=G.view(s,s.turn)
				for i in range(s.n):
					if i!=s.turn:ck(o.hands[i].all(func(x):return x==-1),"hidden")
				var m=G.ai_action(o,j+123);var result=G.apply_action(s,m)
				ck(result.ok,"AI legal")
				if not result.ok:break
				s=result.state;j+=1
			ck(s.status=="finished" and G.validate(s),"end "+v.id)
	var r=G.new_game("programmable_robot","custom",33)
	ck(G.validate(r),"valid robot")
	r=act(r,"program",{"text":"SET R0 7\nCALL calc\nSTORE 10 R0\nLOAD R2 10\nPUSH R2\nPOP R3\nCMP R3 21\nJNZ fail\nWRITE LEFT 80\nWRITE RIGHT 80\nWAIT 8\nHALT\ncalc: MUL R0 3\nRET\nfail: DIV R0 0"})
	r=act(r,"run");var res=G.apply_action(r,{"type":"tick","count":40});ck(res.ok,"clock")
	r=res.state;ck(r.halted and r.registers.R3==21 and r.memory[10]==21 and r.x>2.0,"VM call/stack/memory/motor")
	ck(G.validate(r),"state robot")
	r=act(r,"program",{"text":"SET R0 1\nDIV R0 0"});r=act(r,"step");r=act(r,"step");ck(not r.fault.is_empty() and not r.running,"divide by zero")
	print("ROBOT DOMINO ",checks-bad.size(),"/",checks," failures ",bad.slice(0,5));quit(0 if bad.is_empty() else 1)
