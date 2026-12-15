extends RefCounted
## Two real manifests, seven-by-six warehouse, bounded travel and undo.
## A parcel in the trolley belongs to its own consignment until it reaches the dock.
const W=7
const H=6
const N=W*H
const CAP=4
const HISTORY=64
const STEP_SLACK=6
const SHELVES=[8,10,12,23,25,36,38,40]
const DOCK=21
const NARROW=17
const PARTITION=[3,24]
const PRODUCTS=["Хлеб","Сок","Мёд","Мука","Чай","Сыр","Кофе","Йогурт"]
const VOLUME=[1,2,3,2,1,1,3,1]
const HEAVY=[2,3,6]
const FRAGILE=[1,5,7]
const PRODUCT_COLORS=["b28859","b66850","a77139","b7a377","579572","b4a15f","795245","9b7895"]
const LOAD=50
const UNDO=51
const A=52
const B=53
const MARK=60
const GOLD=Color("f1c478")
const PAPER=Color("faefd0")
const JADE=Color("81debb")
const MUTE=Color("bbcbc2")
const INTRO="Иди по соседним клеткам. Выбери накладную, подойди к полке, коснись ящика. Сдавай партии у рампы."

static func distance(a:int,b:int)->int:
 return absi(a%W-b%W)+absi(int(a/W)-int(b/W))

static func flip(i:int,n:int)->int:
 var x=i%W
 var y=int(i/W)
 return (W-1-x if n&1 else x)+W*(H-1-y if n&2 else y)

static func create(s:Dictionary)->void:
 var rng=RandomNumberGenerator.new()
 rng.seed=s.n*46601+823
 var order=[0,1,2,3,4,5,6,7]
 for i in range(7,0,-1):
  var j=rng.randi_range(0,i)
  var before=order[i];order[i]=order[j];order[j]=before
 var shelf_order=order.duplicate()
 for i in range(7,0,-1):
  var j=rng.randi_range(0,i)
  var before=shelf_order[i];shelf_order[i]=shelf_order[j];shelf_order[j]=before
 # Group A/B independently, vary a shared stockout by replacing it with
 # an approved product not already in either manifest.
 var missing=rng.randi_range(0,5)
 var shelves=[]
 for i in 8:shelves.append(flip(SHELVES[shelf_order[i]],s.n))
 var dock=flip(DOCK,s.n)
 s.merge({"pick_format":2,"orders":order.slice(0,6),"missing":missing,"alternate":order[6],"shelves":shelves,
  "dock":dock,"narrow":flip(NARROW,s.n),"walls":[flip(PARTITION[0],s.n),flip(PARTITION[1],s.n)],
  "hero":dock,"manifest":0,"cart":[],"sent":[],"steps":0,"trips":0,"undo":[],"note":INTRO,"par":0},true)
 # Derive a visible, achievable planning target from a simple batching run.
 # This short proof runs only at job creation, not when moving or redrawing.
 s.par=score_plan(s,true).steps

static func actual(s:Dictionary,line:int)->int:
 return s.alternate if line==s.missing else s.orders[line]

static func volume(s:Dictionary,lines:Array)->int:
 var used=0
 for line in lines:used+=VOLUME[actual(s,line)]
 return used

static func wide(s:Dictionary,lines:Array)->bool:
 return lines.any(func(line):return VOLUME[actual(s,line)]==3)

static func allowed(s:Dictionary,i:int,large:bool)->bool:
 return i in range(N) and i not in s.shelves and i not in s.walls and (not large or i!=s.narrow)

static func load_error(s:Dictionary,line:int)->String:
 if line in s.sent or line in s.cart:return "Эта позиция уже собрана."
 var sku:int=actual(s,line)
 if volume(s,s.cart)+VOLUME[sku]>CAP:return "Не хватает места. Отвези партию на рампу."
 if sku in HEAVY and s.cart.any(func(v):return actual(s,v) in FRAGILE):return "Тяжёлое поверх хрупкого нельзя. Сдай тележку или отмени загрузку."
 return ""

static func line_of(s:Dictionary,sku:int)->int:
 for i in range(s.manifest*3,s.manifest*3+3):
  if actual(s,i)==sku:return i
 return -1

static func _remember(s:Dictionary)->void:
 if s.undo.size()>=HISTORY:s.undo.pop_front()
 s.undo.append([s.hero,s.cart.duplicate(),s.sent.duplicate(),s.steps,s.trips])

