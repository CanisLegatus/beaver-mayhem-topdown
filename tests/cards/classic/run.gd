extends SceneTree
const P=preload("res://scripts/cards/classic/provider.gd")
var failures=0
var checks=0
func check(cond:bool,message:String):
	checks+=1
	if not cond:failures+=1;printerr(message)
func _initialize():
	for info in P.games():
		for v in info.variants:
			var counts={"draw1":272,"draw3":128,"yukon":280}
			var limit=int(counts.get(info.id,counts.get(v.id,128))) if "--full" in OS.get_cmdline_user_args() else 3
			for n in range(limit):
				var s=P.new_game(info.id,v.id,n)
				check(P.validate(s),"invalid opening %s %s"%[info.id,n])
				check(s==P.new_game(info.id,v.id,n),"nondeterministic")
				var a=P.legal_actions(s)
				if not a.is_empty():
					var next=P.apply_action(s,a.front());check(next.ok and P.validate(next.state),"legal invalid")
				check(not P.apply_action(s,{"id":"bad"}).ok,"invalid accepted")
				var certified=P.new_game(info.id,v.id,n,{"mode":"solvable"})
				if not check_open(certified):continue
				s=certified
				for key in certified.certificate.steps:
					var res=P.apply_action(s,{"id":key})
					if not res.ok:check(false,"witness fails %s %s seed %s move %s: %s"%[info.id,v.id,n,s.moves,key]);break
					s=res.state
					check(P.validate(s),"conservation")
				check(s.status=="won","witness not won")
			print(info.id," ",v.id," complete")
	print("classic: ",checks-failures,"/",checks)
	quit(1 if failures else 0)
func check_open(s:Dictionary)->bool:
	check(not s.is_empty() and P.validate(s),"invalid certified opening")
	return not s.is_empty()

