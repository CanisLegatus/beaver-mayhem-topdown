extends RefCounted
## Fictional subtitles over the existing licensed archival mumble, not translations.
## Planned once per shift; warning traffic has priority over ordinary chatter.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const DURATION:=7.8
const REPLY_AT:=3.2
const EXCHANGES:=[
 ["Седьмой: Ребята, не поверите, живого койота видел.","Третий: Ну чего не медведя сразу?"],
 ["Четвёртый: У кого на районе опять фонарь сдох?","Первый: У меня. Пусть до утра держится второй."],
 ["Дальний: Тут туман такой, забора не видно.","Седьмой: Двор чаще проверяй, приём."],
 ["Первый: Чайник у меня свистит как паровоз.","Четвёртый: Главное, чтобы сеть не выбило."],
 ["Третий: Жучке моей опять корм не нравится.","Седьмой: А ты ей консервы сам попробуй."],
 ["Дальний: Кто время скажет, часы отстали?","Первый: Часы у тебя с прошлой зимы отстают."],
 ["Седьмой: Курьер застрял у старых ворот.","Четвёртый: Скажи, пусть в объезд едет."],
 ["Третий: На дороге пусто. Даже дальнобоев нет."],
 ["Первый: Кто оставил лопату у контейнера?","Дальний: Не моя, у меня совок."],
 ["Четвёртый: Дождь добрался до моего крыльца."],
 ["Седьмой: Опять кот устроил заседание на крыше.","Третий: Уважаемый клиент, пусть заседает."],
 ["Дальний: Ночью тут ветер всё время меняется."],
 ["Первый: Вы не слыхали, зарплату утром дадут?","Четвёртый: После отметки, как всегда."],
 ["Третий: Сосед с утра опять красит забор.","Седьмой: Ночью лучше покрась. Не видно будет."],
 ["Четвёртый: Кто-нибудь кофе нормально заварил?","Дальний: Я сегодня уже два пакета угробил."],
 ["Седьмой: У меня в будке такая тишина, аж странно."],
 ["Дальний: На площадке пусто, по дворам чисто."],
 ["Первый: У старой трубы слышал шорох.","Третий: Проверил? Может, опять ёж."],
 ["Четвёртый: Пасьянс не сходится третий час.","Седьмой: Начальство не проверяет карты, держись."],
 ["Третий: Кто-нибудь видел машину с жёлтыми фарами?","Дальний: Да, проехала к складам."],
 ["Седьмой: Здесь ворон орёт, будто ему должны."],
 ["Первый: У нас собака на луну лает.","Четвёртый: А моя на пустой пакет."],
 ["Дальний: У северного въезда тихо. Приём."],
 ["Четвёртый: Опять дождь пошёл, окно прикрыл."],
 ["Третий: Слышно тебя еле-еле, крути антенну.","Седьмой: Теперь лучше?"],
 ["Первый: У дороги два мужика спорили про рыбалку.","Дальний: Лишь бы не про наш мусор."],
 ["Седьмой: Ветер гоняет пакеты по асфальту."],
 ["Дальний: На соседнем посту порядок, проверка прошла."],
 ["Четвёртый: Уже светлеет над складами?","Третий: Не торопись, ещё смена."],
 ["Первый: Эфир чистый. Всем спокойной вахты."]
]
const WARNINGS:=[
 "Соседи заметили налётчиков. Следи за двором.",
 "Группа движется вдоль ограды. Всем проверить мешки.",
 "На соседнем посту заметили воров. Будь начеку.",
 "Несколько подозрительных фигур идут к площадке. Приём.",
 "Воры с северной стороны. Возможен групповой налёт."
]
static func attach(n:Dictionary)->void:
 if n.has("chatter"):return
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["thrashers/ambient/v1",n.seed])
 var count:=rng.randi_range(1,2)
 var slots:Array[int]=[]
 var warning:Dictionary=n.get("radio",{})
 var alert:=float(warning.get("warn_at",-100.))
 for at in range(100,int(Watch.duration(n))-85,7):
  if absf(float(at)-alert)>18.:slots.append(at)
 var result:Array=[]
 for i in count:
  if slots.is_empty():break
  var at:int=slots[rng.randi_range(0,slots.size()-1)]
  var id:=rng.randi_range(0,EXCHANGES.size()-1)
  if i>0 and result[0][1]==id:id=(id+1)%EXCHANGES.size()
  result.append([at,id,float(n.seconds)>at+DURATION])
  slots=slots.filter(func(x):return absi(x-at)>=120)
 result.sort_custom(func(a,b):return a[0]<b[0])
 n.chatter=result

static func sample(n:Dictionary)->Dictionary:
 if n.get("finished",false):return {}
 var at:=float(n.seconds)
 var warning:Dictionary=n.get("radio",{})
 var warn:=float(warning.get("warn_at",-100.))
 # A real dispatch always supersedes generic banter.
 if at>=warn and at<warn+9.:return {}
 for row in n.get("chatter",[]):
  if not row is Array or row.size()!=3:continue
  if at<float(row[0]):break
  var elapsed:=at-float(row[0])
  if elapsed>=DURATION:
   row[2]=true
   continue
  var id:=int(row[1])
  if id<0 or id>=EXCHANGES.size():continue
  var line:=0
  if EXCHANGES[id].size()>1 and elapsed>=REPLY_AT:line=1
  var start:=not bool(row[2])
  row[2]=true
  return {"start":start,"id":id,"at":float(row[0]),"text":EXCHANGES[id][line]}
 return {}

static func warning_text(n:Dictionary)->String:
 return WARNINGS[posmod(hash(["thrashers/warning/v1",n.seed,n.radio.begin]),WARNINGS.size())]
