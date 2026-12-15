extends SceneTree
# Independent schedule enumeration and deterministic gravity replay.
const Y=preload("res://scripts/jobs/yard.gd")
var checks:=0
var failures:=0
var plans:=[]
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  failures+=1
  if failures<5:printerr("FAIL: ",msg)

func _traces()->void:
 # 70 masks x (unchanged FIFO or any one of 6 adjacent bypasses).
 for mask in 256:
  var order:=[]
  for i in 8:order.append((mask>>i)&1)
  if order.count(1)!=4:continue
  for bypass in range(-1,6):
   var schedule:=[]
   var cursor:=[0,0]
   for side in order:
    var k:int=cursor[side]
    cursor[side]+=1
    var shunt:=false
    if bypass>=0 and int(bypass/3)==side:
     if k==bypass%3:k+=1;shunt=true
     elif k==bypass%3+1:k-=1
    schedule.append([side,k,int(shunt)])
   plans.append(schedule)

func _best(queues:Array)->int:
 var shortest:=9999
 for plan in plans:
  var now:=0
  var direction:=-1
  for rule in plan:
   var train:Array=queues[rule[0]][rule[1]]
   if direction!=-1 and direction!=rule[0]:now+=1
   now+=rule[2]
   now=maxi(now,train[3])+train[1]
   if now>train[2]:now=9999;break
   direction=rule[0]
  shortest=mini(shortest,now)
 return shortest

func _initialize()->void:
 _traces()
 check(plans.size()==490,"complete schedule search")
 var shunts:=0
 var delayed:=0
 var cascades:=0
 var repaired:=0
 var budget:=[]
 var par:=[]
 var empty_quota:=0
 for n in 250:
  var seed_value:=(n*7919)%10000
  var start:=Time.get_ticks_usec()
  var trains=Y.create("dispatch",seed_value)
  budget.append(Time.get_ticks_usec()-start)
  check(_best(trains.queues)==trains.par and trains.par<9999,"exact best conflict-free timetable")
  if 2 in trains.proof or 3 in trains.proof:shunts+=1
  for i in 8:Y.turn("dispatch",trains,0 if i<4 else 1)
  if trains.lateness>0:delayed+=1
  Y.turn("dispatch",trains,4)
  Y.turn("dispatch",trains,5)
  check(trains.history.size()==7 and trains.helped,"advice and recovery after a mistake")
  var q=Y.create("sorter",seed_value)
  if n==0:print("Audited fallback ",q.initial," par ",q.par)
  par.append(q.par)
  if q.quota.min()<=0:empty_quota+=1
  var board=q.board.duplicate()
  check(not Y.Match.legal(board,5,6) and not Y.Match.legal(board,7,14),"no row wrap or diagonal move")
  for i in 5:
   if not Y.Match.legal(q.board,i,i+1):
    Y.turn("sorter",q,i);Y.turn("sorter",q,i+1)
    check(q.moves==q.limit and q.board==board and q.fx.size()==1,"invalid exchange is rolled back without a debit")
    for step in 3:Y.tick("sorter",q,.1)
    break
  for i in 14:
   if Y.Match.complete(q):break
   var move=Y.Match.hint(q)
   Y.turn("sorter",q,move[0]);Y.turn("sorter",q,move[1])
   check(q.fx.size()>=2 and q.fx.size()<=9,"bounded physical cascade")
   if q.fx.size()>2:cascades+=1
   for wave in q.fx:
    if wave.phase!="drop":continue
    for x in 6:
     var column:=[]
     for y in 5:
      var j:int=x+y*6
      if j not in wave.burst:column.append(wave.before[j])
     var end:=[]
     for y in range(5-column.size(),5):end.append(wave.after[x+y*6])
     check(column==end,"gravity conserves surviving parcels in order")
   var saved=bytes_to_var(var_to_bytes(q))
   for tick in 32:
    Y.tick("sorter",q,.1);Y.tick("sorter",saved,.1)
   check(saved==q and q.fx.is_empty(),"save/load mid-cascade is deterministic")
  check(Y.Match.complete(q) and q.moves>=2 and q.quota.min()>0,"all addresses attainable with margin")
  repaired+=q.mixes
 budget.sort()
 print("Train proofs ",plans.size()*250,"; fastest routes using bypass ",shunts,"; all-one-side late ",delayed,"; create p95/us ",budget[237]," max/us ",budget.back())
 print("Cascade moves ",cascades,"; automatic board recovery ",repaired,"; par range ",par.min(),"…",par.max(),"; zero quota ",empty_quota)
 check(shunts>0 and delayed>0 and cascades>0,"strategic diversity")
 print("Yard proof ",checks," checks, ",failures," failures")
 quit(1 if failures>0 else 0)
