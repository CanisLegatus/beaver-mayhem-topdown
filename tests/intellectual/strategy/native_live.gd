extends SceneTree
const P=preload("res://scripts/intellectual/strategy/provider.gd")
const E=preload("res://scripts/intellectual/strategy/native_engine.gd")
var result:Dictionary={}
var failed_reason:=""
func _initialize()->void:
	call_deferred("_run")
func _run()->void:
	var game:="shogi"
	for arg in OS.get_cmdline_user_args():
		if arg=="xiangqi":game=arg
	var engine:=E.new();root.add_child(engine)
	engine.answered.connect(func(tag:String,action:Dictionary,diagnostic:Dictionary):result={"tag":tag,"action":action,"data":diagnostic})
	engine.failed.connect(func(_tag:String,reason:String):failed_reason=reason)
	var s:=P.new_game(game,"standard" if game=="shogi" else "wxf",0)
	if not engine.request(P.view(s),"rev1",250):push_error("Native unavailable "+failed_reason);quit(1);return
	var until:=Time.get_ticks_msec()+30000
	while result.is_empty() and failed_reason.is_empty() and Time.get_ticks_msec()<until:
		await process_frame
	if not failed_reason.is_empty() or result.is_empty():push_error("Native answer failed: "+failed_reason);quit(1);return
	var reply:=P.apply_action(s,result.action)
	if not reply.ok:push_error("Native returned illegal action");quit(1);return
	print("Real native decision: ",JSON.stringify(result))
	engine.stop()
	quit()
