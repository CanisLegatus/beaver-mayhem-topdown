extends RefCounted
## Pure FreeCell rules. Tableau 0–7, free cells 8–11, homes 12–15.
const SHAPES=["♠","♥","♣","♦"]
const RANKS=["A","2","3","4","5","6","7","8","9","10","J","Q","K"]
const CAPACITIES=[7,7,7,7,6,6,6,6]
const UNDO_MAX=96
const SHUFFLED_BANK=preload("res://scripts/jobs/freecell_bank_r15.gd")
const CARD_ALPHABET="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
const SHUFFLED_DEAL_KIND="shuffle_r15"

static func rank(card:int)->int:return card%13+1
static func suit(card:int)->int:return card/13
static func red(card:int)->bool:return (suit(card)&1)==1
static func face(card:int)->String:return RANKS[rank(card)-1]+SHAPES[suit(card)]
static func follows(under:int, card:int, level:=0)->bool:
 return rank(under)==rank(card)+1 and (suit(under)==suit(card) if level==2 else red(under)!=red(card))

static func free_cells(s:Dictionary)->int:return 3 if s.get("level",0)==1 else 4

static func undealt(variant:int)->Dictionary:
 var s:=empty_state(variant)
 s.dealt=false
 s.level=0
 return s

static func empty_state(variant:int)->Dictionary:
 var cols:Array=[]
 for i in range(8):cols.append([])
 return {"version":1,"variant":variant,"cols":cols,"free":[-1,-1,-1,-1],"home":[0,0,0,0],"moves":0,"undo":[],"done":false}

static func create(variant:int)->Dictionary:return certified_deal(variant).state

static func challenge_profile(s:Dictionary)->Vector2i:
 # Opening aces and the count of physical blockers above all four.
 # This measures opening layout, not a purported optimal solver length.
 var open:=0
 var depth:=0
 for col:Array in s.cols:
  for i in col.size():
   if rank(col[i])!=1:continue
   var behind:=col.size()-1-i
   open+=int(behind==0);depth+=behind
 return Vector2i(open,depth)

## New guard deals are actual random shuffles solved offline, not dealt out
## of the completed foundations. Serial zero retains the legacy/day-job deal
## so old callers and saved-state compatibility remain unchanged.
static func certified_deal(variant:int, level:=0, serial:=0)->Dictionary:
 if serial<=0:return _legacy_certified_deal(variant,level,serial)
 return _guard_shuffled_deal(variant,clampi(level,0,2),serial)

## Reconstruct the exact pre-move deal, without rolling a new serial or
## touching the saved night/payroll. Old in-progress shifts had no marker.
static func same_guard_deal(s:Dictionary,serial:int)->Dictionary:
 if serial<=0 or not s.get("dealt",true) or s.get("done",false) or not valid(s):return {}
 var level:=int(s.get("level",0))
 if s.get("deal_kind","")==SHUFFLED_DEAL_KIND:
  return _guard_shuffled_deal(int(s.variant),level,serial).state
 return _legacy_certified_deal(int(s.variant),level,serial).state

static func _legacy_certified_deal(variant:int,level:int,serial:int)->Dictionary:
 # The old deterministic generator is retained only for old active boards
 # and existing day-job callers. A retry of a pre-R15 deck must not reroll.
 var best:=_build_deal(variant,level,serial,0)
 if serial==0 or level==0:return best
 var opening:=challenge_profile(best.state)
 for i in range(1,7):
  if opening.x<=(1 if level==2 else 2) and opening.y>=(8 if level==2 else 5):break
  var candidate:=_build_deal(variant,level,serial,i)
  var shape:=challenge_profile(candidate.state)
  if shape.y-3*shape.x<=opening.y-3*opening.x:continue
  best=candidate;opening=shape
 return best

static func _shuffle_with(rng:RandomNumberGenerator,values:Array)->void:
 for i in range(values.size()-1,0,-1):
  var j:=rng.randi_range(0,i)
  var old:Variant=values[i]
  values[i]=values[j];values[j]=old

