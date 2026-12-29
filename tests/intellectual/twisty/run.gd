extends SceneTree
const P=preload("res://scripts/intellectual/twisty/provider.gd")
var checks:=0
var bad:=0
func ck(ok:bool,what:String):
	checks+=1
	if not ok:
		bad+=1
		if bad<20:printerr(what)
func _initialize():
	for info in P.games():
		for v in info.variants:
			for seed in 12:
				var s=P.new_game(info.id,v.id,seed,{"scramble_length":28})
				ck(P.validate(s),"valid scramble "+info.id)
				ck(s==P.new_game(info.id,v.id,seed,{"scramble_length":28}),"determinism")
				ck(not P.solved(s),"scrambled")
				ck(not P.apply_action(s,{"id":"invalid"}).ok,"invalid")
				var snapshot=bytes_to_var(var_to_bytes(s))
				ck(snapshot==s and P.validate(snapshot),"restored")
				var count=0
				while s.status=="playing" and count<121:
					var a=P.suggest(s)
					var result=P.apply_action(s,a);ck(result.ok,"reverse "+str(a))
					if not result.ok:break
					s=result.state;count+=1
					ck(P.validate(s),"move conservation")
				ck(s.status=="won","inverse wins "+info.id)
			var s=P.new_game(info.id,v.id,0,{"mode":"solved"})
			for a in P.legal_actions(s):
				var t=s.duplicate(true)
				for k in (2 if a.type=="slice" else (12 if a.type=="rotate" else 4)):P._advance(t,a)
				if a.type=="rotate":ck(P.solved(t),"layer cyclic")
				else:ck(P.solved(t),"order of rotation")
	print("twisty: ",checks-bad,"/",checks)
	quit(1 if bad else 0)
