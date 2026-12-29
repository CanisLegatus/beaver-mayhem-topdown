extends SceneTree
const P=preload("res://scripts/cards/bridge/provider.gd")
var errors:=[]
var count:=0
func ck(b:bool,m:String)->void:
	count+=1
	if not b: errors.append(m)
func action(s:Dictionary,id:String)->Dictionary:
	var r:=P.apply_action(s,{"id":id})
	ck(r.ok,id)
	return r.state
func _initialize()->void:
	var s:=P.new_game("bridge","rubber",73)
	ck(P.validate(s),"valid start")
	ck(s==P.new_game("bridge","rubber",73),"repeat")
	ck(not P.apply_action(s,{"id":"double"}).ok,"early double")
	s=action(s,"bid:0")
	s=action(s,"double")
	s=action(s,"redouble")
	s=action(s,"bid:5")
	ck(int(s.factor)==1,"new bid resets")
	for i in 3: s=action(s,"pass")
	ck(s.declarer==3 and s.player==0 and s.dummy==1,"declarer / lead / dummy")
	var before:=P.view(s,0)
	ck(not before.has("seed") and before.zones[1].cards.count(-1)==13,"no hidden opening lead")
	s=action(s,P.legal_actions(s,s.turn)[0].id)
	ck(s.exposed and s.turn==3 and s.player==1 and not P.view(s,0).zones[1].cards.has(-1),"dummy controlled")
	var wrong:Dictionary=P.legal_actions(s,s.turn)[0].duplicate()
	wrong.card=99
	ck(not P.apply_action(s,wrong).ok,"forged card")
	ck(P.winner([{"seat":0,"card":0},{"seat":1,"card":14},{"seat":2,"card":12},{"seat":3,"card":26}],1)==1,"ruff beats ace")
	ck(P.contract_score(3,4,1,10,false)=={"below":100,"above":30,"defense":0},"3NT+1")
	ck(P.contract_score(4,0,2,6,false).defense==800,"down 4 doubled nonvul")
	ck(P.contract_score(4,0,4,6,true).defense==2200,"down 4 redoubled vul")
	ck(P.contract_score(7,4,4,13,true)=={"below":880,"above":1600,"defense":0},"7NTXX grand")
	var t:=P.new_game("bridge","rubber",42)
	for i in 4: t=action(t,"pass")
	ck(t.phase=="between" and t.score.log.size()==1,"passed out")
	for g in ["bridge","whist"]:
		for n in range(5):
			var q:=P.new_game(g,"",n)
			var steps:=0
			while q.status=="playing" and steps<16000:
				var obs:=P.view(q,int(q.turn))
				var a:=P.ai_action(obs,steps+31)
				var r:=P.apply_action(q,a)
				if not r.ok or not P.validate(r.state):
					ck(false,"invalid %s %d #%d"%[g,n,steps])
					break
				q=r.state
				steps+=1
				if steps==12:
					var restored=JSON.parse_string(JSON.stringify(q))
					ck(P.validate(restored),"restore validate")
					ck(JSON.stringify(P.view(restored,int(restored.turn)))==JSON.stringify(P.view(q,int(q.turn))),"restore view")
					q=restored
			ck(q.status=="finished","match stalled "+g)
			print(g," seed=",n," actions=",steps," totals=",q.score.points)
	print("Checks: ",count," errors: ", errors)
	quit(0 if errors.is_empty() else 1)

