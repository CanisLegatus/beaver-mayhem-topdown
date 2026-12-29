extends SceneTree
const G=preload("res://scripts/cards/poker_durak/provider.gd")
const C=preload("res://scripts/cards/poker_durak/core.gd")
const FF=preload("res://scripts/cards/poker_durak/foolfish_observer.gd")
var count_=0;var fails=[]
func ck(b:bool,m:String):
	count_+=1
	if not b:fails.append(m);if fails.size()<=8:push_error(m)
func action(s:Dictionary,t:String,filter:Callable=Callable())->Dictionary:
	for m in G.legal_actions(s,s.turn):
		if m.type==t and (not filter.is_valid() or filter.call(m)):return m
	return {}
func _initialize():
	for n in range(2,10):
		for chips in [[1,1,1,1,1,1,1,1,1],[1,1,7,3,4,50,5,8,90],[100,100,100,100,100,100,100,100,100]]:
			var s=G.new_game("holdem","standard",27,{"players":n,"chips":chips.slice(0,n),"big_blind":10});var steps=0
			while s.status=="playing" and steps<64:
				var a=action(s,"all_in")
				if a.is_empty():a=action(s,"call")
				if a.is_empty():a=action(s,"check")
				ck(not a.is_empty(),"decision")
				if a.is_empty():break
				s=G.apply_action(s,a).state;steps+=1
			ck(G.validate(s) and s.status=="finished","short forced stack")
	ck(G.new_game("holdem","standard",3,{"players":2,"chips":[0,20]}).is_empty(),"no phantom buy-in")
	ck(G.new_game("holdem","standard",3,{"players":2,"chips":[100]}).is_empty(),"no fabricated vacant stack")
	var draw=G.new_game("five_card_draw","standard",12,{"players":5,"chips":1,"ante":2})
	ck(draw.phase=="exchange","all-in players draw")
	for k in range(5):
		ck(G.legal_actions(draw,draw.turn).size()==32,"all 32 draw choices")
		var m=action(draw,"draw",func(x):return x.count==5)
		draw=G.apply_action(draw,m).state
	ck(draw.deck.size()==2 and draw.dead.size()==25 and G.validate(draw),"all five draw 5, distinct cards")
	var p=G.new_game("holdem","standard",22,{"players":2,"button":1})
	ck(p.turn==1 and p.street==[10,5],"heads-up blinds")
	var r=action(p,"raise");var low=r.duplicate();low.amount=int(r.min)-1;ck(not G.apply_action(p,low).ok,"raise min")
	var high=r.duplicate();high.amount=int(r.max)+1;ck(not G.apply_action(p,high).ok,"raise max")
	var frac=r.duplicate();frac.amount=21.5;ck(not G.apply_action(p,frac).ok,"integer chips")
	p=G.apply_action(p,action(p,"call")).state;p=G.apply_action(p,action(p,"check")).state
	ck(p.phase=="flop" and p.turn==0,"heads-up postflop")
	# Evaluator direct seven cards vs explicit enumeration of all 21 five-card subsets.
	for k in range(1100):
		var seven=C.deck(k+90).slice(0,7);var best=-1
		for x in range(7):
			for y in range(x+1,7):
				var hand=seven.duplicate();hand.remove_at(y);hand.remove_at(x)
				best=maxi(best,C.poker_score(hand))
		ck(best==C.poker_score(seven),"seven subset equivalence")
	var s=G.new_game("transfer_durak","standard",33,{"players":2})
	s.hands=[[6,19,10],[32,9,22]];s.att=[];s.def=[];s.turn=0;s.phase="lead";s.attacker=0;s.original=0;s.defender=1;s.cap=3;s.deck=[];s.out=[]
	var pair=action(s,"attack",func(a):return a.count==2)
	ck(not pair.is_empty(),"multi lead")
	var next=G.apply_action(s,pair).state
	ck(action(next,"transfer").is_empty(),"cannot transfer three to one left")
	var single=action(s,"attack",func(a):return a.card==6 and a.count==1)
	next=G.apply_action(s,single).state
	ck(not action(next,"transfer").is_empty(),"transfer 2 back to two")
	var back=G.apply_action(next,action(next,"transfer")).state
	ck(back.att.size()==2 and back.defender==0 and back.original==0,"transfer roles")
	var two=G.new_game("durak","standard",4,{"players":2})
	var seat=int(two.turn);var obs=G.view(two,seat)
	var alt=two.duplicate(true);var temp=alt.hands[1-seat][0];alt.hands[1-seat][0]=alt.deck[1];alt.deck[1]=temp
	var obs2=G.view(alt,seat)
	ck(obs==obs2 and FF.position(obs)==FF.position(obs2),"masked position independent of real opponent")
	ck(G.ai_action(obs,22)==G.ai_action(obs2,22),"honest AI")
	var lead=action(two,"attack",func(a):return a.count==1)
	ck(FF.match_legal(obs,"attack "+FF.card(lead.card)).id==lead.id,"FoolFish legal map")
	ck(FF.match_legal(obs,"cover xxx>yyy").is_empty(),"FoolFish rejects invalid reply")
	print("cards/poker_durak edges: ",count_," checks, ",fails.size()," failures ",fails.slice(0,4))
	quit(0 if fails.is_empty() else 1)
