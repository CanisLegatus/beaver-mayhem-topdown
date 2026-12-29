extends SceneTree
const P=preload("res://scripts/cards/bridge/provider.gd")
func _initialize()->void:
	for g in ["bridge","whist"]:
		var s:=P.new_game(g,"",0)
		print(g," initial ",JSON.stringify(s.hands)," up=",s.up)
		var i:=0
		while s.phase!="between":
			s=P.apply_action(s,P.ai_action(P.view(s,int(s.turn)),i+31)).state
			i+=1
		print("calls ",JSON.stringify(s.calls)," tricks ",JSON.stringify(s.history)," ledger ",JSON.stringify(s.score))
	quit()

