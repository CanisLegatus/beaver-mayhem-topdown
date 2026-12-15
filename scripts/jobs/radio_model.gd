extends RefCounted
## Invented frequency scale and pulse codes, not a radio communications stack.
const CALLS:=[[1,0,1],[0,0,1],[1,1,0],[0,1,0],[0,1,1]]
const CONDITIONS:=["Чистый эфир","Замирания","Грозовой фронт"]
const CELL:=.56
const GROUP_GAP:=.40
const LEAD:=.20
const LENGTH:=LEAD+6.*CELL+GROUP_GAP+.1
const TUNE_MAX:=56
const LOCK:=.66

static func create(s:Dictionary,rng:RandomNumberGenerator)->void:
 var level:=posmod(int(s.n),3)
 var total:=3+level
 var order:=[0,1,2,3,4]
 for j in range(4,0,-1):
  var other:=rng.randi_range(0,j)
  var swap:int=order[j];order[j]=order[other];order[other]=swap
 var carriers:Array[Dictionary]=[]
 for j in total:
  var center:=6.+float(j)*float(44)/(total-1)+rng.randf_range(-1.85,1.85)
  carriers.append({"hz":center,"gain":rng.randf_range(.68,.94),"code":order[j],   "data":[rng.randi_range(0,1),rng.randi_range(0,1),rng.randi_range(0,1)],"phase":rng.randf_range(0.,TAU)})
 var expected:=rng.randi_range(0,total-1)
 s.merge({"radio_format":1,"level":level,"carriers":carriers,"goal":order[expected],  "dial":3,"narrow":false,"monitor":true,"clock":0.0,"capture":-1,"tape":-1,"record":0.0,"noise_loss":0.0,"entry":[],  "note":"На широкой полосе найди горб, подстройся до захвата. Запиши пакет, сверь три импульса позывного и введи следующие три."},true)

static func center(row:Dictionary,clock:float,level:int)->float:
 return float(row.hz)+sin(clock*.37+float(row.phase))*[.17,.57,.99][level]

static func field_strength(row:Dictionary,dial:float,clock:float,level:int,narrow:bool)->float:
 var distance:=absf(dial-center(row,clock,level))
 var spread:=2.0 if narrow else 4.1
 var fade:float=1.-(.10+.11*level)*(.5+.5*sin(clock*(1.71+level*.33)+float(row.phase)))
 return float(row.gain)*fade*exp(-pow(distance/spread,1.65))

static func sense(s:Dictionary)->Dictionary:
 var nearest:=-1
 var strongest:=0.
 var other:=0.
 var loud:=0.
 var align:=0.
 var i:=0
 var clk:float=s.clock
 for row:Dictionary in s.carriers:
  var gain:=field_strength(row,float(s.dial),clk,s.level,s.narrow)
  loud+=gain
  if gain>strongest:
   other=strongest
   strongest=gain;nearest=i
   align=absf(float(s.dial)-center(row,clk,s.level))
  else:other=maxf(other,gain)
  i+=1
 var pulsing:=.5+.5*sin(clk*1.83)
 var noise:float=(.12+.09*s.level+.08*pulsing+.35*other)*(.47 if s.narrow else 1.0)
 var quality:=clampf(1.-noise/maxf(.16,strongest)-.10*align,0.,1.)
 return {"id":nearest,"amp":minf(1.,loud),"strength":strongest,"noise":noise,"quality":quality,"align":align}

static func _can_record(s:Dictionary,q:Dictionary)->bool:
 # Broad band is fine when the air is quiet. In the storm it still tells the
 # operator where to start, but the selective filter is needed to recover bits.
 return q.id>=0 and q.strength>.31 and q.align<=1.55 and q.quality>=LOCK and (s.level<2 or s.narrow)

static func tick(s:Dictionary,dt:float)->void:
 if not s.has("radio_format") or s.done:return
 dt=clampf(dt,0.,.10);s.clock+=dt
 if s.capture<0:return
 var observed:=sense(s)
 if observed.id!=s.capture or observed.align>1.85 or observed.quality<.53:
  s.noise_loss+=dt
  if s.noise_loss>.58:
   s.capture=-1
   s.note="Пакет распался на шум. Вернись к пику, включи узкую полосу и попробуй снова. Старую запись не стираю."
  return
 s.noise_loss=maxf(0.,s.noise_loss-dt*.42)
 s.record+=dt
 if s.record<LENGTH:return
 s.tape=s.capture;s.capture=-1;s.entry=[]
 s.note="Запись сохранена. Верхний ряд — позывной. В нижнем ряду считай длины импульсов и введи три знака."

static func turn(s:Dictionary,id:int)->void:
 if id in [0,1,2,3,4]:
  if s.capture>=0:s.note="Сейчас принимаю пакет. Дождись конца или сбрось приём кнопкой «Запись».";return
  if id==4:s.narrow=not s.narrow
  else:s.dial=clampi(int(s.dial)+[-6,-1,1,6][id],0,TUNE_MAX)
  return
 if id==5:
  if s.capture>=0:s.capture=-1;s.note="Приём остановлен. Старая кассета остаётся.";return
  var q:=sense(s)
  if not _can_record(s,q):
   s.note="Не держится несущая. Ищи максимум, центрируй мелкими шагами. Узкая полоса отсечёт грозу."
   return
  s.capture=q.id;s.record=0.;s.noise_loss=0.
  s.note="Пишу пакет: сначала позывной, потом данные. Не трогай настройку."
 elif id in [6,7]:
  if s.tape<0:return
  if s.entry.size()<3:s.entry.append(id-6)
 elif id==8:
  if not s.entry.is_empty():s.entry.pop_back()
 elif id==9:
  if s.tape<0 or s.entry.size()!=3:
   s.note="Сначала запиши кассету и введи три знака данных.";return
  var report:Dictionary=s.carriers[s.tape]
  if report.code!=s.goal:
   s.errors+=1;s.note="Чисто, но ответил соседний пост. Позывной на верхней ленте должен совпасть с заявкой."
  elif report.data!=s.entry:
   s.errors+=1;s.note="Позывной верный, в данных ошибка. Исправь знаки, кассета останется."
  else:s.done=true;s.note="Заявка подтверждена: несущая, позывной и все три знака сошлись."
 elif id==10:s.monitor=not s.monitor

static func pulse_time(i:int)->float:
 return LEAD+float(i)*CELL+(GROUP_GAP if i>=3 else 0.)

static func pulse_width(bit:int)->float:
 return .15 if bit==0 else .38

static func pulse_bits(row:Dictionary)->Array:
 return CALLS[row.code]+row.data

static func label(bits:Array)->String:
 var glyphs:=PackedStringArray()
 for bit in bits:glyphs.append("•" if bit==0 else "—")
 return "   ".join(glyphs)
