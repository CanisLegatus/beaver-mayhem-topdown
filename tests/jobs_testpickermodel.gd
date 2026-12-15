extends SceneTree
const Y=preload("res://scripts/jobs/yard.gd")
const S=preload("res://scripts/jobs/picker_shift.gd")
const P=preload("res://scripts/jobs/resume_policy.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String):
 checks+=1
 if not ok:
  failures+=1
  if failures<12:printerr("FAIL ",what)
func get_to(s,line):
 var sku=S.actual(s,line)
 for hop in S._to_shelf(s,sku):S.turn(s,hop)
 S.turn(s,S.A+int(line/3))
 return S.MARK+sku
func _initialize():
 var preferred=0
 var intent=0
 var styles={}
 var heavy_tests=0
 var narrow_tests=0
 for n in 600:
  var s=Y.create("picker",n)
  var good=S.score_plan(s,true)
  var solo=S.score_plan(s,false)
  check(good.done and solo.done and s.par==good.steps and solo.trips==6,"two solvable routes")
  if good.trips<solo.trips:preferred+=1
  if good.steps!=solo.steps:intent+=1
  styles[str([s.orders,s.shelves,s.missing,s.alternate])]=true
  var alt=S.actual(s,s.missing)
  check(alt!=s.orders[s.missing] and s.alternate not in s.orders,"one approved alternate")
  var mid=s.duplicate(true)
  for button in good.inputs:
   S.turn(mid,button)
   if mid.cart.size()>0:break
  check(P.accepts("picker",bytes_to_var(var_to_bytes(mid))),"loaded cart restores")
  var tools_before=mid.sent.duplicate()
  S.turn(mid,S.UNDO)
  check(mid.sent==tools_before and mid.cart.is_empty(),"pickup undone without consuming item")
  var heavy=-1
  var fragile=-1
  for line in 6:
   var sku=S.actual(s,line)
   if sku in S.FRAGILE and S.VOLUME[sku]==1:fragile=line
   if S.VOLUME[sku]==3:heavy=line
  if heavy>=0 and fragile>=0:
   S.turn(s,get_to(s,fragile))
   var load_heavy=get_to(s,heavy)
   if s.hero!=s.narrow:
    S.turn(s,load_heavy)
    check(s.cart==[fragile] and s.note.contains("хрупкого"),"fragility matters")
    heavy_tests+=1
   s=Y.create("picker",n)
   S.turn(s,get_to(s,heavy))
   var approach=[]
   for cell in S.N:
    if S.distance(cell,s.narrow)==1 and S.allowed(s,cell,true):approach.append(cell)
   for hop in S._path(s,s.hero,approach,true):S.turn(s,hop)
   if S.distance(s.hero,s.narrow)==1:
    var prior=s.hero
    S.turn(s,s.narrow)
    check(s.hero==prior and s.note.contains("обход"),"wide trolley can't clip through shortcut")
    narrow_tests+=1
 check(styles.size()>=590 and preferred>=500 and intent>=500,"meaningful packing and variation")
 check(heavy_tests>=200 and narrow_tests>=200,"constraints were exercised often")
 print("Picker ",checks," checks, ",failures," failures. Batching saves trips ",preferred,"/600; differing paths ",intent,"/600; fragility ",heavy_tests,"; width ",narrow_tests)
 quit(1 if failures>0 else 0)
