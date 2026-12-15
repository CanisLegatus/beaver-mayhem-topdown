extends SceneTree
const Rules=preload("res://scripts/billiards/rules.gd")
var r:=Rules.new()
var checks:=0
var failed:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failed+=1;printerr("FAIL: ",label)
func b(id:int,p:Vector2)->Dictionary:
 return {"id":id,"position":p,"active":true,"spin":Vector3.ZERO,"velocity":Vector2.ZERO}
func hit(a:=0,c:=1)->Dictionary:return {"kind":"ball","ball":a,"other":c}
func rail(id:int,p:Vector2)->Dictionary:return {"kind":"rail","ball":id,"position":p}
func pocket(id:int)->Dictionary:return {"kind":"pocket","ball":id}
func _initialize()->void:
 var balls:=[b(0,Vector2(0,-.8)),b(1,Vector2(0,.5)),b(2,Vector2(.6,.5)),b(3,Vector2(-.6,.5))]
 check(not r.can_strike(1,balls),"only opening cue")
 check(r.begin_shot(0,balls),"start shot")
 check(not r.begin_shot(0,balls),"no overlapping shots")
 r.observe([hit(),rail(1,Vector2(.87,0)),rail(2,Vector2(.87,0)),rail(3,Vector2(-.87,0))],balls)
 var result:=r.finish_shot(balls)
 check(not result.foul and result.turn==1,"legal three-object-ball break")
 check(r.can_strike(2,balls),"free choice after break")
 r.begin_shot(2,balls)
 r.observe([hit(2,1),pocket(2),pocket(1),pocket(1)],balls)
 result=r.finish_shot(balls)
 check(result.points==2 and r.turn==1,"self pot and object pot both count, duplicates do not")
 r.begin_shot(2,balls)
 r.observe([pocket(2)],balls)
 result=r.finish_shot(balls)
 check(result.foul and result.points==0 and result.respot==[2] and r.turn==0,"missed contact is foul and calls for restoration")
 check(not r.can_strike(0,balls),"penalty before next shot")
 check(r.award_penalty(3,balls) and not balls[3].active and r.scores[0]==1,"penalty requires taking a real table ball")
 check(not r.award_penalty(1,balls),"no second penalty")
 r.begin_shot(0,balls)
 r.observe([hit(),rail(0,Vector2(.87,0)),rail(0,Vector2(0,1.74))],balls)
 result=r.finish_shot(balls)
 check(not result.foul and r.turn==1,"two distinct rail finish")
 r.begin_shot(1,balls)
 r.observe([hit(1,2),rail(1,Vector2(.87,.4))],balls)
 balls[1].position.y=-.6
 r.observe([],balls)
 result=r.finish_shot(balls)
 check(not result.foul,"cushion followed by center cross")
 r.scores[0]=7
 r.begin_shot(0,balls)
 r.observe([hit(),pocket(1)],balls)
 check(r.finish_shot(balls).winner==0 and r.scores[0]==8,"first to eight")
 r.reset()
 var p:=r.plan(balls,1.0,17)
 check(p.ball==0 and p.direction.is_normalized(),"AI uses legal opening cue")
 r.opening=false
 p=r.plan(balls,0.2,17)
 check(not p.is_empty() and r.can_strike(p.ball,balls) and p==r.plan(balls,0.2,17),"seeded fair input")
 print("Billiards rules: ",checks," checks, ",failed," failures")
 quit(0 if failed==0 else 1)
