extends SceneTree
# Replay the published walkthrough. No dependency on future policy revisions.
const P=preload("res://scripts/cards/preferans/provider.gd")
func _initialize()->void:
	var lesson=JSON.parse_string(FileAccess.get_file_as_string("res://tests/cards/preferans/lesson.json"))
	var s=P.new_game("preferans","sochi",int(lesson.seed),{"pool_target":2})
	if JSON.parse_string(JSON.stringify(s.hands))!=lesson.start:
		quit(1)
		return
	for event in lesson.actions:
		if int(s.turn)!=int(event.seat) or s.phase!=event.phase:
			quit(1)
			return
		var r=P.apply_action(s,{"id":event.action.id})
		if not r.ok or not P.validate(r.state):
			quit(1)
			return
		s=r.state
	for pair in [["tricks","tricks"],["history","history"],["pool","pool"],["hill","hill"],["whist","whist"],["buried","discard"],["kitty_seen","kitty"]]:
		if JSON.parse_string(JSON.stringify(s[pair[0]]))!=lesson[pair[1]]:
			quit(1)
			return
	print("Book walkthrough: all actions, 10 tricks, 32 cards and scores replayed")
	quit(0)

