extends RefCounted
## Pure contest state. Physical stage and input consume the same clock and results.
signal applause(hit:bool)
signal changed
const THEMES=["Богема 2000 года","Ночной авангард","Премьера в Гранд-отеле","Ночной авангард","Богема 2000 года"]
const STYLES=["Богема","Авангард","Вечерний"]
const SLOTS=["Верх","Брюки","Обувь","Парик","Макияж"]
const PIECES=[["Жакет из замши","Виниловый косух","Бархатный смокинг"],["Расклёшенный деним","Серебристое карго","Брюки с лампасом"],["Казаки","Ботинки на платформе","Лакированные туфли"],["Золотые локоны","Графитовый ирокез","Волна «ретро»"],["Медный шиммер","Графитовые стрелки","Кармин и золото"]]
const JUDGES=["Рита · стилист","Марсель · редактор","Лика · хореограф"]
const NAMES=["Игрок","Мира","Лекс","Виола","Ника","Рэй"]
const PREP=75.0
const RIVAL_TIME=8.0
const WALK_TIME=8.0
const POSE_TIME=3.0
const STEP=.5
const WINDOW=.135
var rng=RandomNumberGenerator.new()
var clock=0.0
var state="prep"
var round_no=0
var outfit:Array[int]=[0,0,0,0,0]
var looks:Array[Array]=[]
var history:Array[Dictionary]=[]
var total:Array[int]=[0,0,0,0,0,0]
var hits:Array[int]=[0,0,0,0,0,0]
var rival=1
var appeals=0
var misses=0
var step_at=.5
var pose_index=0
var pose_keys:Array[int]=[1,0,2]
var dodge_at=-1.0
var dodge_done=false
var dq=false
var throws=4
var result:Dictionary={}
func setup(seed_:int=89403)->void:
 rng.seed=seed_
 start_round()
func start_round()->void:
 clock=0.
 state="prep"
 hits=[0,0,0,0,0,0];looks=[outfit.duplicate()]
 for i in range(1,6):
  var style=(i+round_no)%3;var look=[style,style,style,style,style]
  look[rng.randi_range(0,4)]=rng.randi_range(0,2)
  looks.append(look)
 appeals=0;misses=0;step_at=.5;pose_index=0;dodge_at=-1.;dodge_done=false
 dq=false;throws=4;rival=1;result={}
 changed.emit()
func equip(slot:int,value:int)->void:
 if state!="prep" or slot<0 or slot>4 or value<0 or value>2:return
 outfit[slot]=value;looks[0]=outfit.duplicate();changed.emit()
func enter()->bool:
 if state!="prep" or clock>=PREP:return false
 _switch("rivals")
 return true
func _switch(next:String)->void:
 state=next;clock=0.;changed.emit()
func tick(dt:float)->void:
 clock+=dt
 match state:
  "prep":
   if clock>=PREP:dq=true;_switch("rivals")
  "rivals":
   if clock>=RIVAL_TIME:
    rival+=1
    if rival>=6:
     if dq:_score()
     else:_switch("walk")
    else:clock-=RIVAL_TIME;changed.emit()
  "walk":
   while step_at<WALK_TIME-.12 and clock>step_at+WINDOW:
    misses+=1;step_at+=STEP;applause.emit(false)
   if clock>=WALK_TIME:
    dodge_at=-1.;_switch("pose")
  "pose":
   while pose_index<3 and clock>pose_target()+WINDOW:
    pose_index+=1;misses+=1;applause.emit(false)
   if clock>=POSE_TIME:_score()
# Optional explicit skip of the remaining rival cinematics. A late player
# still receives a DQ and can never skip directly into a qualifying QTE.
func finish_rivals()->void:
 if state!="rivals":return
 rival=6
 if dq:_score()
 else:_switch("walk")
func pose_target()->float:return .5+float(pose_index)
func beat(key:int=0)->bool:
 if state=="walk" and step_at<WALK_TIME-.12:
  if absf(clock-step_at)<=WINDOW:
   appeals+=1;step_at+=STEP;applause.emit(true);return true
 if state=="pose" and pose_index<3:
  if absf(clock-pose_target())<=WINDOW and key==pose_keys[pose_index]:
   appeals+=3;pose_index+=1;applause.emit(true);return true
 if state=="walk" or state=="pose":
  misses+=1;applause.emit(false)
 return false
func arm_dodge(seconds:float)->bool:
 if (state!="walk" and state!="pose") or dodge_at>=0.:return false
 dodge_at=clock+seconds;dodge_done=false;return true
func dodge()->bool:
 if dodge_at<0. or dodge_done or absf(clock-dodge_at)>.23:return false
 dodge_done=true;return true
func land(target:int)->bool:
 if target<0 or target>5:return false
 if target==0:
  var avoided=dodge_done;dodge_at=-1.;dodge_done=false
  if avoided:return false
 hits[target]+=1;return true
func spend()->bool:
 if state!="rivals" or throws<=0 or dq:return false
 throws-=1
 return true
func _score()->void:
 var rows:Array=[]
 for id in range(6):
  var look:Array=looks[id]
  var theme=(0 if round_no in [0,4] else 1 if round_no in [1,3] else 2)
  var fit=0;var combos=0;var types:Dictionary={}
  for i in range(5):
   types[look[i]]=true
   if look[i]==theme:fit+=1
   for j in range(i):
    if look[j]==look[i]:combos+=1
  var bold=types.size()-1+(1 if look[3]==look[4] and look[0]!=look[3] else 0)
  var skill=appeals*2-misses*2 if id==0 else rng.randi_range(11,28)
  var ranks:Array[int]=[]
  var breakdown:Array[Array]=[]
  for w in [[8,3,7,0.6],[5,2,12,0.8],[5,1,6,1.3]]:
   var pieces=[int(fit*w[0]),int(combos*w[1]),int(bold*w[2]),roundi(skill*w[3]),-hits[id]*9]
   var score=0
   for p in pieces:score+=p
   ranks.append(0 if id==0 and dq else clampi(score,0,100));breakdown.append(pieces)
  var award=ranks[0]+ranks[1]+ranks[2];total[id]+=award
  rows.append({"id":id,"judges":ranks,"parts":breakdown,"points":award,"total":total[id],"stains":hits[id]})
 result={"round":round_no+1,"dq":dq,"rows":rows}
 history.append(result.duplicate(true))
 _switch("results")
func next_round()->void:
 if state!="results":return
 if round_no>=4:_switch("done");return
 round_no+=1;start_round()
