extends SceneTree
const Core=preload("res://scripts/social_dialogue/core.gd")
const Sheet=preload("res://scripts/social_dialogue/dialogue_panel.gd")
var failures:=0
func _initialize():call_deferred("run")
func ck(ok:bool,msg:String)->void:
 print(("PASS " if ok else "FAIL ")+msg)
 failures+=int(not ok)
func run():
 var db=Core.new()
 var doc=JSON.parse_string(FileAccess.get_file_as_string("res://assets/dialogue/corpus.json"))
 ck(db.install(doc) and db.replies.size()==800 and db.topics.size()==doc.topics.size(),"original corpus and IDs")
 var p={"id":"metro.plotina.courier.dunya","voice":"v.dunya","name":"Дуня","place":"metro","role":"courier","faction":"beaver","district":"Плотина"}
 var mask:=PanelContainer.new();root.add_child(mask);Sheet.mount_frame(mask)
 var ui=Sheet.new();mask.add_child(ui)
 ck(ui.setup(db,func():return p),"dialogue mounts")
 ck(ui.answer.get_parsed_text().length()>12 and ui.transcript.get_child_count()==1,"reply visible without first click")
 ck(not ui.current_topics.has("t.basket"),"new fact is not available before dialogue")
 ui.current_topics["t.start.base"].pressed.emit();await process_frame
 ck(ui.current_topics.has("t.basket") and db.known.has("k.basket_seen"),"list refreshed from knowledge granted by actual response")
 ck(ui.transcript.get_child_count()==2 and ui.answer.get_parsed_text().contains("к югу"),"greeting retained and story has actual route")
 ui.answer.meta_clicked.emit("t.basket");await process_frame
 ck(ui.active_topic=="t.basket" and db.known.has("k.wet_note") and not db.known.has("k.blue_tie"),"inline topic updates actual speaker-specific knowledge")
 var snapshot=db.snapshot()
 var known=Core.new();known.install(doc);known.restore(snapshot)
 ck(known.known.has("k.wet_note") and known.questions(p).any(func(row):return row.id=="t.basket"),"save round trip remembers only earned facts")
 var stranger={"id":"ambient-stranger","name":"Пассажир","place":"metro","role":"resident","faction":"spacex"}
 ck(not known.questions(stranger).any(func(row):return row.id=="t.basket"),"ordinary NPC cannot tell Dunya's story")
 var marker=[false];ui.closed.connect(func():marker[0]=true);ui.back.pressed.emit()
 ck(marker[0],"familiar goodbye control emits close")
 quit(failures)
