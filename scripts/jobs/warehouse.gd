extends RefCounted
## Compact, push-only Sokoban. Authored pack was searched offline via reverse
## pulls; each entry stores a legal push-optimal path and moves among those paths.
## Runtime deliberately checks only proven deadlocks and never searches puzzles.
## Boundaries: JSoko deadlock terminology; Taylor & Parberry reverse construction.
const W:=7
const H:=6
const HISTORY:=192
const DIRS = [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]
const LEGACY = [
 ["#######","#     #","# $ $ #","#  @  #","# . . #","#######"],
 ["#######","#.   .#","#  #  #","# $ $ #","#  @  #","#######"],
 ["#######","#  .  #","# $ # #","# #$  #","#@  . #","#######"],
 ["#######","#. #  #","#  $  #","# # $ #","# @  .#","#######"]
]
const PACK = [
 [["#######", "# # @ #", "#. $$ #", "#  #. #", "##  # #", "#######"], 3, 3, "300"],
 [["#######", "#  .  #", "##   ##", "#  $###", "# . $@#", "#######"], 4, 4, "0011"],
 [["#######", "##    #", "#@$  .#", "##  $ #", "##.   #", "#######"], 6, 8, "22232300"],
 [["#######", "# .   #", "#     #", "#  #$ #", "#@$  .#", "#######"], 7, 9, "222112100"],
 [["#######", "# #   #", "#    .#", "# $ # #", "#.  $@#", "#######"], 7, 9, "000101222"],
 [["#######", "#    .#", "#.  # #", "# $$# #", "#@$ . #", "#######"], 8, 10, "2132110122"],
 [["#######", "#.  . #", "#     #", "#  $$ #", "#@$  .#", "#######"], 9, 12, "221321100301"],
 [["#######", "#+$   #", "# $$  #", "#  .###", "#   . #", "#######"], 10, 15, "223221000330322"],
 [["#######", "#    .#", "#    .#", "# $$# #", "#.  $@#", "#######"], 11, 16, "0013011220001222"],
 [["#######", "#. #@ #", "# $ $ #", "#$    #", "#.   .#", "#######"], 12, 21, "303030112221233000103"],
 [["#######", "#   $+#", "#  $$ #", "#.   ##", "##.#  #", "#######"], 12, 23, "00312230300101222301033"],
 [["#######", "#. # .#", "#.$$  #", "#@$   #", "#  #  #", "#######"], 13, 26, "22001123230301122323211000"],
 [["#######", "#    .#", "##   .#", "# $$# #", "#+$   #", "#######"], 13, 27, "221133001211223233000210122"],
 [["#######", "# .  ##", "# $   #", "###$ .#", "#+$   #", "#######"], 14, 31, "2212110310032212323300021132110"],
 [["#######", "#.##  #", "# $ $ #", "#   $+#", "#. ####", "#######"], 14, 31, "0003011232221103230001031222123"],
 [["#######", "#.   .#", "#.#   #", "#$$$  #", "#+$   #", "#######"], 15, 28, "2213001221223300012232110100"],
 [["#######", "#.$   #", "# #$  #", "#+$  .#", "##. $ #", "#######"], 15, 29, "22001122322330012121000232300"],
 [["#######", "#   $+#", "#  $$##", "#   $.#", "#..   #", "#######"], 16, 31, "0030332132210001031122230103322"],
 [["#######", "#. .  #", "#$$$  #", "#+$   #", "#. #  #", "#######"], 16, 35, "22130012123223301001032222110323000"],
 [["#######", "#   $+#", "#   $$#", "#.# $.#", "#.#   #", "#######"], 16, 37, "0230001033122332210301211230001031222"],
 [["#######", "#. @..#", "#$$$ ##", "#   # #", "#  $. #", "#######"], 16, 44, "31003233011212230103033221101220030323211012"],
 [["#######", "#. $.##", "#. $$ #", "#@$   #", "#.#   #", "#######"], 17, 40, "2232210001123003223221100030122332121000"],
 [["#######", "# . $@#", "#  $$.#", "# $  .#", "# #  .#", "#######"], 18, 46, "0032123000012232230301210100332221210033001222"],
 [["#######", "#+$   #", "# $ #.#", "# $$  #", "## .. #", "#######"], 18, 46, "2233110033232122301211000303222321000320111233"]
]
const COUNT = 24

static func build(n:int,level:int=-1)->Dictionary:
 var chosen:=posmod(n,COUNT) if level<0 else clampi(level,0,COUNT-1)
 var level_data:Array=PACK[chosen]
 var s:=_read(level_data[0])
 s.level=chosen
 s.level_count=COUNT
 s.rank=1 if chosen<5 else 2 if chosen<15 else 3
 s.par_pushes=level_data[1]
 s.par_steps=level_data[2]
 s.stats_complete=true
 s.note="Доставь все ящики на платформы. Толкать можно по одному; тянуть нельзя."
 return s