static func _guard_shuffled_deal(variant:int,level:int,serial:int)->Dictionary:
 var bank:Array=SHUFFLED_BANK.LEVELS[level]
 # Use each base deck once per bank cycle instead of drawing with replacement.
 # Physical shifts get a deterministic rotation; suit/column permutations add
 # variety without affecting the certified move graph or changing payout rules.
 var row:Array=bank[posmod(hash(["guard-shuffle-bank-r15",variant,level])+serial-1,bank.size())]
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard-shuffle-symmetry-r15",variant,level,serial])
 var first:Array=[0,1,2,3];var last:Array=[4,5,6,7]
 _shuffle_with(rng,first);_shuffle_with(rng,last)
 var columns:Array=first+last
 var suits:Array=[0,1,2,3]
 if level==2:
  _shuffle_with(rng,suits)
 else:
  # Any color-preserving or color-swapping bijection preserves normal rules.
  var black:Array=[0,2];var red_suits:Array=[1,3]
  _shuffle_with(rng,black);_shuffle_with(rng,red_suits)
  if rng.randi_range(0,1)==1:
   var old:Array=black;black=red_suits;red_suits=old
  suits=[black[0],red_suits[0],black[1],red_suits[1]]
 var state:=empty_state(variant)
 state.level=level;state.dealt=true;state.deal_kind=SHUFFLED_DEAL_KIND
 var encoded:String=row[0]
 var at:=0
 for src in 8:
  var dst:int=columns[src]
  for i in CAPACITIES[src]:
   var card:=CARD_ALPHABET.find(encoded[at])
   state.cols[dst].append(int(suits[suit(card)])*13+rank(card)-1)
   at+=1
 var solution:Array=[]
 var proof:String=row[1]
 for i in range(0,proof.length(),3):
  var src:=proof.unicode_at(i)-65
  var index:=proof.unicode_at(i+1)-65
  var dst:=proof.unicode_at(i+2)-65
  solution.append([columns[src] if src<8 else src,index,columns[dst] if dst<8 else 12+int(suits[dst-12]) if dst>=12 else dst])
 return {"state":state,"solution":solution,"exchanges":row[2],"peak_cells":row[3]}

static func _build_deal(variant:int, level:int, serial:int, attempt:int)->Dictionary:
 # Start with the completed homes and make inverse legal moves. Recording
 # the inverses while dealing is a compact proof this isn't an arbitrary shuffle.
 var s:=empty_state(variant)
 if serial>0:
  s.level=level;s.dealt=true
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard-freecell-v1",variant]) if serial==0 else hash(["guard-freecell-r9",variant,level,serial]) if attempt==0 else hash(["guard-freecell-r9",variant,level,serial,attempt])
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
    var supported:bool=not s.cols[c].is_empty() and follows(s.cols[c].back(),card,level)
    var score:float=rng.randf()*3.5+(2.2 if supported else 0.0)-s.cols[c].size()*.44
    if serial>0 and level>0:
     score+=(5. if level==2 else 3.) if supported and rank(card)==1 else 0.
     score+=float(13-int(remaining[family]))*(.26 if level==2 else .14)
    candidates.append({"c":c,"family":family,"card":card,"score":score})
  candidates.sort_custom(func(a,b):return a.score>b.score)
  var pick:Dictionary=candidates[0]
  remaining[pick.family]-=1
  s.cols[pick.c].append(pick.card)
  reverse_moves.append([pick.c,s.cols[pick.c].size()-1,12+pick.family])
  if serial>0 and n>=7 and n<49 and n%2==1:
   # The two tableaux may be mismatched NOW; reversing this move sends a
   # single blocker back to its legal support, as proved below.
   var transfers:Array=[]
   for src in 8:
    if s.cols[src].size()<2 or not follows(s.cols[src][-2],s.cols[src][-1],level):continue
    for dst in 8:
     if src==dst or s.cols[dst].is_empty() or s.cols[dst].size()>=CAPACITIES[dst]:continue
     if not follows(s.cols[dst][-1],s.cols[src][-1],level):transfers.append([src,dst])
   if not transfers.is_empty():
    var route:Array=transfers[rng.randi_range(0,transfers.size()-1)]
    var card:int=s.cols[route[0]].pop_back()
    s.cols[route[1]].append(card)
    reverse_moves.append([route[1],s.cols[route[1]].size()-1,route[0]])
    swaps+=1
   continue
  if n<12 or n%4!=3 or swaps>=7:continue
  if serial>0:continue
  # Exchange two supported top cards via an empty cell. The deal may
  # temporarily bury these transfers under later cards; the inverse stays legal.
  var pairable:Array=[]
  for c in range(8):
   var col:Array=s.cols[c]
   if col.size()>=2 and follows(col[-2],col[-1],level):pairable.append(c)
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
 if serial>0 and level>0:swaps+=_bury_supported_tails(s,level,reverse_moves)
 reverse_moves.reverse()
 return {"state":s,"solution":reverse_moves,"exchanges":swaps}

