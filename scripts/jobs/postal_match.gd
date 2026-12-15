extends RefCounted
## Transport labels, deterministic gravity and a checked shift manifest.
## All gameplay state is save-safe data. Only the active board draws.
const W=6
const H=5
const N=W*H
const LIMIT=14
const WAVES=8
const NAMES=["Север","Порт","Центр","Лес"]
const CODE=["С","П","Ц","Л"]
const SWATCH=["376d8c","96523a","61588c","26745f"]
const INK=["b3e8ff","ffd09e","e3d5ff","93efbf"]
const PAPER=Color("f7f1dc")
const GOLD=Color("f8c56d")
const GREEN=Color("87e2b9")
const START="Две соседние посылки меняются местами. Собери 3 и больше в линию. Цепочки экономят ходы."
const PITCH=72.
const SNAPSHOT=["board","seed","sent","moves","points","best","mixes"]

static func _roll(s:Dictionary)->int:
 s.seed=posmod(int(s.seed)*48271,2147483647)
 return int(s.seed)%4

static func _swap(board:Array,a:int,b:int)->void:
 var prior=board[a];board[a]=board[b];board[b]=prior

static func hits(board:Array)->Array:
 var marked:={}
 for i in N:
  if i%W>=2 and board[i]==board[i-1] and board[i]==board[i-2]:
   marked[i]=true;marked[i-1]=true;marked[i-2]=true
  if i>=W*2 and board[i]==board[i-W] and board[i]==board[i-W*2]:
   marked[i]=true;marked[i-W]=true;marked[i-W*2]=true
 return marked.keys()

static func _aligned(board:Array,i:int)->bool:
 for stride in [1,W]:
  var run:=1
  for sign in [-1,1]:
   var j:int=i
   for k in 2:
    var next:int=j+sign*stride
    if next<0 or next>=N or (stride==1 and absi(next%W-j%W)!=1) or board[i]!=board[next]:break
    j=next;run+=1
  if run>=3:return true
 return false

static func legal(board:Array,a:int,b:int)->bool:
 if a<0 or b<0 or a>=N or b>=N:return false
 if board[a]==board[b] or (absi(a-b)!=W and (absi(a-b)!=1 or absi(a%W-b%W)!=1)):return false
 _swap(board,a,b)
 var ok:=_aligned(board,a) or _aligned(board,b)
 _swap(board,a,b)
 return ok

static func options(board:Array)->Array:
 var result:=[]
 for i in N:
  if legal(board,i,i+1):result.append([i,i+1])
  if legal(board,i,i+W):result.append([i,i+W])
 return result

static func _fresh(s:Dictionary)->void:
 for attempt in 12:
  var board:=[]
  for i in N:
   var value:=_roll(s)
   for k in 4:
    if (i%W>=2 and board[i-1]==value and board[i-2]==value) or (i>=2*W and board[i-W]==value and board[i-2*W]==value):
     value=(value+1)%4
    else:break
   board.append(value)
  if options(board).size()>=3:
   s.board=board;return
 # An explicit legal, non-matching fallback with several horizontal and vertical opportunities.
 s.board=[0,1,0,2,0,1, 1,0,1,3,2,3, 0,1,0,2,0,1, 3,2,3,1,3,2, 2,3,2,0,2,3]

static func _fall(s:Dictionary,marked:Array)->Array:
 var fall:=[]
 fall.resize(N);fall.fill(0)
 for index in marked:
  s.sent[s.board[index]]+=1
  s.board[index]=-1
 for x in W:
  var dst:=H-1
  for y in range(H-1,-1,-1):
   var at:=x+W*y
   if s.board[at]<0:continue
   s.board[x+W*dst]=s.board[at]
   fall[x+W*dst]=dst-y
   dst-=1
  for y in range(dst+1):
   s.board[x+W*y]=_roll(s)
   fall[x+W*y]=dst+1
 return fall

static func _resolve(s:Dictionary,a:int,b:int,record:bool)->void:
 if record:s.fx=[{"phase":"swap","before":s.board.duplicate(),"a":a,"b":b,"duration":.12}]
 _swap(s.board,a,b)
 s.moves-=1
 var wave:=0
 var marked:=hits(s.board)
 while not marked.is_empty() and wave<WAVES:
  wave+=1
  var frame:={}
  if record:
   frame={"phase":"drop","before":s.board.duplicate(),"burst":marked,"duration":.28,"chain":wave}
  s.points+=marked.size()*10*wave+maxi(0,marked.size()-3)*7
  var fall:=_fall(s,marked)
  if record:
   frame.fall=fall;frame.after=s.board.duplicate();s.fx.append(frame)
  marked=hits(s.board)
 s.best=maxi(wave,s.best)
 var mix:bool=not marked.is_empty() or options(s.board).is_empty()
 if mix:
  _fresh(s)
  s.mixes+=1
 if not record:return
 s.note="Отправлено: цепочка ×%d. Лучшее комбо за смену ×%d."%[wave,s.best]
 if mix:s.note+=" Лента перестроена: тупик убран бесплатно."
 if complete(s):s.note="Все адреса закрыты. Оформи отгрузку."
 elif s.moves==0:s.note="Ходы закончились. Отмени последний обмен или переиграй эту раскладку бесплатно."

