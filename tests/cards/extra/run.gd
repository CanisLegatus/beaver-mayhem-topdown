extends SceneTree
const P=preload("res://scripts/cards/extra/provider.gd")
var checks=0
var failed=0
func ck(condition,label):
	checks+=1
	if not condition:
		failed+=1
		printerr("FAIL ",label)
func _initialize():
	for info in P.games():
		for seedn in [11,82,39]:
			var st=P.new_game(info.id,"classic",seedn,{"mode":"solvable"})
			ck(P.validate(st),info.id+" opening")
			var proof=st.proof.duplicate()
			for i in proof.size():
				var n=P.apply_action(st,{"id":proof[i]})
				if not n.ok:
					ck(false,"%s proof step %d %s"%[info.id,i,proof[i]]);break
				st=n.state
				ck(P.validate(st),info.id+" card conservation")
				if i%13==0:st=JSON.parse_string(JSON.stringify(st))
			ck(st.status=="won",info.id+" witness won")
			st=P.new_game(info.id,"classic",seedn)
			var before=st.duplicate(true)
			ck(not P.apply_action(st,{"id":"invented"}).ok,info.id+" rejects")
			var acts=P.legal_actions(st)
			ck(not acts.is_empty(),info.id+" initial actions")
			if not acts.is_empty():
				var n=P.apply_action(st,acts.back());ck(n.ok,info.id+" draw")
				var m=P.apply_action(n.state,{"id":"undo///0"})
				ck(m.ok and m.state==before,info.id+" undo")
			ck(P.new_game(info.id,"classic",seedn,{"mode":"replay"}).z==before.z,info.id+" reproducible")
			ck(st==before,info.id+" immutable")
	print("extra checks: ",checks," failures: ",failed)
	quit(1 if failed>0 else 0)

