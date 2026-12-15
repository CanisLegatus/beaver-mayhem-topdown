extends RefCounted
## Two FIFO approaches, one reversible track and a single passing loop.
## A queue row is [train number, crossing time, deadline, ready time].
const GOLD=Color("f7c37a")
const PAPER=Color("faf3d8")
const JADE=Color("91e7bf")
const RED=Color("ff906d")
const INTRO="Веди готовые составы подряд или смени направление за 1 мин. Один раз можно поставить первый поезд на разъезд и выпустить второй."
const STATE=["queues","minute","side","lateness","history","errors","loop_free","streak","best","movement","late_count"]

static func _end(now:int,old:int,side:int,train:Array,loop:bool)->int:
 return maxi(now+int(old!=-1 and old!=side)+int(loop),train[3])+train[1]

# Explore every permissible interleave of the two queues, including the
# one-time adjacent bypass. Eight trains give a small, bounded search.
static func _explore(lines:Array,now:int,old:int,loop_free:bool,late:int,path:Array,best:Dictionary)->void:
 if late>best.late or late==best.late and now>=best.finish:return
 if lines[0].is_empty() and lines[1].is_empty():
  best.late=late;best.finish=now;best.plan=path.duplicate()
  return
 for side in 2:
  var line:Array=lines[side]
  for at in mini(2 if loop_free else 1,line.size()):
   var train:Array=line.pop_at(at)
   var end:=_end(now,old,side,train,at==1)
   path.append(side+at*2)
   _explore(lines,end,side,loop_free and at==0,late+maxi(0,end-train[2]),path,best)
   path.pop_back()
   line.insert(at,train)

static func solve(s:Dictionary)->Dictionary:
 var result={"late":9999,"finish":9999,"plan":[]}
 _explore(s.queues.duplicate(true),s.minute,s.side,s.loop_free,s.lateness,[],result)
 return result

static func create(seed_value:int)->Dictionary:
 var rng:=RandomNumberGenerator.new()
 rng.seed=seed_value
 var s:={"n":seed_value,"yard_revision":2,"done":false,"errors":0,"note":INTRO,"queues":[[],[]],"minute":0,"side":-1,"lateness":0,"late_count":0,"history":[],"loop_free":true,"streak":0,"best":0,"undo":[],"movement":[],"helped":false}
 for side in 2:
  for i in 4:
   var release:=0 if i==0 else i*3+rng.randi_range(-1,2)
   s.queues[side].append([102+side+i*2,rng.randi_range(1,4),0,release])
 # Create deadlines from a possible trace, NEVER independent random numbers.
 # The proof planner can improve the trace, but never scores a mandatory miss.
 var plan:Array=[0,0,0,0,1,1,1,1]
 for i in range(7,0,-1):
  var j:=rng.randi_range(0,i)
  var old=plan[i];plan[i]=plan[j];plan[j]=old
 var clock:=0
 var previous:=-1
 var queue:Array=[s.queues[0].duplicate(),s.queues[1].duplicate()]
 var use_loop:=rng.randf()<.44
 for step in plan.size():
  var side:int=plan[step]
  var bypass:bool=use_loop and queue[side].size()>=2 and step>=2
  if bypass:use_loop=false
  var train:Array=queue[side].pop_at(1 if bypass else 0)
  clock=_end(clock,previous,side,train,bypass)
  train[2]=clock+rng.randi_range(1,3)
  previous=side
 var optimal:=solve(s)
 s.par=optimal.finish;s.proof=optimal.plan
 return s

static func forecast(s:Dictionary,command:int)->Dictionary:
 if command<0 or command>3:return {}
 var side:=command%2
 var loop:=command>=2
 if loop and not s.loop_free:return {}
 if s.queues[side].size()<=int(loop):return {}
 var t:Array=s.queues[side][int(loop)]
 var output:=_end(s.minute,s.side,side,t,loop)
 var ready:int=s.minute+int(s.side!=-1 and s.side!=side)+int(loop)
 return {"train":t,"end":output,"wait":maxi(0,t[3]-ready),"late":maxi(0,output-t[2]),"reverse":s.side not in [-1,side]}

static func rank(s:Dictionary)->String:
 if s.lateness>0:return "Опозданий: %d • +%d мин"%[s.late_count,s.lateness]
 if s.minute==s.par and not s.helped:return "Мастер • лучший график"
 if s.minute<=s.par+2:return "Старший диспетчер"
 return "Без опозданий"

static func turn(s:Dictionary,i:int)->void:
 if s.done or i<0:return
 if i==4 and not s.undo.is_empty():
  s.merge(s.undo.pop_back(),true)
  s.note="Отменено. Проверь оранжевые сроки и сравни время прибытия."
  s.movement=[]
  return
 if s.history.size()==8:
  if i==6:s.done=true
  return
 if i==5:
  var advice:=solve(s)
  var move:int=advice.plan[0]
  s.helped=true
  s.note="Лучшее продолжение: %s №%d. Итог: %d мин, опоздание +%d мин."%["разъезд и выпуск" if move>=2 else "выпуск",forecast(s,move).train[0],advice.finish,advice.late]
  return
 var next:=forecast(s,i)
 if next.is_empty():return
 var before:={}
 for field in STATE:before[field]=s[field]
 s.undo.append(before.duplicate(true))
 var side:=i%2
 var t:Array=s.queues[side].pop_at(int(i>=2))
 if i>=2:s.loop_free=false
 s.minute=next.end;s.side=side;s.lateness+=next.late
 s.late_count+=int(next.late>0)
 s.errors+=mini(4,next.late)
 s.history.append(t[0])
 s.streak=s.streak+1 if next.late==0 else 0
 s.best=maxi(s.best,s.streak)
 s.movement=[side,t[1],t[0]]
 var why:=("Разъезд +1. " if i>=2 else "")+("Реверс +1. " if next.reverse else "")+("Ожидание +%d. "%next.wait if next.wait>0 else "")
 s.note=why+"№%d прибыл в %d. "%[t[0],s.minute]+("Опоздание +%d. Можно отменить."%next.late if next.late>0 else "В срок • серия %d."%s.streak)
 if s.history.size()==8:s.note=rank(s)+" • лучшая серия %d / 8. Сдай смену или откати последний выпуск."%s.best

