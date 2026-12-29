extends SceneTree
const G=preload("res://scripts/intellectual/robot_domino/provider.gd")
func _initialize():
	var scripts=JSON.parse_string(FileAccess.get_file_as_string("res://assets/intellectual/robot_domino/exercises.json"))
	var failures=0
	for v in scripts:
		var s=G.new_game("programmable_robot",v,1,{"program":scripts[v]})
		s=G.apply_action(s,{"type":"run","id":"run"}).state
		for i in range(50):
			if not s.running:break
			s=G.apply_action(s,{"type":"tick","count":32}).state
		print(v," ",s.status," @ ",s.x,",",s.z," clock ",s.clock," ",s.fault)
		if s.status!="won":failures+=1
	print("MISSION ",scripts.size()-failures,"/",scripts.size());quit(int(failures>0))
