extends RefCounted
## Pure FreeCell rules. Tableau 0–7, free cells 8–11, homes 12–15.
const SHAPES=["♠","♥","♣","♦"]
const RANKS=["A","2","3","4","5","6","7","8","9","10","J","Q","K"]
const CAPACITIES=[7,7,7,7,6,6,6,6]
const UNDO_MAX=96

static func rank(card:int)->int:return card%13+1
static func suit(card:int)->int:return card/13
static func red(card:int)->bool:return (suit(card)&1)==1
static func face(card:int)->String:return RANKS[rank(card)-1]+SHAPES[suit(card)]
static func follows(under:int, card:int)->bool:
 return rank(under)==rank(card)+1 and red(under)!=red(card)

static func empty_state(variant:int)->Dictionary:
 var cols:Array=[]
 for i in range(8):cols.append([])
 return {"version":1,"variant":variant,"cols":cols,"free":[-1,-1,-1,-1],"home":[0,0,0,0],"moves":0,"undo":[],"done":false}

static func create(variant:int)->Dictionary:return certified_deal(variant).state

static func certified_deal(variant:int)->Dictionary:
 # Start with the completed homes and make inverse legal moves. Recording
 # the inverses while dealing is a compact proof this isn't an arbitrary shuffle.
 var s:=empty_state(variant)
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard-freecell-v1",variant])
 var remaining:Array=[13,13,13,13]
 var reverse_moves:Array=[]
 var swaps:=0
 for n in range(52):
  var candidates:Array=[]
  for c in range(8):
   if s.cols[c].size()>=CAPACITIES[c]:continue
   for family in range(4):
    if remaining[family]<=0:continue
    var card:int=family*13+remaining[family]-1
    var supported:bool=not s.cols[c].is_empty() and follows(s.cols[c].back(),card)
    candidates.append({"c":c,"family":family,"card":card,"score":rng.randf()*3.5+(2.2 if supported else 0.0)-s.cols[c].size()*.44})
  candidates.sort_custom(func(a,b):return a.score>b.score)
  var pick:Dictionary=candidates[0]
  remaining[pick.family]-=1
  s.cols[pick.c].append(pick.card)
  reverse_moves.append([pick.c,s.cols[pick.c].size()-1,12+pick.family])
  if n<12 or n%4!=3 or swaps>=7:continue
  # Exchange two supported top cards via an empty cell. The deal may
  # temporarily bury these transfers under later cards; the inverse stays legal.
  var pairable:Array=[]
  for c in range(8):
   var col:Array=s.cols[c]
   if col.size()>=2 and follows(col[-2],col[-1]):pairable.append(c)
  if pairable.size()<2:continue
  var a:int=pairable.pop_at(rng.randi_range(0,pairable.size()-1))
  var b:int=pairable[rng.randi_range(0,pairable.size()-1)]
  var ia:int=s.cols[a].size()-1
  var ib:int=s.cols[b].size()-1
  if rank(s.cols[a][ia])==rank(s.cols[b][ib]) and red(s.cols[a][ia])==red(s.cols[b][ib]):continue
  var temp:int=s.cols[a][ia]
  s.cols[a][ia]=s.cols[b][ib]
  s.cols[b][ib]=temp
  reverse_moves.append([8,0,a])
  reverse_moves.append([a,ia,b])
  reverse_moves.append([b,ib,8])
  swaps+=1
 reverse_moves.reverse()
 return {"state":s,"solution":reverse_moves,"exchanges":swaps}

static func count_home(s:Dictionary)->int:
 var n:=0
 for x:int in s.home:n+=x
 return n

static func valid_board(s:Dictionary)->bool:
 if not s.get("cols") is Array or s.cols.size()!=8 or not s.get("free") is Array or s.free.size()!=4 or not s.get("home") is Array or s.home.size()!=4:return false
 if not s.get("moves") is int or s.moves<0 or not s.get("done") is bool:return false
 var seen:Dictionary={}
 for y in range(4):
  var n=s.home[y]
  if not n is int or n<0 or n>13:return false
  for r in range(n):seen[y*13+r]=true
 for v in s.free:
  if not v is int or v< -1 or v>51:return false
  if v==-1:continue
  if seen.has(v):return false
  seen[v]=true
 for col in s.cols:
  if not col is Array or col.size()>52:return false
  for v in col:
   if not v is int or v<0 or v>51 or seen.has(v):return false
   seen[v]=true
 return seen.size()==52 and s.done==(count_home(s)==52)