static func _read(rows:Array,mirror_x:=false,mirror_y:=false)->Dictionary:
 var s:Dictionary={"walls":[],"goals":[],"boxes":[],"hero":Vector2i.ZERO,"undo":[],
  "steps":0,"pushes":0,"stuck":false,"bad_cells":[],"medal":0,"stats_complete":false,
  "level":-1,"rank":1,"level_count":COUNT,"par_pushes":0,"par_steps":0,"note":""}
 for y in H:
  var row:String=rows[y]
  for x in W:
   var p:=Vector2i(W-1-x if mirror_x else x,H-1-y if mirror_y else y)
   var ch:=row[x]
   if ch=="#":s.walls.append(p)
   if ch in [".","*","+"]:s.goals.append(p)
   if ch in ["$","*"]:s.boxes.append(p)
   if ch in ["@","+"]:s.hero=p
 _terrain(s)
 return s

static func _inside(p:Vector2i)->bool:
 return p.x>=0 and p.x<W and p.y>=0 and p.y<H

static func _tile(p:Vector2i)->int:
 return p.x+W*p.y

static func _floor(mask:int,p:Vector2i)->bool:
 return _inside(p) and bool(mask&(1<<_tile(p)))

static func _layout_mask(points:Array)->int:
 var bits:=0
 for p:Vector2i in points:bits|=1<<_tile(p)
 return bits

static func _terrain(s:Dictionary)->void:
 var floor_mask:=((1<<(W*H))-1)^_layout_mask(s.walls)
 s.floor_mask=floor_mask
 s.goal_mask=_layout_mask(s.goals)
 # For each platform, mark every square from which a single freely moving
 # crate could reach it. Other boxes are ignored, so these checks cannot
 # discard a solvable state on the strength of limited search.
 var paths:Array[int]=[]
 paths.resize(W*H)
 paths.fill(0)
 for j in s.goals.size():
  var goal:Vector2i=s.goals[j]
  var mark:int=1<<j
  var q:Array[Vector2i]=[goal]
  paths[_tile(goal)]|=mark
  var i:=0
  while i<q.size():
   var p:=q[i];i+=1
   for d:Vector2i in DIRS:
    var prior:=p-d
    if not _floor(floor_mask,prior) or not _floor(floor_mask,prior-d):continue
    var cell:=_tile(prior)
    if paths[cell]&mark:continue
    paths[cell]|=mark
    q.append(prior)
 s.routes=paths

static func done(state:Dictionary)->bool:
 var boxes:Array=state.get("boxes",[])
 var goals:Array=state.get("goals",[])
 if boxes.is_empty() or boxes.size()!=goals.size():return false
 for p in boxes:
  if p not in goals:return false
 return true

static func _fail(state:Dictionary,note:String,tiles:Array)->void:
 state.stuck=true
 state.note=note+" Отмени ход."
 state.bad_cells=tiles

static func _analyze(state:Dictionary,moved:=Vector2i(-1,-1))->void:
 state.stuck=false
 state.bad_cells=[]
 if done(state):return
 var floor_mask:int=state.floor_mask
 var target_mask:int=state.goal_mask
 var routes:Array=state.routes
 var options:Array[int]=[]
 var boxes:Array=state.boxes
 var box_mask:=_layout_mask(boxes)
 for p:Vector2i in boxes:
  var options_here:=int(routes[_tile(p)])
  if options_here==0:
   _fail(state,"Ящик на клетке, с которой недостижима ни одна платформа.",[p])
   return
  options.append(options_here)
 # A two-by-two block full of walls/crates is permanently frozen. It is
 # only a deadlock if at least one of its crates is off its platform.
 for probe:Vector2i in ([moved] if _inside(moved) else boxes):
  for ox in [-1,0]:
   for oy in [-1,0]:
    var tl:=probe+Vector2i(ox,oy)
    if not _inside(tl) or not _inside(tl+Vector2i.ONE):continue
    var square:=1<<_tile(tl)
    var mask:=square|(square<<1)|(square<<W)|(square<<(W+1))
    if (mask&floor_mask&~box_mask)==0 and bool(mask&box_mask&~target_mask):
     var trapped:Array[Vector2i]=[]
     for p:Vector2i in boxes:
      if mask&(1<<_tile(p)):trapped.append(p)
     _fail(state,"Ящики и стены заперли друг друга.",trapped)
     return
 # Hall's condition. Up to four groups of 4-bit entries; at most 15 tiny
 # subsets. A valid push cannot require a large runtime search.
 var count:=options.size()
 for group in range(1,1<<count):
  var reachable:=0;var required:=0
  for i in count:
   if group&(1<<i):
    reachable|=options[i];required+=1
  var available:=0
  while reachable:
   reachable&=reachable-1
   available+=1
  if available<required:
   var crowded:Array[Vector2i]=[]
   for i in count:
    if group&(1<<i):crowded.append(boxes[i])
   _fail(state,"Два или больше ящиков претендуют на одни платформы.",crowded)
   return

