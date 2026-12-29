extends SceneTree
const G=preload("res://scripts/intellectual/robot_domino/provider.gd")
const S=preload("res://scripts/intellectual/robot_domino/surface.gd")
var n=0;var bad=0;var chosen={}
func ck(b:bool,m:String):
	n+=1
	if not b:bad+=1;printerr("FAIL ",m)
func _initialize():go.call_deferred()
func tap(s:Node3D,cam:Camera3D,p:Vector3):
	var q=cam.unproject_position(s.to_global(p));s.pointer_press(q);s.pointer_release(q,40)
func go():
	root.size=Vector2i(1280,720)
	var sc=Node3D.new();root.add_child(sc)
	var cam=Camera3D.new();sc.add_child(cam);cam.position=Vector3(0,1.3,1.1);cam.look_at(Vector3.ZERO);cam.current=true
	for row in G.games():
		var surf=S.new();sc.add_child(surf);surf.setup(row.id,row.variants[0].id,Vector2(1.6,1.0),cam);surf.action_requested.connect(func(a):chosen=a)
		var state=G.new_game(row.id,row.variants[0].id,5)
		var seat=int(state.turn);surf.show_view(G.view(state,seat),false);await process_frame
		ck(surf.stage.get_child_count()>10,"physical components")
		if row.id=="domino":
			var m=G.legal_actions(state,seat)[0];var sel={}
			for t in surf.targets:
				if t.action.type=="select" and t.action.tile==m.tile:sel=t;break
			ck(not sel.is_empty(),"tile physical")
			if not sel.is_empty():
				tap(surf,cam,sel.pos)
				for t in surf.targets:
					if t.action.get("id","")==m.id:tap(surf,cam,t.pos);break
			ck(chosen.get("id")==m.id,"physical matching action")
		else:
			ck(is_instance_valid(surf.editor) and is_instance_valid(surf.robot) and surf.wheels.size()==2,"terminal / robot wheels")
			surf.editor.text="DRIVE 80 80\nWAIT 8\nHALT"
			for t in surf.targets:
				if t.action.type=="program":tap(surf,cam,t.pos);break
			ck(chosen.get("text","")==surf.editor.text,"physical terminal upload")
		surf.queue_free();await process_frame
	print("PHYSICAL ",n-bad,"/",n);quit(int(bad>0))
