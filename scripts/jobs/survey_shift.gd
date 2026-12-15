extends RefCounted
## A short signal survey. Geology and receiver positions change with the
## plot; sampling is discrete, deterministic and independent of frame time.
const W=6
const H=5
const N=W*H
const STATIONS=5
const PRIMARY=35
const COARSE=36
const PEG=37
const REPLACE=38
const BATTERY=5
const BAND=8
const TERRAIN=["Сухо","Камень","Руда"]
const TINT=["2e4740","464e58","69563b"]
const BIAS=[0,2,-2]
const MARKS=["А","Б","В","Г","Д"]
const GOLD=Color("f1c478")
const PAPER=Color("faefd0")
const JADE=Color("81debb")
const MUTE=Color("b1c2b9")
const START="Выбери станцию. Точный отсчёт стоит 2 ед., диапазон — 1. Сделай замеры из разных точек."

static func distance(a:int,b:int)->int:
 return absi(a%W-b%W)+absi(int(a/W)-int(b/W))

static func echo(s:Dictionary,probe:int,cell:int)->int:
 return maxi(0,2*distance(s.beacons[probe],cell)+BIAS[s.soil[cell]])

static func bucket(e:int)->int:return e-e%BAND

static func predict(s:Dictionary,log_row:Array,cell:int)->bool:
 var value=echo(s,log_row[0],cell)
 return (value if log_row[1]==2 else bucket(value))==log_row[2]

static func candidates(s:Dictionary)->Array:
 var result=[]
 for i in N:
  if i in s.beacons or i in s.history:continue
  if s.samples.all(func(row):return predict(s,row,i)):result.append(i)
 return result

static func _reading(s:Dictionary,probe:int,cost:int)->Array:
 var signal_value=echo(s,probe,s.target)
 return [probe,cost,signal_value if cost==2 else bucket(signal_value)]

static func _unique(s:Dictionary,rows:Array)->bool:
 for i in N:
  if i==s.target or i in s.beacons:continue
  if rows.all(func(row):return predict(s,row,i)):return false
 return true

static func proof(s:Dictionary)->Array:
 # Offline check: two independent true readings must distinguish the point.
 # The proof is not displayed by the board or needed to play.
 for a in STATIONS:
  for b in range(a+1,STATIONS):
   if _unique(s,[_reading(s,a,2),_reading(s,b,2)]):return [a,b]
 return []

static func create(s:Dictionary)->void:
 var rng=RandomNumberGenerator.new()
 rng.seed=s.n*50101+19087
 s.merge({"survey_format":2,"soil":[],"beacons":[],"target":-1,"samples":[],
  "energy":BATTERY,"station":0,"selected":-1,"history":[],"packs":0,"note":START},true)
 # Include a receiver in each quadrant plus one inside. Their exact positions
 # vary, so a habitual pair of receivers won't always be a good pair.
 for attempt in 8:
  s.beacons=[rng.randi_range(0,2),rng.randi_range(3,5),24+rng.randi_range(0,2),24+rng.randi_range(3,5),rng.randi_range(8,21)]
  s.soil=[]
  for i in N:s.soil.append(rng.randi_range(0,2))
  var start=rng.randi_range(0,N-1)
  for j in N:
   var target=(start+j)%N
   if target in s.beacons:continue
   s.target=target
   var ambiguous=true
   for k in STATIONS:
    if _unique(s,[_reading(s,k,2)]):ambiguous=false;break
   if ambiguous and not proof(s).is_empty():return
 # Guaranteed exact-pair fixture, used only if all authored attempts fail.
 s.beacons=[0,5,24,29,14];s.soil.fill(0);s.target=7

static func count_stations(s:Dictionary)->int:
 var used=[]
 for row in s.samples:
  if row[0] not in used:used.append(row[0])
 return used.size()

static func has_sample(s:Dictionary,at:int,cost:int)->bool:
 for row in s.samples:
  if row[0]==at and row[1]>=cost:return true
 return false

static func can_measure(s:Dictionary,cost:int)->bool:
 # Widening a known precise result has no information; don't charge for it.
 return s.energy>=cost and not has_sample(s,s.station,cost)

static func turn(s:Dictionary,i:int)->void:
 if i<0 or s.done:return
 if i<N:
  if i not in s.beacons and i not in s.history:s.selected=i
  return
 if i in range(N,N+STATIONS):
  s.station=i-N;return
 if i==PRIMARY or i==COARSE:
  var cost=2 if i==PRIMARY else 1
  if not can_measure(s,cost):
   s.note="Мало заряда или отсчёт уже есть. Сменить станцию или заменить батарею."
   return
  var row=_reading(s,s.station,cost)
  s.samples.append(row);s.energy-=cost
  s.note="Замер %s принят. Возможных клеток: %d. "%[MARKS[s.station],candidates(s).size()]
  if s.energy==0:s.note+="Проверь карту. Батарею можно заменить."
  elif count_stations(s)<2:s.note+="Теперь выбери другую станцию."
  return
 if i==REPLACE:
  if s.samples.is_empty():return
  s.packs+=1;s.errors+=1;s.samples=[];s.energy=BATTERY
  s.note="Новая батарея. Память прибора сброшена, колышки остались. −$2."
 elif i==PEG and s.selected>=0 and s.selected not in s.history and count_stations(s)>=2:
  if s.selected==s.target:s.done=true;s.note="Межевой знак найден."
  else:
   s.errors+=1;s.history.append(s.selected)
   s.note="Промах. Клетка исключена, замеры остались. −$2."

