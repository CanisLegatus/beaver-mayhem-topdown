extends SceneTree
## Verify the actual QTE overlay, safe dimensions, guarded input and outcome presentation.
const QTE=preload("res://scripts/interiors/house_qte.gd")
const Access=preload("res://scripts/interiors/house_access.gd")
var passed:=0
var failed:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1;printerr("FAIL service overlay: ",label)
func _run()->void:
 root.size=Vector2i(960,540)
 var screen:=QTE.new();root.add_child(screen)
 await process_frame
 check(screen.choose.size.y>=44. and screen.back.size.y>=44.,"large action controls")
 check(Rect2(Vector2.ZERO,screen.plate.size).encloses(screen.choose.get_rect()) and Rect2(Vector2.ZERO,screen.plate.size).encloses(screen.back.get_rect()),"controls contained by modal")
 var selected:Array=[]
 screen.selected.connect(func(marker:float):selected.push_back(marker))
 screen.commit()
 check(selected.is_empty(),"initial press cannot commit")
 screen.ready_at_usec=0
 screen.marker=.5
 screen.commit()
 screen.commit()
 check(selected==[.5] and screen.choose.disabled and screen.back.disabled,"one selection only")
 var outcome:Dictionary=Access.verdict(.5,.5,false)
 screen.set_outcome(outcome,0)
 check(screen.status.text=="Без тревоги" and not screen.timer_label.visible,"quiet success shown with timer hidden")
 screen.set_outcome(Access.verdict(.65,.5,false),1)
 check(screen.status.text.contains("розыск 1"),"alarm truth remains visible")
 root.size=Vector2i(2048,921)
 await process_frame
 check(root.get_visible_rect().encloses(screen.plate.get_global_rect()),"wide frame stays within safe logical area")
 screen.queue_free();await process_frame
 print("SERVICE OVERLAY ",passed,"/",passed+failed)
 quit(0 if failed==0 else 1)
