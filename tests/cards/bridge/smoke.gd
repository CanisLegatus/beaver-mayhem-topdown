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
	# Case fixtures for the ledger, independent of the deal generator.
	var rubber:=P.new_game("bridge","rubber",8)
	rubber.bid=12 # 3 hearts, 9 required
	rubber.declarer=0
	rubber.factor=1
	rubber.trump=1
	rubber.tricks=[10,3]
	P._end_board(rubber,false)
	ck(rubber.score.line==[90,0] and rubber.score.points==[120,0],"partscore plus independent overtrick")
	rubber.bid=0
	rubber.trump=2
	rubber.tricks=[7,6]
	P._end_board(rubber,false)
	ck(rubber.score.games==[1,0] and rubber.score.line==[0,0],"partscore carry and reset")
	rubber.bid=17 # 4 hearts, 10 required
	rubber.trump=1
	rubber.tricks=[10,3]
	P._end_board(rubber,false)
	ck(rubber.status=="finished" and rubber.score.points==[960,0] and rubber.score.winner_team==0,"two-game shutout bonus")
	var hand:=P.new_game("bridge","rubber",33)
	hand.bid=4
	hand.bidder=0
	hand.calls=[{"type":"bid","bid":4,"seat":0}]
	hand.hands=[[0,13,26,39],[],[],[]]
	P._start_play(hand)
	ck(hand.honor==[150,0],"four aces same hand in NT")
	hand.hands=[[0,13],[26,39],[],[]]
	P._start_play(hand)
	# Reset comes with each new deal; test a fresh hand to avoid reusing award.
	var other:=P.new_game("bridge","rubber",34)
	other.bid=3
	other.bidder=0
	other.calls=[{"type":"bid","bid":3,"seat":0}]
	other.hands=[[],[0,9,10,11,12],[],[]]
	P._start_play(other)
	ck(other.honor==[0,150],"honors can belong to defense")
	var auction:=P.new_game("bridge","rubber",19)
	for next in ["bid:2","pass","bid:12","pass","pass","pass"]: auction=action(auction,next)
	ck(auction.declarer==0 and auction.dummy==2,"first bidder not final bidder declares")
	var o1:=P.view(auction,1)
	var varied:=auction.duplicate(true)
	var temp=varied.hands[0][0]
	varied.hands[0][0]=varied.hands[2][0]
	varied.hands[2][0]=temp
	var o2:=P.view(varied,1)
	ck(o1==o2 and P.ai_action(o1,999)==P.ai_action(o2,999),"exchange of unseen hands cannot change AI")
	var lead_state:=P.new_game("whist","classic",3)
	var lead= P.legal_actions(lead_state,int(lead_state.turn))[0]
	lead_state=action(lead_state,lead.id)
	var lead_suit:=int(lead.card)/13
	var wrong_card:=-1
	var can_follow:=false
	for c in lead_state.hands[int(lead_state.player)]:
		if int(c)/13==lead_suit: can_follow=true
		else: wrong_card=int(c)
	ck(can_follow and wrong_card>=0 and not P.apply_action(lead_state,{"id":"play:"+str(wrong_card)}).ok,"revoke rejected")
	var broken:=lead_state.duplicate(true)
	broken.hands[0].append(broken.hands[1][0])
	ck(not P.validate(broken),"duplicated physical card rejected")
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

