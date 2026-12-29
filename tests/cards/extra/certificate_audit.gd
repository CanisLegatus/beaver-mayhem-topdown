extends SceneTree
# Offline witness verification. Do not execute this exhaustive QA job on the main gameplay thread.
const Rules=preload("res://scripts/cards/extra/provider.gd")
func _initialize():
	var wins=0;var moves=0;var total=0
	for d in Rules.games():
		var seen={}
		for i in 128:
			var number=20270101 if i==0 else i*1471-1641
			var s=Rules.new_game(d.id,"classic",number,{"mode":"solvable"})
			var proof:Array=s.proof.duplicate()
			seen[JSON.stringify(s.z)]=true;total+=1
			for action_id in proof:
				var result=Rules.apply_action(s,{"id":action_id})
				if not result.ok:printerr(d.id,"/",number,": ",action_id);quit(1);return
				s=result.state
				if not Rules.validate(s):printerr("invalid: ",d.id,"/",number);quit(1);return
				moves+=1
			if s.status!="won":printerr("not won: ",d.id,"/",number);quit(1);return
			wins+=1
		print(d.id,": ",seen.size(),"/128 distinct openings")
	print(wins,"/",total," certified wins, ",moves," legal actions verified")
	quit()