static func left(s:Dictionary)->int:
 var count:=0
 for k in 4:count+=maxi(0,s.quota[k]-s.sent[k])
 return count

static func complete(s:Dictionary)->bool:return left(s)==0

static func hint(s:Dictionary)->Array:
 # Local evaluation only on request, never inside a frame loop. No use of
 # unrevealed supply; the same deterministic plan validates a fresh shift.
 var best:=[]
 var score:=-1
 var board:Array=s.board
 for move in options(board):
  var a:int=move[0];var b:int=move[1]
  _swap(board,a,b)
  var marked:=hits(board)
  var shipped:=[0,0,0,0]
  for k in marked:shipped[board[k]]+=1
  var gain:int=marked.size()
  for k in 4:gain+=10*mini(shipped[k],maxi(0,s.quota[k]-s.sent[k]))
  _swap(board,a,b)
  if gain>score:
   score=gain;best=move
 return best

static func _snapshot(s:Dictionary)->Dictionary:
 var prior:={}
 for field in SNAPSHOT:prior[field]=s[field]
 return prior.duplicate(true)

static func create(seed_value:int)->Dictionary:
 var s:={"n":seed_value,"seed":1+posmod(seed_value,2147483646),"moves":LIMIT,"board":[],"quota":[6,6,6,6],"sent":[0,0,0,0],"selected":-1,"hint":[],"done":false,"errors":0,"note":START,"points":0,"best":0,"mixes":0,"fx":[],"time":0.,"undo":{},"undo_left":1,"hints":0,"yard_revision":2}
 s.quota[posmod(seed_value,4)]=9
 for attempt in 8:
  _fresh(s)
  var proof:=s.duplicate(true)
  while proof.moves>2 and not complete(proof):
   var pair:=hint(proof)
   if pair.is_empty():break
   _resolve(proof,pair[0],pair[1],false)
  # Reject both impossible starts and a trivially auto-clearing opener.
  if complete(proof) and LIMIT-proof.moves>=4:
   s.par=LIMIT-proof.moves
   break
 if not s.has("par"):
  # Audited seed zero: five moves, all four quotas. No zero quota or
  # recursive generation in the exceptional case of eight rejected boards.
  s.board=[3,2,2,1,1,3, 1,1,3,3,0,3, 3,1,1,3,1,2, 3,3,0,1,0,3, 1,0,2,0,3,3]
  s.seed=631416347;s.quota=[9,6,6,6];s.par=5
 s.limit=clampi(s.par+4,8,LIMIT)
 s.moves=s.limit
 s.initial=_snapshot(s)
 return s

static func tick(s:Dictionary,dt:float)->void:
 if s.fx.is_empty():return
 s.time+=minf(dt,.1)
 if s.time>=s.fx[0].duration:
  s.time-=s.fx[0].duration
  s.fx.pop_front()
  if s.fx.is_empty():s.time=0.

static func turn(s:Dictionary,i:int)->void:
 if s.done or i<0:return
 if i==32 and complete(s):s.done=true;return
 if not s.fx.is_empty():return
 if i==31 and not s.undo.is_empty() and s.undo_left>0:
  s.merge(s.undo.duplicate(true),true)
  s.undo={};s.undo_left-=1;s.selected=-1;s.hint=[]
  s.note="Отменено: возвращены и посылки, и ход. Следующие коробки те же."
  return
 if complete(s):return
 if s.moves==0:
  if i==33:
   s.merge(s.initial.duplicate(true),true)
   s.undo={};s.undo_left=1;s.selected=-1;s.hint=[];s.hints=0;s.note=START
  return
 if i==30:
  s.hint=hint(s);s.hints+=1;s.selected=-1
  s.note="Меняй две подсвеченные посылки. Подсказка не расходует ход."
  return
 if i>=N:return
 s.hint=[]
 if s.selected==i:s.selected=-1;return
 var other:int=s.selected
 if other<0 or absi(i%W-other%W)+absi(int(i/W)-int(other/W))!=1:
  s.selected=i;s.note="Теперь соседняя коробка: вверх, вниз, влево или вправо.";return
 s.selected=-1;s.time=0.
 if not legal(s.board,other,i):
  s.fx=[{"phase":"bounce","before":s.board.duplicate(),"a":other,"b":i,"duration":.23}]
  s.note="Здесь не выйдет ряда. Ход не потрачен."
  return
 s.undo=_snapshot(s)
 _resolve(s,other,i,true)