static func value_text(v:int,mode:int)->String:
 return str(v) if mode==2 else "%d–%d"%[v,v+BAND-1]

static func draw(s:Dictionary,ui)->void:
 ui.word(25,77,554,28,"Съёмка участка  ·  6 × 5  ·  возможных клеток: %d"%candidates(s).size(),18,JADE)
 for i in N:
  var x=24+(i%W)*92
  var y=109+int(i/W)*65
  var probe=s.beacons.find(i)
  if probe>=0:
   ui.tile(x,y,87,59,"376966" if probe==s.station else "284c51")
   ui.word(x+11,y+2,74,55,MARKS[probe],24,GOLD)
   continue
  var text="×" if i in s.history else "%d:%d"%[i%W+1,int(i/W)+1]
  var b=ui.button(x,y,87,text,ui.board.action.bind(i),i not in s.history,59)
  var tint=Color(TINT[s.soil[i]])
  b.add_theme_stylebox_override("normal",ui.board.game.view.hud.chrome(tint,GOLD if i==s.selected else tint.lightened(.20),7))
  ui.word(x+5,y+36,80,22,TERRAIN[s.soil[i]],12,MUTE)
 ui.word(24,438,560,26,"Сигнал: шаги ×2; сухо +0, камень +2, руда −2. Без диагоналей.",15,MUTE)
 for i in STATIONS:
  ui.button(603+i*66,89,61,("› " if i==s.station else "")+MARKS[i],ui.board.action.bind(N+i))
 ui.word(604,142,324,33,"Батарея  %d / %d  ·  станции  %d / 2"%[s.energy,BATTERY,count_stations(s)],17,JADE)
 ui.button(603,179,156,"Точно  −2",ui.board.action.bind(PRIMARY),can_measure(s,2))
 ui.button(766,179,164,"Диапазон  −1",ui.board.action.bind(COARSE),can_measure(s,1))
 ui.word(604,234,322,24,"Отсчёт   /   прогноз для выбранной клетки",14,MUTE)
 for j in s.samples.size():
  var row=s.samples[j]
  var forecast="" if s.selected<0 else "    /    "+str(echo(s,row[0],s.selected))
  var tint=GOLD if s.selected>=0 and not predict(s,row,s.selected) else PAPER
  ui.word(606,260+j*21,317,22,MARKS[row[0]]+"    "+value_text(row[2],row[1])+forecast,15,tint)
 ui.button(603,378,327,"Забить колышек",ui.board.action.bind(PEG),s.selected>=0 and count_stations(s)>=2 and s.selected not in s.history)
 ui.button(603,435,327,"Новая батарея  ·  −$2",ui.board.action.bind(REPLACE),not s.samples.is_empty())

static func _int(v:Variant,lo:int,hi:int)->bool:return v is int and v>=lo and v<=hi

static func valid(s:Dictionary)->bool:
 if not _int(s.get("survey_format"),2,2) or not _int(s.get("packs"),0,s.errors):return false
 var fresh={"n":s.n}
 create(fresh)
 for field in ["soil","beacons"]:
  if not s.get(field) is Array or s[field]!=fresh[field]:return false
 if not _int(s.get("target"),0,N-1) or s.target!=fresh.target:return false
 if not _int(s.get("station"),0,STATIONS-1) or not _int(s.get("selected"),-1,N-1) or s.selected in s.beacons:return false
 if not s.get("history") is Array or s.history.size()>=N-STATIONS or s.errors!=s.history.size()+s.packs:return false
 var excluded=[]
 for cell in s.history:
  if not _int(cell,0,N-1) or cell in s.beacons or cell in excluded or cell==s.target:return false
  excluded.append(cell)
 if not s.get("samples") is Array or s.samples.size()>BATTERY or not _int(s.get("energy"),0,BATTERY):return false
 var paid=0
 var modes=[0,0,0,0,0]
 for row in s.samples:
  if not row is Array or row.size()!=3 or not _int(row[0],0,STATIONS-1) or not _int(row[1],1,2) or not _int(row[2],0,22):return false
  if row[1]<=modes[row[0]] or row!=_reading(s,row[0],row[1]):return false
  modes[row[0]]=row[1];paid+=row[1]
 return s.energy==BATTERY-paid
