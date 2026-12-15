extends SceneTree
const Depot=preload("res://scripts/jobs/warehouse.gd")
const FULL:=42
const SCALE:=4096
const D:=[-1,-7,1,7]
var checks:=0
var failures:=0
var max_push_time:=0
var timing:Array[int]=[]
var pushes_timing:Array[int]=[]

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,description:String)->void:
 checks+=1
 if not ok:
  failures+=1
  if failures<24:printerr("FAIL warehouse: ",description)

func _cell(p:Vector2i)->int:return p.x+7*p.y

func _bits(positions:Array)->int:
 var m:=0
 for p:Vector2i in positions:m|=1<<_cell(p)
 return m

func _open(mask:int,i:int)->bool:return i>=0 and i<FULL and bool(mask&(1<<i))

func _sorted_xy(points:Array,swap:bool,sx:int,sy:int,offset:Vector2i)->Array[String]:
 var list:Array[String]=[]
 for p:Vector2i in points:
  var q:=Vector2i(sx*(p.y if swap else p.x),sy*(p.x if swap else p.y))-offset
  list.append("%d:%d"%[q.x,q.y])
 list.sort()
 return list

func _canonical(s:Dictionary,shape_only:=false)->String:
 var area:Array[Vector2i]=[]
 for i in FULL:
  var p:=Vector2i(i%7,int(float(i)/7.0))
  if p not in s.walls:area.append(p)
 var variants:Array[String]=[]
 for swap:bool in [false,true]:
  for sx:int in [-1,1]:
   for sy:int in [-1,1]:
    var offset:=Vector2i(99,99)
    for p:Vector2i in area:
     offset.x=mini(offset.x,sx*(p.y if swap else p.x))
     offset.y=mini(offset.y,sy*(p.x if swap else p.y))
    var key:=str(_sorted_xy(area,swap,sx,sy,offset))
    if not shape_only:key+="|"+str(_sorted_xy(s.boxes,swap,sx,sy,offset))+"|"+str(_sorted_xy(s.goals,swap,sx,sy,offset))
    variants.append(key)
 variants.sort()
 return variants[0]

func _push(heap:Array,row:Array)->void:
 var i:=heap.size()
 heap.append(row)
 while i>0:
  var parent:=int(float(i-1)/2.0)
  if heap[parent][0]<=row[0]:break
  heap[i]=heap[parent]
  i=parent
 heap[i]=row

func _pop(heap:Array)->Array:
 var result:Array=heap[0]
 var last:Array=heap.pop_back()
 if heap.is_empty():return result
 var i:=0
 while i*2+1<heap.size():
  var best:=i*2+1
  if best+1<heap.size() and heap[best+1][0]<heap[best][0]:best+=1
  if heap[best][0]>=last[0]:break
  heap[i]=heap[best]
  i=best
 heap[i]=last
 return result

func _optimal(s:Dictionary)->Vector2i:
 # Independent Dijkstra oracle. Runs only in this offline test; no original
 # map proof, static deadlock table or production movement are used.
 var floor_mask:=((1<<FULL)-1)^_bits(s.walls)
 var issued_mask:=_bits(s.boxes);var target_mask:=_bits(s.goals)
 var hero:=_cell(s.hero)
 var pending:Array=[[0,issued_mask,hero]]
 var seen:Dictionary={}
 while not pending.is_empty():
  var frame:=_pop(pending)
  var cost:=int(frame[0]);var bs:=int(frame[1]);var at:=int(frame[2])
  var state_id:=(bs<<6)|at
  if state_id in seen:continue
  if bs==target_mask:return Vector2i(int(float(cost)/float(SCALE)),cost%SCALE)
  seen[state_id]=true
  var dist:Array[int]=[]
  dist.resize(FULL);dist.fill(-1);dist[at]=0
  var q:Array[int]=[at]
  var j:=0
  while j<q.size():
   var p:=q[j];j+=1
   for d:int in D:
    var n:=p+d
    if not _open(floor_mask,n):continue
    if _open(bs,n):
     var dest:=n+d
     if not _open(floor_mask,dest) or _open(bs,dest):continue
     var box_mask:=bs^(1<<n)^(1<<dest)
     if not ((box_mask<<6)|n) in seen:_push(pending,[cost+SCALE+dist[p]+1,box_mask,n])
    elif dist[n]<0:
     dist[n]=dist[p]+1
     q.append(n)
 return Vector2i(-1,-1)

func _measure(s:Dictionary,dir:int)->void:
 var before:=int(s.pushes)
 var t:=Time.get_ticks_usec()
 Depot.step(s,dir)
 var cost:=int(Time.get_ticks_usec()-t)
 timing.append(cost)
 if int(s.pushes)>before:pushes_timing.append(cost)
 if cost>max_push_time:max_push_time=cost