static func valid(s:Variant)->bool:
 if not s is Dictionary or s.get("version")!=1 or not s.get("variant") is int or not s.get("undo") is Array or s.undo.size()>UNDO_MAX or not valid_board(s):return false
 var prior:int=s.moves
 for i in range(s.undo.size()-1,-1,-1):
  var before=s.undo[i]
  if not before is Dictionary or not valid_board(before) or before.done or before.moves!=prior-1:return false
  prior=before.moves
 return true

static func selection(s:Dictionary,source:int,index:int)->Array:
 if source<0 or source>=12:return []
 if source>=8:return [s.free[source-8]] if s.free[source-8]>=0 and index==0 else []
 var col:Array=s.cols[source]
 if index<0 or index>=col.size():return []
 for i in range(index,col.size()-1):
  if not follows(col[i],col[i+1]):return []
 return col.slice(index)

static func capacity(s:Dictionary,dst:int)->int:
 var empty_cols:=0
 var free_count:=0
 for i in range(8):
  if i!=dst and s.cols[i].is_empty():empty_cols+=1
 for v:int in s.free:
  if v<0:free_count+=1
 return (1+free_count)*(1<<empty_cols)

static func error(s:Dictionary,source:int,index:int,dst:int)->String:
 if s.done:return "Эта партия уже выиграна."
 if source==dst or dst<0 or dst>=16:return "Выбери другое место."
 var cards:=selection(s,source,index)
 if cards.is_empty():return "Выбирай крайнюю карту или чередующуюся цепочку."
 var v:int=cards[0]
 if dst>=12:
  if cards.size()!=1:return "В дом кладут по одной карте."
  if suit(v)!=dst-12:return "В доме должна быть та же масть."
  if rank(v)!=s.home[dst-12]+1:return "В доме порядок от туза до короля."
 elif dst>=8:
  if cards.size()!=1:return "В свободной ячейке помещается одна карта."
  if s.free[dst-8]>=0:return "Эта свободная ячейка занята."
 else:
  if not s.cols[dst].is_empty() and not follows(s.cols[dst].back(),v):return "Нужна карта на ранг выше и другого цвета."
  var limit:=capacity(s,dst)
  if cards.size()>limit:return "Можно перенести %d. Освободи ячейку или другой столбец."%limit
 return ""

static func snapshot(s:Dictionary)->Dictionary:
 return {"cols":s.cols.duplicate(true),"free":s.free.duplicate(),"home":s.home.duplicate(),"moves":s.moves,"done":s.done}

static func move(s:Dictionary,source:int,index:int,dst:int,record:=true)->Dictionary:
 var reason:=error(s,source,index,dst)
 if not reason.is_empty():return {"ok":false,"reason":reason}
 var cards:=selection(s,source,index)
 if record:
  if s.undo.size()==UNDO_MAX:s.undo.pop_front()
  s.undo.append(snapshot(s))
 if source<8:s.cols[source].resize(index)
 else:s.free[source-8]=-1
 if dst<8:s.cols[dst].append_array(cards)
 elif dst<12:s.free[dst-8]=cards[0]
 else:s.home[dst-12]+=1
 s.moves+=1;s.done=count_home(s)==52
 return {"ok":true,"cards":cards}

static func undo(s:Dictionary)->bool:
 if s.undo.is_empty():return false
 var prior:Dictionary=s.undo.pop_back()
 for key in ["cols","free","home","moves","done"]:s[key]=prior[key]
 return true

static func hint(s:Dictionary)->Array:
 # Give a legal option, not a promise that a mid-game position is solvable.
 # Avoid unnecessary free-cell use and don't suggest moving a whole pile to
 # an empty pile: that changes no tactical options.
 for dst in range(12,16):
  for src in range(12):
   var index:int=s.cols[src].size()-1 if src<8 else 0
   if index>=0 and error(s,src,index,dst).is_empty():return [src,index,dst]
 for step in [false,true]:
  for src in range(12):
   var end:int=s.cols[src].size() if src<8 else 1
   for index in range(end):
    for dst in range(12 if step else 8):
     if dst<8 and src<8 and index==0 and s.cols[dst].is_empty():continue
     if src>=8 and dst>=8:continue
     if error(s,src,index,dst).is_empty():return [src,index,dst]
 return []
