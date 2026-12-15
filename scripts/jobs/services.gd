extends RefCounted
## Four independently playable shifts. No scene/sound object is stored in a save.
const LIGHT:=Color("f3ebd0")
const DIM:=Color("a7c7c2")
const MINT:=Color("81edbb")
const AMBER:=Color("ffd083")
const RED:=Color("ff9883")
const FarmShift=preload("res://scripts/jobs/farm_shift.gd")
const DEVICES:=["Касса","Насос","Холодильник","Вентиляция","Вывеска","Терминал"]
const LINES:=["А","Б","В"]
const STEP_DIR:=[Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]
const CALLS:=["длинный · короткий · длинный","короткий · короткий · длинный","длинный · длинный · короткий","короткий · длинный · короткий","короткий · длинный · длинный"]
const PULSE:=[[2,1,2],[1,1,2],[2,2,1],[1,2,1],[1,2,2]]
const STATIONS:=5
const JOB_IDS:=["farmer","plumber","radio","electrician"]

static func create(id:String,n:int)->Dictionary:
 if id=="farmer":return FarmShift.create(n)
 var serial:=clampi(n,0,9999)
 var rng:=RandomNumberGenerator.new()
 rng.seed=(serial+657)*100173+JOB_IDS.find(id)*893
 var s:Dictionary={"done":false,"errors":0,"note":"","n":serial}
 match id:
  "plumber":_pipe_create(s,rng)
  "radio":_radio_create(s,rng)
  "electrician":_power_create(s,rng)
  _:
   s.done=true
   s.note="Неизвестный вид смены."
 return s

static func turn(id:String,s:Dictionary,index:int)->void:
 if bool(s.get("done",true)) or index<0:return
 match id:
  "farmer":FarmShift.turn(s,index)
  "plumber":_pipe_turn(s,index)
  "radio":_radio_turn(s,index)
  "electrician":_power_turn(s,index)

static func draw(id:String,s:Dictionary,ui)->void:
 match id:
  "farmer":FarmShift.draw(s,ui)
  "plumber":_pipe_draw(s,ui)
  "radio":_radio_draw(s,ui)
  "electrician":_power_draw(s,ui)

static func _bad(s:Dictionary,reason:String)->void:
 s.errors+=1
 s.note=reason+"  −$2"

static func _done(s:Dictionary,reason:String)->void:
 s.done=true
 s.note=reason

static func _b(ui,x:int,y:int,w:int,name:String,id:int,enabled:=true,h:=54)->void:
 ui.button(x,y,w,name,ui.board.action.bind(id),enabled,h)

static func _head(ui,kicker:String,title:String)->void:
 ui.word(24,84,906,34,kicker,16,AMBER)
 ui.word(24,116,906,44,title,25,LIGHT)

static func _permutation(n:int,rng:RandomNumberGenerator)->Array[int]:
 var a:Array[int]=[]
 for j in n:a.append(j)
 for i in range(n-1,0,-1):
  var j:=rng.randi_range(0,i)
  var swap:=a[i];a[i]=a[j];a[j]=swap
 return a

# Plumber: generated orthogonal route plus distractors. Water must find the outlet
# without reaching any open, non-reciprocating pipe exit.
static func _pipe_create(s:Dictionary,rng:RandomNumberGenerator)->void:
 s.source=4*rng.randi_range(0,3)
 s.sink=4*rng.randi_range(0,3)+3
 var path:Array[int]=[s.source]
 var ok:=_pipe_path(s.source,s.sink,path,rng)
 if not ok:
  # Defensive fallback (the grid always has an ordinary path).
  path=[s.source,s.source+1,s.source+2,s.source+3]
  s.sink=path.back()
 var masks:Array[int]=[]
 var angles:Array[int]=[]
 for i in 16:
  masks.append(5 if rng.randi_range(0,1)==0 else 3)
  angles.append(rng.randi_range(0,3))
 var proof:Array[int]=[]
 proof.resize(16);proof.fill(-1)
 for i in path.size():
  var cell:=path[i]
  var a:=2 if i==0 else _pipe_direction(cell,path[i-1])
  var b:=0 if i==path.size()-1 else _pipe_direction(cell,path[i+1])
  var desired:=(1<<a)|(1<<b)
  masks[cell]=5 if (posmod(a-b,4)==2) else 3
  for angle in 4:
   if _rotate(masks[cell],angle)==desired:
    proof[cell]=angle
    break
 s.masks=masks;s.rot=angles;s.preview={};s.proof=proof
 if _pipe_trace(s).ok:s.rot[s.source]=(int(s.rot[s.source])+1)%4
 s.note="Поверни трубы. Слева подача, справа слив. Открой воду для проверки без утечек."

