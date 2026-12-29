extends SceneTree
const P=preload("res://scripts/intellectual/logic/provider.gd")
func _initialize()->void:
	var s=P.new_game("einstein","easy",2)
	for i in 6:
		var h=P.suggest(s,0)
		print("STEP ",i+1,": ",h.label)
		s=P.apply_action(s,h).state
	for seed in range(2,7):
		s=P.new_game("einstein","hard",seed)
		for i in 25:
			var h=P.suggest(s,0)
			if not h.has("explanation_steps"):break
			if h.explanation_steps.any(func(e):return e.kind=="refuted"):
				print("BRANCH seed=",seed," step=",i+1," ",h.label)
				quit();return
			s=P.apply_action(s,h).state
	quit()