static func _bury_supported_tails(s:Dictionary,level:int,proof:Array)->int:
 # After all 52 are dealt, break convenient runs instead of exposing most
 # aces. An inverse move can pull a supported card out to a spare cell.
 # Put the displaced run back in reversed order; both directions are included
 # in the certificate. No extra cell is used and column heights are unchanged.
 var eligible:Array=[]
 for index in 8:
  var col:Array=s.cols[index]
  var size:=col.size()
  var count:=0
  for i in range(size-1,maxi(-1,size-free_cells(s)-1),-1):
   if i>0 and not follows(col[i-1],col[i],level):break
   count+=1
  if count>=2:
   eligible.append([int(rank(col.back())==1),count,index])
 eligible.sort_custom(func(a,b):return a[0]>b[0] if a[0]!=b[0] else a[1]>b[1])
 var changed:=0
 for row:Array in eligible:
  if changed>=3 and level==1 and row[0]==0:break
  var c:int=row[2]
  var take:int=row[1]
  var col:Array=s.cols[c]
  var displaced:Array=[]
  for i in take:
   displaced.append(col.pop_back())
   proof.append([8+i,0,c])
  for i in take:
   col.append(displaced[i])
   proof.append([c,col.size()-1,8+i])
  changed+=1
 return changed

static func count_home(s:Dictionary)->int:
 var n:=0
 for x:int in s.home:n+=x
 return n

static func valid_board(s:Dictionary)->bool:
 if not s.get("cols") is Array or s.cols.size()!=8 or not s.get("free") is Array or s.free.size()!=4 or not s.get("home") is Array or s.home.size()!=4:return false
 if not s.get("moves") is int or s.moves<0 or not s.get("done") is bool:return false
 if s.has("level") and (not s.level is int or s.level not in [0,1,2]):return false
 if s.has("deal_kind") and s.deal_kind!=SHUFFLED_DEAL_KIND:return false
 if s.has("dealt") and not s.dealt is bool:return false
 if not s.get("dealt",true):
  return s.moves==0 and not s.done and s.cols.all(func(col):return col is Array and col.is_empty()) and s.free==[-1,-1,-1,-1] and s.home==[0,0,0,0]
 if free_cells(s)<4 and s.free[3]!=-1:return false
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
  if not before is Dictionary or not valid_board(before) or before.done or before.moves!=prior-1 or before.get("level",0)!=s.get("level",0) or before.get("dealt",true)!=s.get("dealt",true) or before.get("deal_kind","")!=s.get("deal_kind",""):return false
  prior=before.moves
 return true

static func selection(s:Dictionary,source:int,index:int)->Array:
 if source<0 or source>=8+free_cells(s) or not s.get("dealt",true):return []
 if source>=8:return [s.free[source-8]] if s.free[source-8]>=0 and index==0 else []
 var col:Array=s.cols[source]
 if index<0 or index>=col.size():return []
 for i in range(index,col.size()-1):
  if not follows(col[i],col[i+1],int(s.get("level",0))):return []
 return col.slice(index)

static func capacity(s:Dictionary,dst:int)->int:
 var empty_cols:=0
 var free_count:=0
 for i in range(8):
  if i!=dst and s.cols[i].is_empty():empty_cols+=1
 for i in free_cells(s):
  if s.free[i]<0:free_count+=1
 return (1+free_count)*(1<<empty_cols)

static func error(s:Dictionary,source:int,index:int,dst:int)->String:
 if s.done:return "Эта партия уже выиграна."
 if not s.get("dealt",true):return "Сначала выбери новый расклад."
 if source==dst or dst<0 or dst>=16:return "Выбери другое место."
 var cards:=selection(s,source,index)
 if cards.is_empty():return "Выбирай крайнюю карту или цепочку по масти." if s.get("level",0)==2 else "Выбирай крайнюю карту или чередующуюся цепочку."
 var v:int=cards[0]
 if dst>=12:
  if cards.size()!=1:return "В дом кладут по одной карте."
  if suit(v)!=dst-12:return "В доме должна быть та же масть."
  if rank(v)!=s.home[dst-12]+1:return "В доме порядок от туза до короля."
 elif dst>=8:
  if dst>=8+free_cells(s):return "В этой сложности ячейка закрыта."
  if cards.size()!=1:return "В свободной ячейке помещается одна карта."
  if s.free[dst-8]>=0:return "Эта свободная ячейка занята."
 else:
  if not s.cols[dst].is_empty() and not follows(s.cols[dst].back(),v,int(s.get("level",0))):return "Нужна карта на ранг выше той же масти." if s.get("level",0)==2 else "Нужна карта на ранг выше и другого цвета."
  var limit:=capacity(s,dst)
  if cards.size()>limit:return "Можно перенести %d. Освободи ячейку или другой столбец."%limit
 return ""

static func snapshot(s:Dictionary)->Dictionary:
 var before:={"cols":s.cols.duplicate(true),"free":s.free.duplicate(),"home":s.home.duplicate(),"moves":s.moves,"done":s.done}
 if s.has("level"):before.level=s.level
 if s.has("dealt"):before.dealt=s.dealt
 if s.has("deal_kind"):before.deal_kind=s.deal_kind
 return before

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
