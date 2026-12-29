extends SceneTree
const P=preload("res://scripts/cards/preferans/provider.gd")
var total=0
var failures=[]
var counts={}
func ck(b:bool,msg:String)->void:
	total+=1
	if not b and failures.size()<12: failures.append(msg)
func _initialize()->void:
	var worst=0
	for seed in 12:
		var s=P.new_game("preferans","sochi",seed,{"pool_target":4})
		ck(s==P.new_game("preferans","sochi",seed,{"pool_target":4}),"seed")
		var n=0
		while s.status!="finished" and n<4500:
			ck(P.validate(s),"invariant seed=%d n=%d"%[seed,n])
			var o=P.view(s,s.turn)
			for other in 3:
				if other!=int(s.turn) and not (s.open and other!=int(s.buyer)):
					for c in o.zones[other].cards: ck(int(c)==-1,"leak")
			ck(not o.extra.has("seed") and not o.has("seed"),"seed leak")
			var a=P.ai_action(o,n)
			var r=P.apply_action(s,a)
			ck(r.ok,"illegal AI move")
			if not r.ok: break
			if n%41==0:
				var re=JSON.parse_string(JSON.stringify(s))
				ck(P.validate(re),"save")
				var result=P.apply_action(re,a)
				var clean=JSON.parse_string(JSON.stringify(result.state))
				var wanted=JSON.parse_string(JSON.stringify(r.state))
				if clean!=wanted and failures.is_empty():
					print("DELTA ",n," ",a," ",result.ok)
					for key in wanted:
						if clean.get(key)!=wanted[key]: print(key,": ",clean.get(key)," vs ",wanted[key])
				ck(clean==wanted,"roundtrip")
				var reject=P.apply_action(s,{"id":"not-legal"})
				ck(not reject.ok and reject.state==s,"reject")
			if s.phase=="between": counts[P._title(s.contract)]=int(counts.get(P._title(s.contract),0))+1
			s=r.state
			n+=1
		worst=maxi(n,worst)
		ck(s.status=="finished","timeout "+str(seed))
		if s.status=="finished": ck(int(s.result[0])+int(s.result[1])+int(s.result[2])==0,"money")
	var f=P.new_game("preferans","sochi",3,{})
	f.phase="play"; f.contract=0; f.actor=0; f.trick=[14]; f.hands=[[19,12,24],[],[]]
	ck(P._playable(f)==[19,24],"follow suit")
	f.hands[0]=[12,43]
	ck(P._playable(f)==[12],"must trump")
	f.contract=4
	ck(P._playable(f)==[12,43],"NT cannot trump")
	f=P.new_game("preferans","sochi",3,{"pool_target":20})
	f.contract=5; f.buyer=0; f.def=["","whist","pass"]; f.tricks=[9,1,0]
	P._finish(f,"played")
	ck(f.pool==[4,0,0] and f.hill==[0,4,0] and f.whist[1][0]==4,"responsible whist")
	f.contract=15; f.tricks=[2,4,4]; P._finish(f,"played")
	ck(f.hill[0]==20,"misere undertricks")
	f.contract=-1; f.tricks=[1,4,5]; P._finish(f,"played")
	ck(f.hill==[20,7,4],"raspasy amnesty")
	print("Assertions ",total," failures ",failures," max actions ",worst," contracts ",counts)
	quit(0 if failures.is_empty() else 1)

