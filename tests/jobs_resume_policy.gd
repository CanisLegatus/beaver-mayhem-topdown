extends SceneTree
const P=preload("res://scripts/jobs/resume_policy.gd")
const C=preload("res://scripts/jobs/craft.gd")
const Y=preload("res://scripts/jobs/yard.gd")
const S=preload("res://scripts/jobs/services.gd")
const R=preload("res://scripts/jobs/radio_model.gd")
const M=preload("res://scripts/jobs/postal_match.gd")
const F=preload("res://scripts/jobs/fishing_shift.gd")
const L=preload("res://scripts/jobs/rail_shift.gd")
var checks:=0
var failures:=0
var validate_usec:=0
var validated:=0

func check(p:bool,n:String):
 checks+=1
 if not p:
  failures+=1
  if failures<=15:printerr("FAIL ",n)

func create(id:String,n:int)->Dictionary:
 if id in S.JOB_IDS:return S.create(id,n)
 if id in C.KEYS:return C.create(id,n)
 return Y.create(id,n)

func verify(id:String,s:Dictionary,k:String):
 var data=bytes_to_var(var_to_bytes(s))
 var ts=Time.get_ticks_usec()
 var allowed=P.accepts(id,data)
 validate_usec+=Time.get_ticks_usec()-ts
 validated+=1
 check(allowed==not s.done,id+" "+k+" n="+str(s.n))
 check(data==s,"accepts did not modify payload")

func test_bad(id:String,s:Dictionary):
 for field in s:
  if field not in ["qualify"]:
   var missing=s.duplicate(true)
   missing.erase(field)
   check(not P.accepts(id,missing),id+" missing "+str(field))
  if field=="note":continue
  var invalid=s.duplicate(true)
  invalid[field]= {"unexpected":null}
  check(not P.accepts(id,invalid),id+" wrong type "+str(field))

func seed_work(id:String,n:int):
 var s=create(id,n)
 verify(id,s,"opening")
 if n==0:test_bad(id,s)
 match id:
  "picker":
   var route=Y.Picker.score_plan(s,true).inputs
   for i in route.slice(0,12):
    Y.turn(id,s,i);verify(id,s,"walk/load/dispatch")
   if not s.done:
    Y.turn(id,s,Y.Picker.UNDO);verify(id,s,"undo")
  "sorter":
   for i in 4:
    var pair=M.hint(s)
    Y.turn(id,s,pair[0]);Y.turn(id,s,pair[1])
    verify(id,s,"during combo")
    for frame in 36:Y.tick(id,s,.1)
    verify(id,s,"after combo")
    if i==1:Y.turn(id,s,31);verify(id,s,"undo")
    if s.moves==0 or M.complete(s):break
   var bad=s.duplicate(true);bad.fx=[{"phase":"drop","before":s.board,"after":s.board,"duration":.28,"chain":2,"burst":[0,1,2],"fall":[1]}]
   check(not P.accepts(id,bad),"too short fall")
  "saw":
   Y.turn(id,s,3);verify(id,s,"cut");Y.turn(id,s,9);verify(id,s,"undo")
   s.cut=[[0,0],[1,0]]
   check(not P.accepts(id,s),"duplicate cut ID")
  "dispatch":
   for i in 8:
    if s.history.size()==8:break
    var best=L.solve(s).plan[0]
    Y.turn(id,s,best);verify(id,s,"train at crossing")
    if i==3:Y.turn(id,s,4);verify(id,s,"reverse dispatch")
   if not s.undo.is_empty():
    s.undo[0].queues=[[],[]]
    check(not P.accepts(id,s),"invalid undo train conservation")
  "fish":
   C.turn(id,s,6+F.depth_for(s.species,s.level));C.turn(id,s,9+s.species);C.turn(id,s,0)
   verify(id,s,"cast")
   for k in 86:
    if s.phase=="bite":break
    C.tick(id,s,.06)
   verify(id,s,"bite")
   C.turn(id,s,1);C.turn(id,s,2)
   for k in 6:
    C.tick(id,s,.1);verify(id,s,"hook")
   s.species=8
   check(not P.accepts(id,s),"invalid species")
  "baker":
   C.turn(id,s,0);C.turn(id,s,1)
   for k in 120:C.tick(id,s,.07)
   verify(id,s,"overcooked")
   C.turn(id,s,1);verify(id,s,"timed removal")
   s.ovens[0].temp=NAN
   check(not P.accepts(id,s),"NaN time")
  "surveyor":
   var survey=C.Survey
   for probe in survey.proof(s):
    C.turn(id,s,survey.N+probe);C.turn(id,s,survey.PRIMARY)
    verify(id,s,"survey reading")
   C.turn(id,s,s.target);verify(id,s,"chosen correct")
   C.turn(id,s,survey.PEG);verify(id,s,"no resuming paid")
  "cleaner":
   for direction in s.reference.duplicate().slice(0,8):
    C.turn(id,s,direction);verify(id,s,"slide")
   if not s.done:C.turn(id,s,C.Cleaner.UNDO);verify(id,s,"undo")
  "farmer":
   for index in [0,11,21,50,81]:
    S.turn(id,s,index);verify(id,s,"plot change")
  "plumber":
   S.turn(id,s,1)
   S.turn(id,s,16);verify(id,s,"pressure test")
   S.turn(id,s,3);verify(id,s,"post-test reroute")
  "radio":
   S.turn(id,s,4)
   s.tape=0;S.turn(id,s,6);S.turn(id,s,9);verify(id,s,"partially decoded")
   s.capture=s.carriers.size()-1;s.record=1.2;verify(id,s,"recording")
   s.tape=-932
   check(not P.accepts(id,s),"negative tape index")
  "electrician":
   for i in 6:
    S.turn(id,s,i);S.turn(id,s,6+s.solution[i]);verify(id,s,"one device")
   S.turn(id,s,10);verify(id,s,"paid")
   s.watts=[9999999,3,3,3,3,3]
   check(not P.accepts(id,s),"unsafe UI draw ratio")

func _initialize():
 for seed_id in 100:
  for id in C.KEYS+Y.KEYS+S.JOB_IDS:seed_work(id,seed_id)
 for a in [["fish","fish_format"],["sorter","yard_revision"],["dispatch","yard_revision"],["radio","radio_format"]]:
  var retired=create(a[0],13)
  retired.erase(a[1]);check(not P.accepts(a[0],retired),"retired "+a[0]+" safely skipped")
 # Nested mutations use untyped arrays like manually modified older saves.
 for id in ["saw","picker","sorter","dispatch","fish","baker","surveyor","cleaner","farmer","plumber","radio","electrician"]:
  var state=create(id,19)
  for key in state:
   if not state[key] is Array or state[key].is_empty():continue
   var wrong:Dictionary=state.duplicate(true)
   var field=[]
   field.append_array(state[key])
   field[0]={"broken":true}
   wrong[key]=field
   check(not P.accepts(id,wrong),id+" invalid nested element "+str(key))
 check(not P.accepts("invalid",create("picker",1)),"unknown")
 print("Resume policy ",checks," checks, ",failures," failures. Validation average ",float(validate_usec)/float(validated)," µs across ",validated," decoded states.")
 quit(1 if failures>0 else 0)
