extends SceneTree
# Run with a graphics-capable display, never substitutes illustrations for a live frame.
const P=preload("res://scripts/cards/classic/provider.gd")
const Board=preload("res://scripts/cards/shared/card_board.gd")
var s:Dictionary
var board:Control
func _initialize():
	call_deferred("_start")
func _start():
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(1050,670)
	var backdrop=ColorRect.new();root.add_child(backdrop);backdrop.color=Color("#23423b");backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var title=Label.new();root.add_child(title);title.position=Vector2(22,10);title.add_theme_font_size_override("font_size",22)
	board=Board.new();root.add_child(board);board.position=Vector2(13,54);board.size=Vector2(1024,595)
	board.action_requested.connect(_action)
	var out=OS.get_environment("CARD_SCREENSHOTS")
	if out.is_empty():out="user://"
	for info in P.games():
		var variant=info.variants[-1].id
		s=P.new_game(info.id,variant,32)
		title.text=info.title+"  •  "+info.variants[-1].title+"  •  №32"
		board.show_view(P.view(s),true)
		await create_timer(.9).timeout
		var a=P.suggest(s)
		if a.is_empty():quit(2);return
		var before=int(s.moves)
		board.choose_zone(a.from,a.card)
		if int(s.moves)==before:board.choose_zone(a.to,-2)
		if int(s.moves)!=before+1:printerr("board did not accept action");quit(2);return
		await create_timer(.5).timeout
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		if img==null or img.save_png(out.path_join(info.id+".png"))!=OK:quit(1);return
		print(info.id," live action ",a.id," → ",s.moves)
	quit()
func _action(a:Dictionary):
	var r=P.apply_action(s,a)
	if r.ok:s=r.state;board.show_view(P.view(s))

