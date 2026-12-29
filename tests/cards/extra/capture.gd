extends SceneTree
# Diagnostic capture of the actual shared CardBoard with interaction -> checked rules -> new view.
# Requires a real renderer, not --headless. Output is never packaged in the game.
const P=preload("res://scripts/cards/extra/provider.gd")
const Board=preload("res://scripts/cards/shared/card_board.gd")
var st={}
var board
var title
func _initialize():run.call_deferred()
func play(a):
	var n=P.apply_action(st,a)
	if n.ok:st=n.state;board.show_view(P.view(st))
func run():
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(1050,760)
	var back=ColorRect.new();back.color=Color("#234639");root.add_child(back);back.size=Vector2(1050,760)
	title=Label.new();back.add_child(title);title.position=Vector2(20,12);title.add_theme_font_size_override("font_size",25)
	board=Board.new();back.add_child(board);board.position=Vector2(12,65);board.size=Vector2(1025,680);board.action_requested.connect(play)
	var out=OS.get_environment("CARD_CAPTURE_DIR")
	if out.is_empty():out=OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	DirAccess.make_dir_recursive_absolute(out)
	for g in P.games():
		st=P.new_game(g.id,"classic",12037)
		title.text=g.title+"   ·   Раздача 12037"
		board.show_view(P.view(st),true)
		await create_timer(.7).timeout
		var action=P.suggest(st)
		if not action.is_empty():play(action)
		for j in 35:await process_frame
		await RenderingServer.frame_post_draw
		var err=root.get_texture().get_image().save_png(out+"/"+g.id+".png")
		if err!=OK:quit(1);return
	print("captured six actual rules-driven boards")
	quit()

