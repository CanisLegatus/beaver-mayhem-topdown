extends SceneTree
# Real Godot rule-driven table capture. Not the 3D guard booth or an Android FPS claim.
const G=preload("res://scripts/cards/poker_durak/provider.gd")
const Board=preload("res://scripts/cards/shared/card_board.gd")
var s={};var board;var title;var buttons
func _initialize():run.call_deferred()
func run():
	root.size=Vector2i(1050,650)
	var panel=ColorRect.new();root.add_child(panel);panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);panel.color=Color("#183b35")
	title=Label.new();panel.add_child(title);title.position=Vector2(26,12);title.add_theme_font_size_override("font_size",25)
	board=Board.new();panel.add_child(board);board.position=Vector2(20,72);board.size=Vector2(1000,465);board.action_requested.connect(play)
	buttons=HFlowContainer.new();panel.add_child(buttons);buttons.position=Vector2(20,545);buttons.size=Vector2(1000,96)
	for id in ["holdem","five_card_draw","durak","transfer_durak"]:
		s=G.new_game(id,"standard",5,{"players":2,"chips":[100,100]})
		for k in range(2 if id!="five_card_draw" else 0):
			var acts=G.legal_actions(s,s.turn)
			var m=acts[0]
			for a in acts:
				if a.type in ["check","call","defend","transfer"]:m=a;break
			s=G.apply_action(s,m).state
		draw_()
		await create_timer(.8).timeout
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		if img==null or img.is_empty():quit(1);return
		var out=str(OS.get_environment("CARD_CAPTURE_DIR"))+"/"+id+".png"
		if img.save_png(out)!=OK:quit(1);return
	quit(0)
func draw_():
	var o=G.view(s,maxi(0,int(s.turn)));o.seat=s.turn
	title.text=str(G.META[s.game][0])+"   /   "+str(o.message)
	board.show_view(o,true)
	for b in buttons.get_children():buttons.remove_child(b);b.queue_free()
	for a in o.actions:
		var b=Button.new();b.text=a.label;buttons.add_child(b);b.pressed.connect(play.bind(a))
func play(a):
	var r=G.apply_action(s,a)
	if r.ok:s=r.state;draw_()