static func _draw_parcel(canvas:Control,p:Vector2,c:int,selected:bool)->void:
 var edge:=Color(INK[c])
 var rect:=Rect2(p,Vector2(67.,65.))
 canvas.draw_rect(rect,Color(SWATCH[c]))
 canvas.draw_rect(rect.grow(-1),GOLD if selected else edge, false,3. if selected else 1.)
 canvas.draw_rect(Rect2(p+Vector2(25,2),Vector2(17,61)),Color(1.,.95,.7,.12))
 canvas.draw_rect(Rect2(p+Vector2(3,14),Vector2(61,1.8)),edge)
 for j in c+1:canvas.draw_rect(Rect2(p+Vector2(8+j*6,7),Vector2(3,5)),edge)
 canvas.draw_rect(Rect2(p+Vector2(13,20),Vector2(41,36)),Color("fcf4d8"))
 canvas.draw_string(ThemeDB.fallback_font,p+Vector2(13,48),CODE[c],HORIZONTAL_ALIGNMENT_CENTER,41,23,Color("193337"))

static func _xy(i:int)->Vector2:
 return Vector2(26+(i%W)*PITCH,88+int(i/W)*PITCH)

static func animate(s:Dictionary,canvas:Control)->void:
 var fx:Dictionary={} if s.fx.is_empty() else s.fx[0]
 var kind:String=fx.get("phase","")
 var t:=clampf(s.time/float(fx.get("duration",1.)),0.,1.)
 var board:Array=s.board if kind.is_empty() else fx.before
 if kind=="drop" and t>=.31:board=fx.after
 for i in N:
  var p:=_xy(i)
  if kind in ["swap","bounce"] and i in [fx.a,fx.b]:
   var target:=_xy(fx.a if i==fx.b else fx.b)
   p=p.lerp(target,sin(PI*t)*.72 if kind=="bounce" else smoothstep(0.,1.,t))
  if kind=="drop":
   if t<.31 and i in fx.burst:
    canvas.draw_rect(Rect2(p,Vector2(67,65)).grow(-t*95.),GOLD);continue
   if t>=.31:
    p.y-=float(fx.fall[i])*PITCH*(1.-smoothstep(.31,1.,t))
    if p.y<83.:continue
  _draw_parcel(canvas,p,board[i],i==s.selected or i in s.hint)
 if kind=="drop":
  canvas.draw_string(ThemeDB.fallback_font,Vector2(861,132),"×"+str(fx.chain),HORIZONTAL_ALIGNMENT_CENTER,64,28,GOLD)

static func draw(s:Dictionary,ui)->void:
 for i in N:
  var p:=_xy(i)
  var cell:Button=ui.button(p.x,p.y,67,"",ui.board.action.bind(i),s.moves>0 and not complete(s),65)
  cell.tooltip_text=NAMES[s.board[i]]
  for style in ["normal","hover","pressed","disabled","focus"]:cell.add_theme_stylebox_override(style,StyleBoxEmpty.new())
 ui.word(489,83,345,41,"Ходов %d / %d     •     %d очков"%[s.moves,s.limit,s.points],20,GOLD)
 ui.word(489,123,340,38,"Всё готово" if complete(s) else "Осталось отправить: %d"%left(s),18,GREEN)
 for k in 4:
  var y:=170.+k*47.
  var actual:int=mini(s.quota[k],s.sent[k])
  var tone:=Color(INK[k])
  ui.tile(489,y,34,32,SWATCH[k]);ui.word(498,y,32,32,CODE[k],18,PAPER)
  ui.word(540,y,127,33,NAMES[k],18,tone)
  ui.tile(671,y+11,166,10,"254443")
  ui.tile(671,y+11,166.*actual/s.quota[k],10,tone)
  ui.word(856,y,80,33,"%d / %d"%[actual,s.quota[k]],17,PAPER)
 if complete(s):
  var rank:="Мастер" if s.hints==0 and s.limit-s.moves<=s.par else "Сортировщик"
  ui.button(488,368,440,rank+"  •  Отгрузить",ui.board.action.bind(32),true,65)
 else:
  if s.moves==0:ui.button(488,368,212,"Переиграть",ui.board.action.bind(33),true,64)
  else:ui.button(488,368,212,"Подсказка",ui.board.action.bind(30),true,64)
  ui.button(710,368,218,"Отмена · "+str(s.undo_left),ui.board.action.bind(31),not s.undo.is_empty() and s.undo_left>0,64)