static func _pipe_direction(a:int,b:int)->int:
 return [1,4,-1,-4].find(b-a)

static func _pipe_next(i:int,d:int)->int:
 var p:Vector2i=Vector2i(i%4,int(float(i)/4.0))+STEP_DIR[d]
 return p.y*4+p.x if p.x>=0 and p.x<4 and p.y>=0 and p.y<4 else -1

static func _pipe_path(i:int,goal:int,path:Array[int],rng:RandomNumberGenerator)->bool:
 if i==goal:return path.size()>=6
 if path.size()>=12:return false
 for d:int in _permutation(4,rng):
  var k:=_pipe_next(i,d)
  if k<0 or k in path:continue
  path.append(k)
  if _pipe_path(k,goal,path,rng):return true
  path.pop_back()
 return false

static func _rotate(mask:int,angle:int)->int:
 return ((mask<<angle)|(mask>>(4-angle)))&15

static func _pipe_trace(s:Dictionary)->Dictionary:
 var source:=int(s.source);var sink:=int(s.sink)
 var start_mask:=_rotate(int(s.masks[source]),int(s.rot[source]))
 if not (start_mask&4):return {"ok":false,"wet":[],"leaks":[source],"outlet":false}
 var wet:Array[int]=[source]
 var leaks:Array[int]=[]
 var outlet:=false
 var i:=0
 while i<wet.size():
  var cell:=wet[i];i+=1
  var mask:=_rotate(int(s.masks[cell]),int(s.rot[cell]))
  for d in 4:
   if not (mask&(1<<d)):continue
   if cell==source and d==2:continue
   if cell==sink and d==0:outlet=true;continue
   var next:=_pipe_next(cell,d)
   if next>=0 and (_rotate(int(s.masks[next]),int(s.rot[next]))&(1<<posmod(d+2,4))):
    if next not in wet:wet.append(next)
   elif cell not in leaks:leaks.append(cell)
 return {"ok":outlet and leaks.is_empty(),"wet":wet,"leaks":leaks,"outlet":outlet}

static func _pipe_turn(s:Dictionary,index:int)->void:
 if index<16:
  s.rot[index]=(int(s.rot[index])+1)%4
  if not s.preview.is_empty():s.preview=_pipe_trace(s)
  s.note="Секция %d повёрнута на четверть оборота."%(index+1)
 elif index==16:
  s.preview=_pipe_trace(s)
  if bool(s.preview.ok):_done(s,"Поток дошёл до слива. Под давлением утечек нет.")
  elif s.preview.wet.is_empty():_bad(s,"Вода не вошла в трассу. Совмести левый вход.")
  elif not s.preview.leaks.is_empty():_bad(s,"Утечка: оранжевая секция. Поверни её или соседнюю трубу.")
  else:_bad(s,"Вода не дошла до правого слива.")

