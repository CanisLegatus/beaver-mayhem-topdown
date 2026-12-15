extends RefCounted
## Deterministic work order. Physics is discrete; the model contains no UI or timers.
const H=5
const MODE=40 # 40–42: attach the selected head and refill at a station
const RINSE=43
const UNDO=44
const MAX_STEPS=256
const SIZE=[6,7,8]
const TANK=[4,5,5]
const SOIL=["Пыль","Следы","Жир"]
const GEAR=["Щётка","Вода","Гель"]
const STAMPS=["••","///","≈"]
const COST=[1,2,2]
const ORDERS=["Первый выезд","Плотный зал","Большой объект"]
const SHAPES=[
 ["...#..","......","..#...","....#.","......"],
 ["...#...","...#...",".......","##.#...","....#.."],
 ["........",".##..##.","........",".##..##.",".......#"],
 [".....#..",".###.#..","........","##..###.","........"],
 [".......",".##.#..",".......","...#.##","......."],
 ["........","##..###.","........",".###..#.","...#...."],
]
const MODES=[[0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]
const PAPER=Color("f9ebce")
const JADE=Color("8de2c4")
const MUTED=Color("b8cdbe")
const GOLD=Color("f6c580")
const COLORS=["426658","3b6478","754847"]

static func _mirror(cell:int,w:int,mode:int)->int:
 var x:=cell%w
 var y:=int(cell/w)
 return ((H-1-y if mode&2 else y)*w)+(w-1-x if mode&1 else x)

static func _neighbors(p:int,w:int)->Array:
 var a=[]
 if p%w>0:a.append(p-1)
 if p>=w:a.append(p-w)
 if p%w<w-1:a.append(p+1)
 if p<w*(H-1):a.append(p+w)
 return a

static func _layout(n:int,tier:int)->Dictionary:
 var w:int=SIZE[tier]
 var variant:=0
 var transform:=0
 var walls=[]
 var stains=[]
 var bases=[0]
 var rng:=RandomNumberGenerator.new()
 rng.seed=n*184807+9631
 if tier==2:variant=[2,3,5][rng.randi_range(0,2)]
 elif tier==1:variant=[1,4][rng.randi_range(0,1)]
 if tier>0:
  transform=rng.randi_range(0,3)
  bases.append((w*(H-1)+w-2) if variant==2 else (w-1))
 for row in H:
  for col in w:
   if SHAPES[variant][row][col]=="#":walls.append(_mirror(row*w+col,w,transform))
 for i in bases.size():bases[i]=_mirror(bases[i],w,transform)
 if tier==0:
  stains=[[1,0],[8,0],[6,1],[19,1],[10,2],[23,2]]
 else:
  var sides=[[],[]]
  for cell in w*H:
   if cell not in bases and cell not in walls:sides[int(cell%w>=int(w/2))].append(cell)
  for type in 3:
   # Every mode participates on both sides; no single all-purpose station.
   for j in (3 if tier==2 or type==2 else 2):
    var side:int=(j+type)%2
    var i:=rng.randi_range(0,sides[side].size()-1)
    var spot:int=sides[side].pop_at(i)
    stains.append([spot,type])
 walls.sort()
 return {"w":w,"walls":walls,"bases":bases,"all":stains,"cap":TANK[tier]}

static func _trial(x:Dictionary)->Dictionary:
 return {"p":x.bases[0],"tool":0,"charge":x.cap,"dirty":x.all.duplicate(true)}

static func _step(x:Dictionary,r:Dictionary,a:int)->bool:
 if a>=MODE and a<RINSE:
  if r.p not in x.bases or (r.tool==a-MODE and r.charge==x.cap):return false
  r.tool=a-MODE;r.charge=x.cap;return true
 if a==RINSE:
  if r.p not in x.bases or r.charge==x.cap:return false
  r.charge=x.cap;return true
 if a<0 or a>=x.w*H or a in x.walls or a not in _neighbors(r.p,x.w):return false
 r.p=a
 for i in r.dirty.size():
  if r.dirty[i][0]!=a:continue
  if r.dirty[i][1]==r.tool and r.charge>=COST[r.tool]:
   r.charge-=COST[r.tool];r.dirty.remove_at(i)
  break
 return true

static func _concluded(x:Dictionary,r:Dictionary)->bool:
 return r.dirty.is_empty() and r.p in x.bases

static func _leg(x:Dictionary,start:int,charge:int,kind:int)->Array:
 # BFS for one tool and its 2–3 stains only. A compact, bounded witness for
 # every seed; no global solver or path AI running alongside gameplay.
 var stains={}
 for row:Array in x.all:
  if row[1]==kind:stains[row[0]]=1<<stains.size()
 var initial:=(1<<stains.size())-1
 var queue=[[start,charge,initial,-1,-1]]
 var seen={Vector3i(start,charge,initial):true}
 var k:=0
 while k<queue.size():
  var row:Array=queue[k]
  var p:int=row[0]
  var water:int=row[1]
  var left:int=row[2]
  if left==0 and p in x.bases:
   var answer=[]
   while row[3]>=0:
    answer.push_front(row[4]);row=queue[row[3]]
   return [answer,p]
  var adj:=_neighbors(p,x.w)
  if p in x.bases and water<x.cap:adj.append(RINSE)
  for next:int in adj:
   if next in x.walls:continue
   var to:int=p if next==RINSE else next
   var cap:int=x.cap if next==RINSE else water
   var bit:int=int(stains.get(to,0))&left
   var remaining:int=left
   if bit!=0 and cap>=COST[kind]:
    cap-=COST[kind];remaining-=bit
   var key:=Vector3i(to,cap,remaining)
   if seen.has(key):continue
   seen[key]=true
   queue.append([to,cap,remaining,k,next])
  k+=1
 return []

static func _proof(x:Dictionary)->Array:
 var best=[]
 var cache={}
 for order:Array in MODES:
  var source:int=x.bases[0]
  var packing:=0
  var actions=[]
  for type:int in order:
   if packing!=type:actions.append(MODE+type);packing=type
   var key:=Vector2i(type,source)
   if not cache.has(key):cache[key]=_leg(x,source,x.cap,type)
   var leg:Array=cache[key]
   if leg.is_empty():return []
   actions.append_array(leg[0]);source=leg[1]
  if best.is_empty() or actions.size()<best.size():best=actions
 return best

static func _bounds(n:int,tier:int)->Dictionary:
 var map:=_layout(n,tier)
 map["reference"]=_proof(map)
 return map

static func create(s:Dictionary,tier:int=0)->void:
 var level:=clampi(tier,0,2)
 var map:=_bounds(s.n,level)
 s.merge(map,true)
 s.merge(_trial(map),true)
 s.merge({"clean_format":2,"tier":level,"history":[],"moves":0,"errors":0,
  "total":map.all.size(),"done":false,"note":_tutorial(level)},true)

static func _tutorial(tier:int)->String:
 if tier==0:return "Первой возьми пыль справа: щётка уже установлена. Нажми соседнюю клетку."
 if tier==1:return "Две станции дают разные маршруты. Три жирных пятна требуют двух заправок геля."
 return "Сверь расход на разных половинах объекта: по 3 пятна каждого вида, бак на 5 делений."

static func errors(s:Dictionary)->int:
 # Compare with a proved feasible route, with room for exploration.
 var limit:int=s.reference.size()+[9,7,6][s.tier]
 return mini(5,ceili(float(maxi(0,s.moves-limit))/3.0))

static func turn(s:Dictionary,a:int)->void:
 if a<0 or s.done:return
 if a==UNDO:
  if s.history.is_empty():return
  s.history.pop_back()
  var r:=_trial(s)
  for old:int in s.history:_step(s,r,old)
  s.merge(r,true);s.moves=s.history.size()
  s.note="Отмена вернула машину, пятно и раствор до предыдущего действия."
  return
 if s.moves>=MAX_STEPS:
  s.note="Лимит маршрута. Отмени ход или начни тот же заказ заново.";return
 var was:int=s.dirty.size()
 if not _step(s,s,a):return
 s.moves+=1;s.history.append(a)
 if _concluded(s,s):
  s.done=true;s.errors=errors(s)
  s.note="Пол чист. Машина сдана. Действий: %d."%s.moves
 elif s.dirty.is_empty():s.note="Пятен больше нет. Верни машину на любую станцию."
 elif a>=MODE:s.note="Грязная вода слита. Бак заполнен: «%s», %d/%d."%[GEAR[s.tool],s.charge,s.cap]
 elif s.dirty.size()<was:s.note="Пятно убрано: «%s», остаток раствора %d/%d."%[GEAR[s.tool],s.charge,s.cap]
 else:
  var targets:Array=s.dirty.filter(func(row):return row[0]==s.p)
  if not targets.is_empty():
   var want:int=targets[0][1]
   s.note="Для «%s» нужно средство «%s»."%[SOIL[want].to_lower(),GEAR[want]] if s.tool!=want else "Не хватило раствора. Отжим и заправка на ближайшей станции."
  elif s.p in s.bases and s.charge<s.cap:s.note="На станции можно отжать и заправить бак или бесплатно сменить средство."
  elif s.moves==2 and s.tier==0:s.note="Следы убираются водой. Средство меняется только на станции."
  elif not s.dirty.any(func(row):return row[1]==s.tool):s.note="Для этого средства пятен не осталось. Смени средство на станции."

static func valid(s:Dictionary)->bool:
 # Never trust stored puzzle topology or a claimed amount of cleaner; replay
 # the bounded action history against the deterministic work order.
 if not s.get("clean_format") is int or s.clean_format!=2 or not s.get("n") is int or s.n<0 or s.n>=10000:return false
 if not s.get("tier") is int or s.tier<0 or s.tier>=SIZE.size() or not s.get("done") is bool or s.done or not s.get("errors") is int or s.errors!=0:return false
 if not s.get("note") is String or s.note.length()>180 or not s.get("history") is Array or s.history.size()>MAX_STEPS:return false
 var map:=_bounds(s.n,s.tier)
 if map.reference.is_empty():return false
 for field in map:
  if typeof(s.get(field))!=typeof(map[field]) or s[field]!=map[field]:return false
 if not s.get("total") is int or not s.get("moves") is int or s.total!=map.all.size() or s.moves!=s.history.size():return false
 var r:=_trial(map)
 for a in s.history:
  if not a is int or a<0 or a>=UNDO or not _step(map,r,a) or _concluded(map,r):return false
 for field in r:
  if typeof(s.get(field))!=typeof(r[field]) or s[field]!=r[field]:return false
 return true

static func _segment(ui,x:int,y:int,width:int,fill:int,cap:int,ink:String)->void:
 var step:=int(width/cap)
 for i in cap:ui.tile(x+i*step,y,step-4,9,ink if i<fill else "263d40")

static func draw(s:Dictionary,ui)->void:
 var frame_width:=560
 var side:=mini(75,int(frame_width/s.w))
 var left:=26+int((frame_width-side*s.w)/2)
 var top:=112
 var neighbors:=_neighbors(s.p,s.w)
 var is_station:bool=s.p in s.bases
 var dirt={}
 for row:Array in s.dirty:dirt[row[0]]=row[1]
 ui.word(24,79,560,27,"%s   /   %d × %d   /   Иди по одной клетке"%[ORDERS[s.tier],s.w,H],17,JADE)
 for i in s.w*H:
  var x:int=left+(i%s.w)*side
  var y:int=top+int(i/s.w)*68
  var wall:bool=i in s.walls
  var station:bool=i in s.bases
  var ink:="253a39" if (i%2+int(i/s.w)%2)%2==0 else "293f3e"
  var title:=""
  if wall:ink="443831";title="ШКАФ"
  elif station:ink="365c64";title="СТАН."
  elif dirt.has(i):ink=COLORS[dirt[i]];title=STAMPS[dirt[i]]
  var active:bool=not wall and i in neighbors
  if i==s.p:ink="e8bd73";title="ТЫ"
  if active:
   var b=ui.button(x,y,side-4,title,ui.board.action.bind(i),true,64)
   b.tooltip_text=SOIL[dirt[i]]+" · "+GEAR[dirt[i]]+" · "+str(COST[dirt[i]]) if dirt.has(i) else ("Станция отжима" if station else "Свободный шаг")
   b.add_theme_stylebox_override("normal",ui.board.game.view.hud.chrome(Color(ink),JADE,6))
   b.add_theme_font_size_override("font_size",19)
  else:
   ui.tile(x,y,side-4,64,ink)
   if not title.is_empty():ui.word(x+5,y+7,side-9,43,title,14 if wall or station else 19,Color("263537") if i==s.p else PAPER)
  if dirt.has(i):ui.word(x+4,y+41,side-8,20,"%s %d"%[GEAR[dirt[i]],COST[dirt[i]]],11,PAPER)
  elif station:ui.word(x+3,y+42,side-6,20,"отжим",11,PAPER)
  elif i==s.p:ui.word(x+6,y+44,side-12,16,GEAR[s.tool],11,Color("263537"))
 ui.tile(601,112,331,341,"192e33")
 ui.word(619,116,297,30,"НЕ УБРАНО  %d / %d · ВЫЧЕТ  $%d"%[s.dirty.size(),s.total,errors(s)*2],17,GOLD)
 ui.word(619,149,287,26,"Раствор   %d / %d"%[s.charge,s.cap],16,JADE)
 _segment(ui,621,175,280,s.charge,s.cap,"84cab3")
 ui.word(619,187,276,24,"Грязная вода   %d / %d"%[s.cap-s.charge,s.cap],16,MUTED)
 _segment(ui,621,210,280,s.cap-s.charge,s.cap,"cfa887")
 ui.word(619,222,286,23,"На станции: смена средства или отжим" if is_station else "Сменить средство можно на станции",14,MUTED)
 for m in 3:
  var count:int=s.dirty.filter(func(row):return row[1]==m).size()
  var label:="%s %s · %d"%[STAMPS[m],SOIL[m],count]
  var chosen:bool=s.tool==m
  var b=ui.button(618+100*m,252,95,label,ui.board.action.bind(MODE+m),is_station and not chosen,51)
  b.add_theme_font_size_override("font_size",13)
  b.tooltip_text="%s · расход %d"%[GEAR[m],COST[m]]
  var ink:=Color(COLORS[m])
  b.add_theme_stylebox_override("normal",ui.board.game.view.hud.chrome(ink,JADE,6))
  b.add_theme_stylebox_override("disabled",ui.board.game.view.hud.chrome(ink if chosen else ink.darkened(.44),GOLD if chosen else ink.darkened(.2),6))
  ui.word(623+100*m,304,87,20,"%s · %d"%[GEAR[m],COST[m]],12,GOLD if chosen else MUTED)
 ui.button(618,339,298,"Отжать и заправить",ui.board.action.bind(RINSE),is_station and s.charge<s.cap,46)
 ui.button(618,394,298,"Отменить действие",ui.board.action.bind(UNDO),not s.history.is_empty(),46)
 ui.word(28,455,554,39,"Действий: %d   /   ориентир: %d   /   без вычета до %d"%[s.moves,s.reference.size(),s.reference.size()+[9,7,6][s.tier]],16,GOLD)
 ui.word(28,493,899,42,s.note,17,PAPER)