static func step(state:Dictionary,dir:int)->void:
 if dir==4:
  if not state.undo.is_empty():
   var entry:Array=state.undo.pop_back()
   state.hero=entry[0]
   state.boxes=entry[1]
   state.pushes=int(entry[2]) if entry.size()>2 else maxi(0,int(state.get("pushes",0))-1)
   state.steps-=1
   state.stuck=false
   state.bad_cells=[]
   state.medal=0
   state.note="Последний ход отменён."
  return
 if dir<0 or dir>=4 or state.stuck or done(state):return
 var to:Vector2i=state.hero+DIRS[dir]
 if not _floor(int(state.floor_mask),to):return
 var j:int=state.boxes.find(to)
 var dest:Vector2i=to+DIRS[dir]
 if j>=0 and (not _floor(int(state.floor_mask),dest) or dest in state.boxes):return
 if state.undo.size()>=HISTORY:state.undo.pop_front()
 state.undo.append([state.hero,state.boxes.duplicate(),int(state.pushes)])
 state.hero=to
 state.steps+=1
 state.note=""
 if j>=0:
  state.boxes[j]=dest
  state.pushes+=1
  if done(state):
   state.medal=medal(state)
   state.note=summary(state)
  else:_analyze(state,dest)

static func medal(s:Dictionary)->int:
 if not done(s):return 0
 if int(s.get("par_pushes",0))<=0:return 1
 if s.pushes==s.par_pushes and s.steps<=s.par_steps:return 3
 return 2 if s.pushes<=s.par_pushes+2 else 1

static func summary(s:Dictionary)->String:
 var base:="Платформы загружены: %d. Ходов: %d."%[s.boxes.size(),s.steps]
 if not bool(s.get("stats_complete",false)):return base
 var record:=" Толчков: %d."%s.pushes
 if int(s.get("par_pushes",0))>0:record+=" Пар: %d толч. / %d ход."%[s.par_pushes,s.par_steps]
 return base+record

static func _validate_position(s:Dictionary,hero:Variant,boxes:Variant)->bool:
 if not hero is Vector2i or not boxes is Array or boxes.size()!=s.goals.size():return false
 if not _floor(s.floor_mask,hero) or hero in boxes:return false
 var occupied:=0
 for p:Variant in boxes:
  if not p is Vector2i or not _floor(s.floor_mask,p):return false
  var bit:=1<<_tile(p)
  if occupied&bit:return false
  occupied|=bit
 return true

static func valid_saved(state:Dictionary,n:int)->bool:
 if not state.get("steps") is int or int(state.steps)<0:return false
 if not state.get("undo") is Array or state.undo.size()>HISTORY or state.undo.size()>int(state.steps):return false
 var level:Variant=state.get("level",-1)
 if not level is int or level<-1 or level>=COUNT:return false
 var fresh:=build(n,level) if level>=0 else _read(LEGACY[posmod(n,LEGACY.size())],bool(n&4),bool(n&8))
 if state.get("walls")!=fresh.walls or state.get("goals")!=fresh.goals:return false
 if not _validate_position(fresh,state.get("hero"),state.get("boxes")) or done(state):return false
 var previous:=0
 for move:Variant in state.undo:
  if not move is Array or move.size()<2 or move.size()>3 or not _validate_position(fresh,move[0],move[1]):return false
  if move.size()==3:
   if not move[2] is int or move[2]<previous or move[2]>int(state.steps):return false
   previous=move[2]
 var pushes:Variant=state.get("pushes",0)
 if not pushes is int or pushes<previous or pushes>state.steps:return false
 # Normalize derived fields, also allowing a game saved on the old loader.
 for tag:String in ["level","level_count","rank","par_pushes","par_steps","floor_mask","goal_mask","routes","stats_complete"]:
  state[tag]=fresh[tag]
 state.pushes=pushes
 state.medal=0
 state.note=str(state.get("note",""))
 _analyze(state)
 return true

static func solution(state:Dictionary)->Array[int]:
 ## Return a certified path from the opening, or the remainder if the
 ## player is at a position on that path. Never solve a search in the UI.
 var level:=int(state.get("level",-1))
 if level<0 or level>=COUNT:return []
 var s:=build(level,level)
 var trace:String=PACK[level][3]
 for i in trace.length()+1:
  if state.hero==s.hero and _layout_mask(state.boxes)==_layout_mask(s.boxes):
   var path:Array[int]=[]
   for chara:String in trace.substr(i):path.append(int(chara))
   return path
  if i<trace.length():step(s,int(trace[i]))
 return []
