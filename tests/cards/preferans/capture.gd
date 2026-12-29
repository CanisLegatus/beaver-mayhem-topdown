extends SceneTree
## QA entry point; no staged PNG, painting or placeholder. Calls real legal moves
## until the authored tutorial's third trick; renders production board & ledger.
const P=preload("res://scripts/cards/preferans/provider.gd")
const Board=preload("res://scripts/cards/shared/card_board.gd")
const Sheet=preload("res://scripts/cards/preferans/score_table.gd")
func _initialize()->void:
	_start.call_deferred()
func _start()->void:
	var lesson=JSON.parse_string(FileAccess.get_file_as_string("res://tests/cards/preferans/lesson.json"))
	var s=P.new_game("preferans","sochi",int(lesson.seed),{"pool_target":2})
	for event in lesson.actions:
		var r=P.apply_action(s,{"id":event.action.id})
		if not r.ok: quit(1);return
		s=r.state
		if s.phase=="play" and s.played.size()==6 and s.trick.size()==2: break
	var o=P.view(s,0)
	var panel=Panel.new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var h=HBoxContainer.new()
	panel.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,16)
	var main=VBoxContainer.new()
	main.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	h.add_child(main)
	var title=Label.new()
	title.text=o.message
	main.add_child(title)
	var board=Board.new()
	board.size_flags_vertical=Control.SIZE_EXPAND_FILL
	main.add_child(board)
	var ledger=Sheet.new()
	ledger.custom_minimum_size.x=238.
	h.add_child(ledger)
	ledger.set_table(o.extra.score_table)
	await process_frame
	board.show_view(o)
	await create_timer(.65).timeout
	if DisplayServer.get_name()=="headless":
		print("QA scene mounted; rendered screenshot requires a graphical display")
		quit(0);return
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	if image==null or image.is_empty(): quit(1);return
	var args=OS.get_cmdline_user_args()
	var path=args[0] if not args.is_empty() else "user://preferans.png"
	var ok=image.save_png(path)==OK
	print("Preferans screenshot: ",path," size ",image.get_size())
	quit(0 if ok else 1)

