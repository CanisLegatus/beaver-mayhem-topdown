extends SceneTree
## Real production SessionPanel + provider. Automated legal inputs, no mocked state.
## Godot --path . --script tests/cards/bridge/capture.gd -- --out=/tmp/card-captures
const P=preload("res://scripts/cards/bridge/provider.gd")
const SessionPanel=preload("res://scripts/cards/shared/session_panel.gd")
var dest:="user://card-captures"
var failed:=false
var panel
func _initialize()->void:
	call_deferred("_capture")

func _capture()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): dest=arg.substr(6)
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dest))!=OK: quit(2); return
	root.size=Vector2i(1280,720)
	panel=SessionPanel.new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	for entry in P.games():
		var s:=P.new_game(entry.id,entry.variants[0].id,0)
		var step:=0
		if entry.id=="bridge":
			while step<4:
				s=_advance(s,step)
				step+=1
			await _save_view(s,entry,"bridge-auction")
		while s.phase!="play" or not (s.trick.size()==2 and s.history.size()>=2 and int(s.turn)==0):
			s=_advance(s,step)
			step+=1
			if step>200: push_error("Could not reach legal capture turn"); quit(1);return
		await _save_view(s,entry,entry.id+"-trick")
	quit(1 if failed else 0)

func _advance(s:Dictionary,step:int)->Dictionary:
	var action:=P.ai_action(P.view(s,int(s.turn)),step+31)
	var r:=P.apply_action(s,action)
	if not r.ok or not P.validate(r.state): failed=true;push_error("Illegal capture transition")
	return r.state

func _save_view(s:Dictionary,entry:Dictionary,name:String)->void:
	panel.update_view(P.view(s,int(s.turn)),entry,false,true,false,false)
	await create_timer(.9).timeout
	if DisplayServer.get_name()=="headless":
		print("HEADLESS: verified panel only, no screenshot: ",name)
		return
	await RenderingServer.frame_post_draw
	var pic:Image=root.get_texture().get_image()
	if pic==null or pic.is_empty() or pic.save_png(dest.path_join(name+".png"))!=OK:
		failed=true
		push_error("No screenshot: "+name)
	else: print("Rendered ",dest.path_join(name+".png"))

