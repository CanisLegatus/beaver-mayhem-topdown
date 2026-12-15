extends SceneTree
const C=preload("res://scripts/jobs/craft.gd")
const S=preload("res://scripts/jobs/survey_shift.gd")
const P=preload("res://scripts/jobs/resume_policy.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String):
 checks+=1
 if not ok:
  failures+=1
  if failures<12:printerr("FAIL ",what)
func _initialize():
 var samples={}
 var mixed:=0
 var unequal:=0
 for n in 600:
  var s=C.create("surveyor",n)
  samples[str([s.beacons,s.soil,s.target])]=true
  var proof=S.proof(s)
  check(proof.size()==2,"feasible "+str(n))
  if proof.size()!=2:continue
  C.turn("surveyor",s,s.target);C.turn("surveyor",s,S.PEG)
  check(not s.done,"prevent unsurveyed plug")
  C.turn("surveyor",s,S.N+proof[0]);C.turn("surveyor",s,S.COARSE)
  check(S.candidates(s).size()>1 and s.energy==4,"coarse tradeoff")
  C.turn("surveyor",s,S.COARSE)
  check(s.energy==4,"no duplicate charge")
  C.turn("surveyor",s,S.N+proof[1]);C.turn("surveyor",s,S.PRIMARY)
  var before:=S.candidates(s).size()
  if before==1:mixed+=1
  else:unequal+=1
  check(before>=1,"broad interpretation contains truth")
  C.turn("surveyor",s,S.N+proof[0]);C.turn("surveyor",s,S.PRIMARY)
  check(S.candidates(s)==[s.target] and s.energy==0,"refine to unique")
  check(P.accepts("surveyor",bytes_to_var(var_to_bytes(s))),"serialized measurements safe to resume")
  var bad=s.duplicate(true);bad.samples[0][2]+=4
  check(not P.accepts("surveyor",bad),"forged reading")
  var wrong=(s.target+1)%S.N
  while wrong in s.beacons:wrong=(wrong+1)%S.N
  C.turn("surveyor",s,wrong);C.turn("surveyor",s,S.PEG)
  check(not s.done and s.errors==1 and wrong in s.history,"wrong peg consequence")
  C.turn("surveyor",s,S.REPLACE)
  check(s.energy==S.BATTERY and s.samples.is_empty() and s.errors==2 and wrong in s.history,"battery recovers dead end")
  C.turn("surveyor",s,S.REPLACE);check(s.errors==2,"no accidental repeat")
  for probe in proof:
   C.turn("surveyor",s,S.N+probe);C.turn("surveyor",s,S.PRIMARY)
  C.turn("surveyor",s,s.target);C.turn("surveyor",s,S.PEG)
  check(s.done and not P.accepts("surveyor",s),"correct then no replay payout")
 check(samples.size()>=585,"varied terrain")
 check(mixed>=100 and unequal>=100,"sometimes coarse solves, sometimes precision matters")
 check(not P.accepts("surveyor",{"done":false,"errors":0,"n":0,"note":"","probes":[],"point":Vector2i.ZERO,"history":[],"selected":-1}),"old point-only shift dropped safely")
 print("Survey ",checks," checks, ",failures," failures; unique ",samples.size(),"; solved with wide and precise ",mixed,"/600; needed refinement ",unequal,"/600.")
 quit(1 if failures>0 else 0)
