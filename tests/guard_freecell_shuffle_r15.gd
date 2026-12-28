extends SceneTree
## No rendering needed: replay the full authored bank using shipped rules.
const Rules=preload("res://scripts/jobs/freecell.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL ",what)
func _initialize()->void:_test.call_deferred()

func legal_opening(s:Dictionary)->Vector2i:
 var count:=Vector2i.ZERO
 for src in 8:
  for idx in s.cols[src].size():
   for dst in range(16):
    if Rules.error(s,src,idx,dst).is_empty():
     if dst in range(8,12):count.y+=1
     else:count.x+=1
 return count

func greedy_homes(s:Dictionary)->int:
 var copy:Dictionary=s.duplicate(true)
 while true:
  var progress:=false
  for src in 8:
   var idx:int=copy.cols[src].size()-1
   if idx<0:continue
   for dst in range(12,16):
    if Rules.move(copy,src,idx,dst,false).ok:progress=true;break
  if not progress:return Rules.count_home(copy)
 return -1

func _test()->void:
 var signatures:Dictionary={}
 for level in 3:
  var totals:=[0,0,0,0] # moves, cell entries, opening aces, greedy homes
  var min_moves:=100000
  var min_cells:=100000
  var max_moves:=0
  var max_cells:=0
  var peak_sum:=0
  var hard_necessary:=0
  var all_legal:=true
  for serial in range(1,129):
   var d:=Rules.certified_deal(29147,level,serial)
   var s:Dictionary=d.state
   var signature:=str(s.cols)
   check(Rules.valid(s) and s.cols.map(func(c):return c.size())==Rules.CAPACITIES,"valid untouched tableau %d:%d"%[level,serial])
   check(not signatures.has(signature),"distinct round %d:%d"%[level,serial])
   signatures[signature]=true
   check(signature==str(Rules.certified_deal(29147,level,serial).state.cols),"deterministic round")
   var routes:=legal_opening(s)
   if level==2:
    check(routes.x==0 and routes.y>0,"expert cannot begin without using a free cell: %d"%serial)
    if routes.x==0 and routes.y>0:hard_necessary+=1
   totals[2]+=Rules.challenge_profile(s).x
   totals[3]+=greedy_homes(s)
   var used:=0;var peak:=0
   for mv:Array in d.solution:
    var result:=Rules.move(s,mv[0],mv[1],mv[2],false)
    if not result.ok:all_legal=false;break
    if mv[2] in range(8,12):used+=1
    var filled:int=s.free.count(-1)
    peak=maxi(peak,4-filled)
   check(all_legal and s.done and s.home==[13,13,13,13] and Rules.valid(s),"certified solution actual game %d:%d"%[level,serial])
   check(used==d.exchanges and peak==d.peak_cells,"bank coverage and real cell metrics match")
   totals[0]+=d.solution.size();totals[1]+=used
   min_moves=mini(min_moves,d.solution.size());max_moves=maxi(max_moves,d.solution.size())
   min_cells=mini(min_cells,used);max_cells=maxi(max_cells,used);peak_sum+=peak
  print("LEVEL ",level," moves=",min_moves,"..",max_moves," mean=",float(totals[0])/128.," cell entries=",min_cells,"..",max_cells," mean=",float(totals[1])/128.," peak mean=",float(peak_sum)/128.," open aces=",float(totals[2])/128.," greedy homes=",float(totals[3])/128.," cells mandatory=",hard_necessary,"/128")
 # Retry preserves the exact original ordering of both generations and
 # leaves external shift state untouched. Save/load carries the marker.
 for level in 3:
  for serial in range(1,9):
   for legacy in [false,true]:
    var d:=Rules._legacy_certified_deal(31415,level,serial) if legacy else Rules.certified_deal(31415,level,serial)
    var s:Dictionary=d.state
    var original:Dictionary=s.duplicate(true)
    for i in range(4):
     var mv:Array=d.solution[i]
     check(Rules.move(s,mv[0],mv[1],mv[2]).ok and Rules.valid(s),"retry fixture move valid")
    s.night={"payroll":{"deal":serial,"credited":serial-1},"seconds":320.0}
    var persisted:Dictionary=bytes_to_var(var_to_bytes(s))
    var retry:=Rules.same_guard_deal(persisted,serial)
    check(retry==original and persisted.night==s.night,"same deck restored, no new serial or credit")
    check(Rules.valid(persisted) and Rules.undo(persisted) and Rules.valid(persisted),"save and optional undo stay valid")
 print("FREECELL R15: ",checks-failures,"/",checks," checks")
 quit(0 if failures==0 else 1)
