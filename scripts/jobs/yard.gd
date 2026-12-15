extends RefCounted
## Physical back room, saw bench, postal match board and single-track dispatcher.
## State never contains a Node, a clock timestamp or an external reference.
const PRODUCT=["Хлеб","Сок","Мёд","Мука","Чай","Сыр","Кофе","Йогурт"]
const Picker=preload("res://scripts/jobs/picker_shift.gd")
const Match=preload("res://scripts/jobs/postal_match.gd")
const Rail=preload("res://scripts/jobs/rail_shift.gd")
const KEYS=["picker","sorter","saw","dispatch"]
const GOLD=Color("f1c478")
const PAPER=Color("faefd0")
const JADE=Color("81debb")

static func create(id:String,n:int)->Dictionary:
 var rng=RandomNumberGenerator.new()
 rng.seed=n
 var s={"done":false,"errors":0,"note":"","n":n}
 match id:
  "picker":Picker.create(s)
  "sorter":return Match.create(n)
  "saw":
   var sizes=[]
   for k in 3:
    var a=rng.randi_range(2,5)
    sizes.append(a);sizes.append(12-a)
   # Always packable, but not every allocation leads to a solution.
   var deck=[]
   while not sizes.is_empty():deck.append(sizes.pop_at(rng.randi_range(0,sizes.size()-1)))
   s.merge({"deck":deck,"log":0,"cut":[],"lengths":[12,12,12],
    "note":"Распили три бревна по 12 дм без остатка. Выбери бревно, затем размер заготовки."},true)
  "dispatch":return Rail.create(n)
 return s

static func _ready_shift(id:String,s:Dictionary)->void:
 if id in ["sorter","dispatch"] and s.get("yard_revision",0)!=2:
  var fresh:=create(id,int(s.get("n",0)))
  s.clear();s.merge(fresh)

static func tick(id:String,s:Dictionary,dt:float)->void:
 if id!="sorter" or s.done:return
 _ready_shift(id,s)
 Match.tick(s,dt)

static func turn(id:String,s:Dictionary,i:int)->void:
 if s.done or i<0:return
 _ready_shift(id,s)
 match id:
  "picker":Picker.turn(s,i)
  "sorter":Match.turn(s,i)
  "saw":
   if i<3:s.log=i;return
   if i==9 and not s.cut.is_empty():
    var prior=s.cut.pop_back()
    s.log=prior[0];s.lengths[s.log]+=s.deck[prior[1]];s.note="Разметка отменена."
    return
   if i>=9:return
   var k=i-3
   for pair in s.cut:
    if pair[1]==k:return
   if s.lengths[s.log]<s.deck[k]:s.note="Не хватает длины. Сменить бревно или отменить.";return
   s.lengths[s.log]-=s.deck[k];s.cut.append([s.log,k])
   s.note="Заготовка %d дм готова. Остаток %d дм."%[s.deck[k],s.lengths[s.log]]
   s.done=s.cut.size()==6
  "dispatch":Rail.turn(s,i)

static func draw(id:String,s:Dictionary,ui)->void:
 _ready_shift(id,s)
 match id:
  "picker":Picker.draw(s,ui)
  "sorter":Match.draw(s,ui)
  "saw":
   ui.word(28,92,890,38,"Раскрой пиломатериалов  /  по ведомости %d из 6"%s.cut.size(),21,GOLD)
   for i in 3:
    var y=146+i*84
    ui.button(24,y,158,("› " if i==s.log else "")+"Бревно %d"%(i+1),ui.board.action.bind(i),true,65)
    ui.tile(200,y,604,64,"6c523b" if i==s.log else "343b39")
    for j in s.lengths[i]:
     ui.tile(204+50*j,y+4,48,56,"e5a450" if i==s.log else "b88150")
     ui.tile(206+50*j,y+38,40,2,"86653d")
    ui.word(825,y,112,64,"%d дм"%s.lengths[i],20,PAPER)
   for j in 6:
    var done=false
    for pair in s.cut:
     if pair[1]==j:done=true
    ui.button(24+j*116,400,109,"Готово" if done else "%d дм"%s.deck[j],ui.board.action.bind(3+j),not done)
   ui.button(730,400,180,"Отмена реза",ui.board.action.bind(9),s.cut.size()>0)
  "dispatch":Rail.draw(s,ui)

static func animate(id:String,s:Dictionary,canvas:Control)->void:
 if id=="sorter":Match.animate(s,canvas)