static func _train(ui,x:float,y:float,length:int,side:int,tint:String)->void:
 var dir:=1 if side==0 else -1
 ui.tile(x,y,18,14,tint);ui.tile(x+4,y-4,9,7,tint);ui.tile(x+7,y-2,4,4,"f5deb1")
 for j in length:
  var p:=x-dir*(j+1)*19
  ui.tile(p,y+3,17,11,tint);ui.tile(p+2,y+5,13,2,"203a3f")
 for j in length+1:
  var p:=x-dir*j*19
  ui.tile(p+2,y+14,4,4,"c6d6c9");ui.tile(p+12,y+14,4,4,"c6d6c9")

static func _preview(row:Dictionary)->String:
 if row.is_empty():return "Очередь пуста"
 var prefix:="Реверс +1   " if row.reverse else ""
 if row.wait>0:prefix+="Ждать %d   "%row.wait
 return prefix+"№%d → %d мин"%[row.train[0],row.end]+("  (+%d)"%row.late if row.late else "")

static func draw(s:Dictionary,ui)->void:
 ui.word(24,79,895,29,"Часы  %02d    /    цель  %02d мин           Ушло  %d / 8          Опоздания  +%d мин          Серия  %d"%[s.minute,s.par,s.history.size(),s.lateness,s.streak],18,GOLD)
 ui.tile(24,110,912,44,"132c32")
 for i in 29:ui.tile(151+23*i,124,5,21,"496d70")
 for y in [126,141]:ui.tile(147,y,655,2,"b7c8b7")
 ui.word(36,113,102,35,"ВОСТОК",16,JADE)
 ui.word(825,113,105,35,"ЗАПАД",16,GOLD)
 if not s.movement.is_empty():
  var from:=245. if s.side==0 else 698.
  var to:=698. if s.side==0 else 245.
  var begin:int=ui.content.get_child_count()
  _train(ui,from,119,s.movement[1],s.side,"eeb564" if s.side else "70cfa8")
  var tween:Tween=ui.content.create_tween().set_parallel(true)
  for index in range(begin,ui.content.get_child_count()):
   var node:Control=ui.content.get_child(index)
   tween.tween_property(node,"position:x",node.position.x+to-from,.45+.05*s.movement[1]).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 else:
  if not s.queues[0].is_empty():_train(ui,225,120,s.queues[0][0][1],0,"70cfa8")
  if not s.queues[1].is_empty():_train(ui,718,120,s.queues[1][0][1],1,"eeb564")
 if s.history.size()==8:
  ui.word(44,191,858,53,rank(s),29,JADE)
  ui.word(44,246,858,37,"Порядок: "+" · ".join(s.history.map(func(v):return str(v))),19,PAPER)
  ui.button(24,356,312,"Вернуть поезд",ui.board.action.bind(4),true,67)
  ui.button(360,356,563,"Сдать смену",ui.board.action.bind(6),true,67)
  return
 for side in 2:
  var x:=24+side*460
  ui.tile(x,160,452,169,"1b363a")
  ui.word(x+11,160,188,29,"ВОСТОК → ЗАПАД" if side==0 else "ЗАПАД → ВОСТОК",15,JADE if side==0 else GOLD)
  ui.word(x+206,160,66,29,"Готов",15,PAPER)
  ui.word(x+287,160,63,29,"Путь",15,PAPER)
  ui.word(x+377,160,65,29,"Срок",15,GOLD)
  for j in s.queues[side].size():
   var train:Array=s.queues[side][j]
   var y:int=191+33*j
   var ready:bool=train[3]<=s.minute
   var tint:=GOLD if j==0 else PAPER
   ui.word(x+12,y,80,31,"№%d"%train[0],17,tint)
   _train(ui,x+(158 if side==0 else 88),y+8,train[1],side,"79d9be" if ready else "647574")
   ui.word(x+206,y,66,31,"да" if ready else "%02d"%train[3],16,JADE if ready else PAPER)
   ui.word(x+287,y,63,31,"%d мин"%train[1],16,PAPER)
   ui.word(x+377,y,65,31,"%02d"%train[2],17,RED if train[2]-s.minute<=train[1]+1 else PAPER)
  var f:=forecast(s,side)
  var b:Button=ui.button(x,335,452,_preview(f),ui.board.action.bind(side),not f.is_empty(),54)
  if f.get("late",0)>0:b.add_theme_color_override("font_color",RED)
  if s.loop_free and s.queues[side].size()>1:
   var pass_train:=forecast(s,side+2)
   ui.button(x,396,239,"Разъезд №%d → %d"%[pass_train.train[0],pass_train.end],ui.board.action.bind(side+2),true,55)
  else:ui.word(x,397,236,49,"Разъезд занят" if not s.loop_free else "Некого обгонять",16,GOLD)
  ui.button(x+248,396,204,"Подсказка" if side==0 else "Отменить ход",ui.board.action.bind(5 if side==0 else 4),side==0 or not s.undo.is_empty(),55)
