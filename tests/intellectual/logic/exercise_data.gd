extends SceneTree
const P=preload("res://scripts/intellectual/logic/provider.gd")
const LO=preload("res://scripts/intellectual/logic/lights_out.gd")
const EI=preload("res://scripts/intellectual/logic/einstein.gd")
func _initialize()->void:
	var s=P.new_game("lights_out","5x5",17,{"difficulty":1})
	print("LIGHTS ",s.board," ",LO.solve(s.n,s.board))
	s=P.new_game("ricochet","8x8",71,{"difficulty":1})
	print("RICOCHET ",s.robots," target=",s.target," robot=",s.target_robot," actions=",s.certificate)
	s=P.new_game("einstein","easy",2)
	print("EINSTEIN clues ",s.clues," proof ",EI.solve(s.n,s.categories,s.clues))
	quit()