static func _pipe_draw(s:Dictionary,ui)->void:
 _head(ui,"ВОДОПРОВОДНАЯ   /   РЕМОНТ 4 × 4","Соедини подачу и слив")
 var wet:Array=s.preview.get("wet",[])
 var leaks:Array=s.preview.get("leaks",[])
 for i in 16:
  var x:=109+i%4*72
  var y:=170+int(float(i)/4.0)*71
  _b(ui,x,y,66,"",i,not s.done,65)
  var mask:=_rotate(int(s.masks[i]),int(s.rot[i]))
  var ink:="ffc080" if i in leaks else ("73dce3" if i in wet else "9aaeb0")
  ui.tile(x+26,y+26,14,14,ink)
  if mask&1:ui.tile(x+32,y+26,30,14,ink)
  if mask&2:ui.tile(x+26,y+32,14,29,ink)
  if mask&4:ui.tile(x+4,y+26,29,14,ink)
  if mask&8:ui.tile(x+26,y+4,14,29,ink)
 var sy:=170+int(float(s.source)/4.0)*71
 var ey:=170+int(float(s.sink)/4.0)*71
 ui.word(24,sy,78,65,"ВХОД →",14,MINT)
 ui.word(396,ey,102,65,"→ СЛИВ",14,MINT)
 ui.tile(514,173,420,210,"183438")
 ui.word(532,188,380,54,"Порядок работ",21,AMBER)
 ui.word(532,252,380,95,"Коснись секции, чтобы повернуть её по часовой. Серые трубы сухие, голубые под давлением, оранжевые протекают.",18,DIM)
 ui.word(514,389,192,60,"Поток: "+("проверен" if s.preview.get("ok",false) else "ожидает"),16,MINT)
 _b(ui,711,396,223,"Открыть воду",16,not s.done)

# Radio model and its view live outside the shared job UI.
static func _radio_create(s:Dictionary,rng:RandomNumberGenerator)->void:
 preload("res://scripts/jobs/radio_model.gd").create(s,rng)

static func _radio_turn(s:Dictionary,index:int)->void:
 preload("res://scripts/jobs/radio_model.gd").turn(s,index)

static func _radio_tick(s:Dictionary,dt:float)->void:
 preload("res://scripts/jobs/radio_model.gd").tick(s,dt)

static func _radio_draw(s:Dictionary,ui)->void:
 var radio=preload("res://scripts/jobs/radio_model.gd")
 if not s.has("radio_format"):
  var rng:=RandomNumberGenerator.new()
  rng.seed=(int(s.n)+657)*100173+JOB_IDS.find("radio")*893
  _radio_create(s,rng)
 _head(ui,"СВЯЗЬ   /   "+str(radio.CONDITIONS[s.level]),"Заявка   ·   позывной "+radio.label(radio.CALLS[s.goal]))
 var scope=ui.get_meta("radio_scope") if ui.has_meta("radio_scope") else null
 if not is_instance_valid(scope) or not is_same(scope.state,s):
  if is_instance_valid(scope):scope.queue_free()
  scope=preload("res://scripts/jobs/radio_scope.gd").new()
  ui.add_child(scope);scope.setup(ui,s)
  ui.set_meta("radio_scope",scope)
 for i in 4:_b(ui,26+i*102,363,94,["◀◀   −6","◀   −1","+1   ▶","+6   ▶▶"][i],i,true,47)
 _b(ui,436,363,174,"Узкая полоса" if s.narrow else "Широкая полоса",4,true,47)
 _b(ui,618,363,151,"Звук выключен" if ui.board.game.sound.muted else "Эфир: слышно" if s.monitor else "Эфир: выкл.",10,true,47)
 scope.record_button=ui.button(777,363,155,"Прервать" if s.capture>=0 else "Запись",ui.board.action.bind(5),true,47)
 scope.decode_buttons.assign([
  ui.button(438,415,80,"•",ui.board.action.bind(6),s.tape>=0,46),
  ui.button(526,415,80,"—",ui.board.action.bind(7),s.tape>=0,46),
  ui.button(613,415,116,"Стереть",ui.board.action.bind(8),s.tape>=0,46),
  ui.button(736,415,195,"Подтвердить",ui.board.action.bind(9),s.tape>=0,46),
 ])
 ui.word(28,420,389,35,"Настройка → запись → 3 знака данных",16,DIM)

