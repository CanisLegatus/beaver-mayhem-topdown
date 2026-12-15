extends SceneTree
const Y=preload("res://scripts/jobs/yard.gd")
var checks=0
var errors=0
func check(ok:bool,label:String):
 checks+=1
 if not ok:errors+=1;printerr(label)

func _initialize():
 for n in 100:
  var p=Y.create("picker",n)
  var route=Y.Picker.score_plan(p,true)
  check(route.done,"picker has route")
  for i in route.inputs:Y.turn("picker",p,i)
  check(p.done and p.sent.size()==6,"fulfilled both manifests")
  var q=Y.create("sorter",n)
  check(Y.Match.hits(q.board).is_empty() and Y.Match.options(q.board).size()>=3,"stable playable sorter")
  var original=q.board.duplicate()
  Y.turn("sorter",q,30)
  check(q.hint.size()==2 and q.moves==q.limit,"hint is legal and free")
  Y.turn("sorter",q,q.hint[0])
  var b=Y.Match.hint(q)
  Y.turn("sorter",q,b[1])
  check(q.moves==q.limit-1 and q.fx.size()>=2,"one exchange / visual cascade")
  for t in 36:Y.tick("sorter",q,.1)
  Y.turn("sorter",q,31)
  check(q.board==original and q.moves==q.limit and q.points==0 and q.sent==[0,0,0,0],"undo restores inventory and moves")
  for step in 14:
   if Y.Match.complete(q):break
   var move=Y.Match.hint(q)
   check(move.size()==2,"no unmoving state")
   if move.is_empty():break
   Y.turn("sorter",q,move[0]);Y.turn("sorter",q,move[1])
   check(q.fx.size()<=9 and Y.Match.hits(q.board).is_empty(),"bounded cascades")
   for t in 36:Y.tick("sorter",q,.1)
  Y.turn("sorter",q,32)
  check(q.done and q.moves>=2 and q.points>0,"all four quotas within guaranteed par")
  var saw=Y.create("saw",n)
  var used=[]
  for k in 6:
   if k in used:continue
   Y.turn("saw",saw,int(used.size()/2))
   Y.turn("saw",saw,k+3);Y.turn("saw",saw,9)
   check(saw.lengths[saw.log]==12,"undo")
   Y.turn("saw",saw,k+3)
   used.append(k)
   for j in 6:
    if j not in used and saw.deck[k]+saw.deck[j]==12:
     Y.turn("saw",saw,j+3);used.append(j);break
  check(saw.done and saw.lengths==[0,0,0],"packable lumber")
  var trains=Y.create("dispatch",n)
  var before=trains.queues.duplicate(true)
  Y.turn("dispatch",trains,2)
  check(not trains.loop_free and trains.history[0]==before[0][1][0] and trains.queues[0][0]==before[0][0],"loop releases second train, holding first")
  Y.turn("dispatch",trains,4)
  check(trains.queues==before and trains.loop_free and trains.minute==0 and trains.lateness==0,"undo loop")
  for command in trains.proof:
   var expected=Y.Rail.forecast(trains,command).end
   Y.turn("dispatch",trains,command)
   check(trains.minute==expected,"forecast respected")
  check(not trains.done and trains.history.size()==8 and trains.minute==trains.par and trains.errors==0,"achievable perfect schedule all eight trains")
  Y.turn("dispatch",trains,6)
  check(trains.done,"confirm shift after reviewing grade")
 print("Yard ",checks," checks, ",errors," failures")
 quit(1 if errors else 0)