static func turn(s:Dictionary,i:int)->void:
 if s.done or i<0:return
 if i==A or i==B:s.manifest=i-A;return
 if i==UNDO and not s.undo.is_empty():
  var prior=s.undo.pop_back()
  s.hero=prior[0];s.cart=prior[1];s.sent=prior[2];s.steps=prior[3];s.trips=prior[4]
  s.note="Действие отменено. Товар, маршрут и счётчики восстановлены."
  return
 if i<N:
  if distance(s.hero,i)!=1:return
  if not allowed(s,i,wide(s,s.cart)):
   s.note="С объёмным грузом здесь не пройти. Широкий обход на другой стороне.";return
  _remember(s);s.hero=i;s.steps+=1
  s.note="Рампа. Можно сдать партию." if i==s.dock and not s.cart.is_empty() else INTRO
  return
 if i>=MARK and i<MARK+PRODUCTS.size():
  var sku=i-MARK
  if distance(s.hero,s.shelves[sku])!=1:return
  if sku==s.orders[s.missing]:
   s.note="Пустая полка. В накладной согласована замена: "+PRODUCTS[s.alternate]+".";return
  var line:=line_of(s,sku)
  if line<0:s.note="Этого товара нет в открытой накладной. Сверь номер.";return
  var error=load_error(s,line)
  if not error.is_empty():s.note=error;return
  # The narrow threshold must already be cleared before loading something
  # that physically cannot occupy the opening.
  if s.hero==s.narrow and VOLUME[sku]==3:s.note="В узком проходе этот габарит не развернуть. Подойди сбоку.";return
  _remember(s)
  s.cart.append(line)
  s.note=PRODUCTS[sku]+" в тележке "+("А" if s.manifest==0 else "Б")+". На рампе можно сдать обе накладные."
  return
 if i==LOAD and s.hero==s.dock and not s.cart.is_empty():
  _remember(s)
  s.trips+=1
  s.sent.append_array(s.cart);s.cart=[]
  s.done=s.sent.size()==6
  if s.done:s.errors=maxi(0,int((s.steps-(s.par+STEP_SLACK))/4))
  s.note="Партия сдана. Позиции: %d / 6 · рейсы: %d."%[s.sent.size(),s.trips]
  if s.done:s.note+=" Маршрут: %d шагов."%s.steps

static func _path(s:Dictionary,start:int,goals:Array,large:bool)->Array:
 var came={start:-1}
 var q=[start]
 var p=0
 while p<q.size():
  var cell=q[p];p+=1
  if cell in goals:
   var answer=[]
   while came[cell]>=0:
    answer.push_front(cell);cell=came[cell]
   return answer
  for nxt in [cell-W,cell-1,cell+1,cell+W]:
   if distance(cell,nxt)==1 and not nxt in came and allowed(s,nxt,large):
    q.append(nxt);came[nxt]=cell
 return []

static func _to_shelf(s:Dictionary,sku:int)->Array:
 var goals=[]
 for i in N:
  if distance(i,s.shelves[sku])==1 and allowed(s,i,wide(s,s.cart) or VOLUME[sku]==3):goals.append(i)
 return _path(s,s.hero,goals,wide(s,s.cart))

static func score_plan(start:Dictionary,batch:bool)->Dictionary:
 # Certification/regression helper. Not exposed as autopilot.
 var s=start.duplicate(true)
 var inputs=[]
 var steps=0
 while not s.done and inputs.size()<180:
  var choice=-1
  var closest:=[]
  for line in 6:
   if not load_error(s,line).is_empty():continue
   var route:=_to_shelf(s,actual(s,line))
   if route.is_empty() and distance(s.hero,s.shelves[actual(s,line)])!=1:continue
   if s.hero==s.narrow and route.is_empty() and VOLUME[actual(s,line)]==3:continue
   if choice<0 or (batch and route.size()<closest.size()):
    choice=line;closest=route
  if choice>=0 and (batch or s.cart.is_empty()):
   for hop in closest:
    inputs.append(hop);turn(s,hop);steps+=1
   inputs.append(A+int(choice/3));turn(s,A+int(choice/3))
   inputs.append(MARK+actual(s,choice));turn(s,MARK+actual(s,choice))
  elif not s.cart.is_empty():
   for hop in _path(s,s.hero,[s.dock],wide(s,s.cart)):
    inputs.append(hop);turn(s,hop);steps+=1
   inputs.append(LOAD);turn(s,LOAD)
  else:break
 return {"done":s.done,"steps":steps,"trips":s.trips,"inputs":inputs}

