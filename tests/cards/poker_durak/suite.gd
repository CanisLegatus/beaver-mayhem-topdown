extends SceneTree
const G=preload("res://scripts/cards/poker_durak/provider.gd")
const C=preload("res://scripts/cards/poker_durak/core.gd")
const P=preload("res://scripts/cards/poker_durak/poker.gd")
var checks=0
var bad=[]
func ck(b:bool,what:String):
	checks+=1
	if not b:bad.append(what);if bad.size()<8:push_error(what)
func _initialize():
	for v in G.games():
		for k in range(10):
			var n=(2+k%4) if v.id=="five_card_draw" else (2+k%5)
			var s=G.new_game(v.id,"standard",k+1,{"players":n,"chips":[18,35,60,101,135,207].slice(0,n),"big_blind":8})
			var twin=G.new_game(v.id,"standard",k+1,{"players":n,"chips":[18,35,60,101,135,207].slice(0,n),"big_blind":8})
			ck(s==twin,"seed");var j=0
			while s.status=="playing" and j<1500:
				ck(G.validate(s),"valid "+str(v.id)+str(k)+":"+str(j))
				var o=G.view(s,s.turn);ck(not o.has("seed") and not o.extra.has("seed") and not o.extra.has("deck"),"hidden")
				for z in o.zones:
					if z.has("seat") and z.seat!=s.turn:
						ck(z.cards.all(func(x):return x==-1),"hidden hand")
				var m=G.ai_action(o,17+j*731+k)
				var illegal=G.apply_action(s,{"id":"made_up"})
				ck(not illegal.ok and illegal.state==s,"reject")
				if j%11==0:
					s=JSON.parse_string(JSON.stringify(s))
					ck(G.validate(s),"restore")
				var d=G.apply_action(s,m)
				ck(d.ok,"AI illegal "+str(m))
				if not d.ok:break
				s=d.state;j+=1
			ck(s.status=="finished" and G.validate(s),"finish "+v.id+":"+str(k))
	# Published ranking boundaries and wheel handling.
	ck(C.poker_score([0,1,2,3,4])<C.poker_score([1,2,3,4,5]),"wheel")
	ck(C.poker_score([0,13,26,39,12])>C.poker_score([0,13,26,39,11]),"kicker")
	ck(C.poker_score([0,13,26,39,12,25,38])>C.poker_score([0,13,26,12,25]),"quads beat full")
	# Layered all-in: AA collects 30, KK 40, QQ unmatched 30.
	var t={"n":3,"show":false,"folded":[false,false,false],"hands":[[0,13],[12,25],[11,24]],"spent":[10,30,60],"board":[1,15,32,46,9],"button":0,"payouts":[0,0,0],"pots":[],"stack":[0,0,0]}
	P._finish(t);ck(t.payouts==[30,40,30],"side pot")
	# Tied board splits odd chip left of dealer, not by suit.
	var u={"n":3,"folded":[false,false,true],"hands":[[13,14],[26,27],[39,40]],"spent":[5,5,5],"board":[8,9,10,11,12],"button":0,"payouts":[0,0,0],"pots":[],"stack":[0,0,0]}
	P._finish(u);ck(u.payouts==[7,8,0],"odd chip")
	var sm=G.new_game("holdem","standard",2,{"players":4})
	sm.street=[30,40,30,30];sm.target=40;sm.last_seen=[30,-1,30,-1];sm.last_raise=20;sm.turn=0
	ck(not G.legal_actions(sm,0).any(func(a):return a.type=="raise"),"underraise no reopen")
	sm.target=50
	ck(G.legal_actions(sm,0).any(func(a):return a.type=="raise"),"cumulative reopening")
	print("cards/poker_durak: ",checks," checks, ",bad.size()," failures ",bad.slice(0,5))
	quit(0 if bad.is_empty() else 1)