# Electrician: this is only an abstract routing board, not real wiring.
# Each virtual appliance has two permissible buses. All six must be powered.
static func _power_create(s:Dictionary,rng:RandomNumberGenerator)->void:
 var authored:=[0,0,1,1,2,2]
 var order:=_permutation(6,rng)
 s.assigned=[-1,-1,-1,-1,-1,-1];s.capacity=[0,0,0];s.watts=[];s.allowed=[];s.solution=[]
 s.tripped=[false,false,false];s.focus=0
 for i in 6:
  var bus:=int(authored[order[i]])
  var spare:=(bus+rng.randi_range(1,2))%3
  var amount:=rng.randi_range(2,7)
  s.solution.append(bus)
  s.watts.append(amount)
  s.allowed.append((1<<bus)|(1<<spare))
  s.capacity[bus]+=amount
 s.note="Выбери прибор и разрешённую линию. Не превышай лимиты трёх шин."

static func _loads(s:Dictionary)->Array[int]:
 var totals:Array[int]=[0,0,0]
 for i in 6:
  var bus:=int(s.assigned[i])
  if bus>=0 and bus<3:totals[bus]+=int(s.watts[i])
 return totals

static func _power_turn(s:Dictionary,index:int)->void:
 if index<6:
  s.focus=index
  s.note="Переключаешь: "+str(DEVICES[index])+"."
 elif index in range(6,9):
  var target:=index-6
  if not (int(s.allowed[s.focus])&(1<<target)):
   s.note="На этой линии нет подходящего разъёма."
   return
  s.assigned[s.focus]=target
  s.note="Прибор перенесён на линию "+str(LINES[target])+"."
 elif index==9:
  s.assigned[s.focus]=-1
  s.note="Прибор отсоединён. Можно выбрать другую линию."
 elif index==10:
  var loads:=_loads(s)
  var overload:=false
  for i in 3:
   s.tripped[i]=loads[i]>int(s.capacity[i])
   overload=overload or bool(s.tripped[i])
  if overload:_bad(s,"Защита отключила перегрузку. Перенеси часть приборов.")
  elif -1 in s.assigned:_bad(s,"Не все приборы подключены. Доведи каждый до шины.")
  else:_done(s,"Все приборы работают, ни одна линия не перегружена.")

static func _power_draw(s:Dictionary,ui)->void:
 _head(ui,"ПУЛЬТ ЭНЕРГИИ   /   СХЕМА ПИТАНИЯ","Распредели нагрузку")
 var loads:=_loads(s)
 for j in 3:
  var x:=24+j*307
  var overloaded:bool=loads[j]>int(s.capacity[j])
  var accent:="fd947d" if overloaded else "75d9ab"
  ui.tile(x,172,294,82,"553932" if overloaded else "22443f")
  ui.tile(x,172,294,4,accent)
  ui.word(x+10,178,273,38,"Линия %s   %d / %d ед."%[LINES[j],loads[j],s.capacity[j]],19,RED if overloaded else MINT)
  ui.tile(x+11,228,270,5,"667775")
  ui.tile(x+11,228,roundi(270.*clampf(float(loads[j])/float(s.capacity[j]),0.,1.)),5,accent)
  if bool(s.tripped[j]):ui.word(x+174,208,109,20,"ОТКЛЮЧЕНА",13,RED)
 for i in 6:
  var x:=24+(i%3)*307;var y:=261+int(float(i)/3.0)*64
  var choice:=int(s.assigned[i])
  var bus:=str(LINES[choice]) if choice>=0 else "не подключён"
  var allowed:=""
  for j in 3:
   if int(s.allowed[i])&(1<<j):allowed+=LINES[j]
  _b(ui,x,y,294,("› " if i==int(s.focus) else "")+"%s · %d · %s  [%s]"%[DEVICES[i],s.watts[i],bus,allowed],i,not s.done)
 for j in 3:_b(ui,24+j*143,396,134,"На линию "+str(LINES[j]),6+j,not s.done and bool(int(s.allowed[s.focus])&(1<<j)))
 _b(ui,460,396,147,"Отсоединить",9,not s.done and int(s.assigned[s.focus])>=0)
 _b(ui,632,396,302,"Проверить сеть",10,not s.done)