static func draw(s:Dictionary,ui)->void:
 var is_wide=wide(s,s.cart)
 for i in N:
  var x=24+(i%W)*80
  var y=103+int(i/W)*57
  var near=distance(s.hero,i)==1
  if i in s.walls:
   ui.tile(x,y,74,52,"37464c");ui.tile(x+5,y+7,64,5,"627074")
   continue
  var sku=s.shelves.find(i)
  if sku>=0:
   var empty=sku==s.orders[s.missing]
   var tag="Пусто" if empty else PRODUCTS[sku]
   var button_node=ui.button(x,y,74,tag,ui.board.action.bind(MARK+sku),near,50)
   button_node.add_theme_font_size_override("font_size",13)
   var shade=Color(PRODUCT_COLORS[sku]).darkened(.39)
   button_node.add_theme_stylebox_override("normal",ui.board.game.view.hud.chrome(shade,GOLD if line_of(s,sku)>=0 else shade,6))
   if near:
    ui.tile(x+5,y+43,63,3,"edbe74")
   if not empty:
    ui.word(x+5,y,70,19,("Х" if sku in FRAGILE else "Т" if sku in HEAVY else " ")+"  "+str(VOLUME[sku]),11,JADE)
   continue
  var ink="344b4d" if i==s.narrow else ("536848" if i==s.dock else "26413b")
  if i==s.hero:ink="438f76"
  ui.tile(x,y,74,52,ink)
  if near and allowed(s,i,is_wide):
   var move=ui.button(x,y,74,"Рампа" if i==s.dock else "↔" if i==s.narrow else "·",ui.board.action.bind(i),true,50)
   move.add_theme_stylebox_override("normal",ui.board.game.view.hud.chrome(Color(ink).lightened(.1),Color("8cae9c"),6))
  elif i==s.hero:
   ui.art(x+19,y+1,36,49,"res://assets/family/sprites/%02d.png"%clampi(ui.board.game.player_look_id,1,27))
  elif i==s.dock:ui.word(x+8,y,65,52,"Рампа",14,JADE)
  elif i==s.narrow:ui.word(x+9,y,64,52,"Узко",15,GOLD)
 ui.word(24,79,557,24,"Шаги %d  /  ориентир %d   ·   Рейсы %d"%[s.steps,s.par+STEP_SLACK,s.trips],16,JADE)
 ui.word(24,444,559,24,"Цифра на полке — объём.  Х: хрупкое.  Т: тяжёлое.",14,MUTE)
 for i in 2:
  var n=0
  for line in s.sent:
   if int(line/3)==i:n+=1
  var m=ui.button(607+i*166,86,158,"Накладная %s  %d/3"%["А" if i==0 else "Б",n],ui.board.action.bind(A+i))
  m.add_theme_font_size_override("font_size",14)
  if s.manifest==i:m.add_theme_stylebox_override("normal",ui.board.game.view.hud.chrome(Color("31554a"),GOLD,6))
 for i in 3:
  var line=s.manifest*3+i
  var prod=actual(s,line)
  var prefix="✓ " if line in s.sent else "▣ " if line in s.cart else "   "
  var desc=PRODUCTS[s.orders[line]] if line!=s.missing else PRODUCTS[s.orders[line]]+" → "+PRODUCTS[prod]
  var hint="объём %d"%VOLUME[prod]
  if prod in FRAGILE:hint+=" · хрупкое"
  if prod in HEAVY:hint+=" · тяжёлое"
  ui.word(610,143+i*57,315,31,prefix+desc,17,JADE if line in s.sent else GOLD if line in s.cart else PAPER)
  ui.word(626,173+i*57,294,19,hint,13,MUTE)
 var in_cart=volume(s,s.cart)
 ui.word(610,317,320,36,"Тележка  %d / %d · в партии %d"%[in_cart,CAP,s.cart.size()],17,GOLD)
 ui.button(607,357,323,"Сдать партию на рампе",ui.board.action.bind(LOAD),s.hero==s.dock and not s.cart.is_empty(),50)
 ui.button(607,414,323,"Отменить действие",ui.board.action.bind(UNDO),not s.undo.is_empty(),50)

static func _int(v:Variant,a:int,b:int)->bool:return v is int and v>=a and v<=b

static func _state(s:Dictionary,hero:Variant,cart:Variant,sent:Variant,steps:Variant,trips:Variant)->bool:
 if not _int(hero,0,N-1) or not _int(steps,0,1000000) or not _int(trips,0,6):return false
 if not cart is Array or cart.size()>CAP or not sent is Array or sent.size()>5:return false
 var seen={}
 var has_fragile=false
 for i in cart:
  if not _int(i,0,5) or i in seen:return false
  var sku:=actual(s,i)
  if has_fragile and sku in HEAVY:return false
  if sku in FRAGILE:has_fragile=true
  seen[i]=true
 for i in sent:
  if not _int(i,0,5) or i in seen:return false
  seen[i]=true
 return trips<=sent.size() and (sent.is_empty()==(trips==0)) and allowed(s,hero,wide(s,cart)) and volume(s,cart)<=CAP

static func valid(s:Dictionary)->bool:
 if not _int(s.get("pick_format"),2,2) or not _int(s.get("manifest"),0,1) or s.errors!=0:return false
 var canonical={"n":s.n,"done":false,"errors":0}
 create(canonical)
 for k in ["orders","shelves","walls"]:
  if not s.get(k) is Array or s[k]!=canonical[k]:return false
 for k in ["missing","alternate","dock","narrow","par"]:
  if not s.get(k) is int or s[k]!=canonical[k]:return false
 if not _state(s,s.get("hero"),s.get("cart"),s.get("sent"),s.get("steps"),s.get("trips")):return false
 if not s.get("undo") is Array or s.undo.size()>HISTORY:return false
 var progress=0
 var trips=0
 for h in s.undo:
  if not h is Array or h.size()!=5 or not _state(s,h[0],h[1],h[2],h[3],h[4]):return false
  if h[3]<progress or h[3]>s.steps or h[4]<trips or h[4]>s.trips:return false
  progress=h[3];trips=h[4]
 return true