func _run()->void:
 _check(Depot.COUNT==Depot.PACK.size() and Depot.COUNT>=20,"complete 24-map manifest")
 var seen:Dictionary={}
 var shape_set:Dictionary={}
 var courante:=0
 for level in Depot.COUNT:
  var d:=Depot.build(43891,level)
  var tile_mirror:=_canonical(d)
  var shape:=_canonical(d,true)
  _check(tile_mirror not in seen,"level %d is not a rotated or mirrored duplicate"%level)
  seen[tile_mirror]=true;shape_set[shape]=true
  _check(d.boxes.size()==d.goals.size() and d.boxes.size() in [2,3,4],"box count and target count agree")
  _check(not Depot.done(d) and not d.stuck,"starts unsolved and unblocked")
  _check(d.par_pushes>=courante,"difficulty ladder sorts by required pushes")
  courante=d.par_pushes
  _check(d.level==level and d==Depot.build(0,level),"explicit progression survives a different campaign seed")
  var par:=_optimal(d)
  _check(par==Vector2i(d.par_pushes,d.par_steps),"independent exact par %d, oracle %s"%[level,par])
  var solution:=Depot.solution(d)
  _check(not solution.is_empty() and solution.size()==d.par_steps,"stored solution matches move par")
  for i in solution.size():
   var action:int=solution[i]
   var start:Dictionary=d.duplicate(true)
   _measure(d,action)
   _check(d.steps==int(start.steps)+1 and not d.stuck,"reference never pushes into a false deadlock")
   if i==solution.size()/2:
    var blob:Dictionary=bytes_to_var(var_to_bytes(d))
    _check(Depot.valid_saved(blob,43891) and blob.hero==d.hero and blob.boxes==d.boxes and blob.pushes==d.pushes,"suspend and restore a partly solved shift")
    _measure(d,4)
    _check(d.steps==start.steps and d.pushes==start.pushes and d.hero==start.hero and d.boxes==start.boxes,"undo restores physical position and both counters")
    _measure(d,action)
  _check(Depot.done(d) and d.medal==3 and d.pushes==d.par_pushes and d.steps==d.par_steps,"proof finishes on advertised budgets")
  _check(not Depot.valid_saved(d,43891),"completed saved map cannot be paid twice")
  _check(not Depot.done(Depot.build(43891,level)),"restart restores the same unsolved board")
 _check(seen.size()>=24 and shape_set.size()>=15,"twenty-four layouts, at least fifteen distinct floor geometries")

 # Certified immovable non-goal square on the top wall.
 var dead:=Depot._read(["#######","#     #","#.    #","#  $  #","#  @  #","#######"])
 _measure(dead,1);_measure(dead,1)
 _check(dead.stuck and dead.bad_cells.has(Vector2i(3,1)) and not Depot.done(dead),"static reverse distance catches a non-corner dead square")
 _measure(dead,4)
 _check(not dead.stuck and dead.pushes==1 and dead.boxes[0]==Vector2i(3,2),"recover from dead square with one actual undo")
 var freeze:=Depot._read(["#######","# . . #","# $$  #","# $$  #","#.@.  #","#######"])
 Depot._analyze(freeze)
 _check(freeze.stuck and freeze.bad_cells.size()==4 and freeze.note.contains("заперли"),"2-by-2 freeze despite every crate having a valid solo route")
 var conflict:=Depot._read(["#######","#   . #","#$@   #","#     #","#*    #","#######"])
 Depot._analyze(conflict)
 _check(conflict.stuck and conflict.bad_cells.size()==2 and conflict.note.contains("претендуют"),"an occupied goal can be the only goal for another crate")
 var full:=Depot.build(0)
 var old:Dictionary=Depot._read(Depot.LEGACY[1],true,true)
 for field:String in ["pushes","par_steps","par_pushes","floor_mask","routes","goal_mask","level","medal","note","rank","stats_complete","level_count","bad_cells"]:
  old.erase(field)
 _check(Depot.valid_saved(old,13) and old.level==-1 and old.par_pushes==0,"legacy uncompleted map restores without claiming a new record")
 old.hero=Vector2i(-5,5)
 _check(not Depot.valid_saved(old,13),"illegal save coordinates rejected")
 var corrupt:=full.duplicate(true)
 corrupt.undo=[[Vector2i(-5,0),full.boxes,0]];corrupt.steps=1
 _check(not Depot.valid_saved(corrupt,0),"invalid undo positions cannot be restored")
 var random:=RandomNumberGenerator.new()
 random.seed=82117
 for i in 200:
  var test:=Depot.build(i)
  for j in 35:
   _measure(test,4 if test.stuck or Depot.done(test) else random.randi_range(0,4))
 timing.sort()
 pushes_timing.sort()
 var p95_pushes:=pushes_timing[int(pushes_timing.size()*.95)]
 print("Warehouse levels ",seen.size()," / floor geometries ",shape_set.size(),"; p95 all inputs ",timing[int(timing.size()*.95)],
  " us, accepted pushes ",p95_pushes," us; max ",max_push_time," us; ",timing.size()," input samples / ",pushes_timing.size()," pushes (this Linux host).")
 _check(p95_pushes<3000,"p95 actual pushes avoid expensive solver")
 print("Warehouse Sokoban: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
