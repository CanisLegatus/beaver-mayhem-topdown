extends SceneTree
const P=preload("res://scripts/intellectual/logic/provider.gd")
const LO=preload("res://scripts/intellectual/logic/lights_out.gd")
const RR=preload("res://scripts/intellectual/logic/ricochet.gd")
var checks=0
var bad=[]
func ck(b:bool,m:String):
 checks+=1
 if not b:bad.append(m)
func replay(s:Dictionary,proof:Dictionary)->Dictionary:
 var before=s.duplicate(true)
 var x=s
 for a in proof.path:
  var r=P.apply_action(x,a)
  ck(r.ok,"Every actual action must replay")
  if not r.ok:return x
  x=r.state
 ck(s==before,"Solution and playback never mutate its input")
 ck(x.status=="won","Completed exact path wins")
 return x
func _initialize():
 for n in [4,5,6,7]:
  for seed in range(1,7):
   var s=P.new_game("lights_out",str(n)+"x"+str(n),seed,{"difficulty":3})
   for phase in 2:
    var proof=P.solution(s)
    ck(proof.status=="solved" and proof.optimal and proof.minimum==proof.path.size() and proof.minimum==LO.solve(n,s.board).minimum,"Lights GF2 exact min including deviation")
    var end=replay(s,proof)
    ck(P.solution(end).path.is_empty() and P.solution(end).minimum==0,"Solved board empty path")
    s=P.apply_action(s,{"type":"press","cell":0}).state
    if s.status=="won":break
 for n in [8,10,12]:
  for seed in [17,19,71]:
   var s=P.new_game("ricochet",str(n)+"x"+str(n),seed,{"difficulty":2})
   var initial=s.duplicate(true)
   var proof=P.solution(s)
   ck(proof.status=="solved" and proof.optimal and proof.minimum==proof.path.size() and proof.minimum==s.optimal,"Ricochet initial exact BFS proof")
   replay(s,proof)
   var alternatives=P.legal_actions(s)
   if not alternatives.is_empty():s=P.apply_action(s,alternatives[0]).state
   if s.status=="playing":
    proof=P.solution(s)
    var external=RR.solve(n,s.walls,s.robots,s.target_robot,s.target)
    ck(proof.status==external.status,"Ricochet after move search status")
    if proof.status=="solved":
     ck(proof.minimum==external.minimum and proof.path.size()==proof.minimum,"Ricochet replan exact min")
     replay(s,proof)
   ck(initial.status=="playing","Fixture unchanged")
 for mode in ["easy","classic","hard"]:
  for seed in [2,3,57]:
   var s=P.new_game("einstein",mode,seed)
   var proof=P.solution(s)
   ck(proof.status=="solved" and not proof.optimal and proof.minimum==-1,"Einstein verified sequence, no false minimum")
   for a in proof.path:
    if a.type=="assign":ck(a.has("explanation_steps") and not a.explanation_steps.is_empty(),"Every assignment actual reasoning")
   var end=replay(s,proof)
   # Corrupt one real placement, preserve the player's other correct entries.
   var wrong=(int(end.grid[0][0])+1)%int(s.n)
   s=P.apply_action(s,{"type":"assign","category":0,"house":0,"value":wrong}).state
   proof=P.solution(s)
   ck(proof.status=="solved" and proof.path[0].value==-1,"Wrong physical card explicitly removed")
   replay(s,proof)
   # The two-player hint-only games may never get solution paths.
 for id in ["mastermind","sprouts"]:
  var s=P.new_game(id,"code4" if id=="mastermind" else "normal",2)
  var proof=P.solution(s)
  ck(proof.status=="unsupported" and proof.path.is_empty(),"No full solution to hidden/adversarial game")
 print("Full solutions ",checks," failures ",bad)
 quit(0 if bad.is_empty() else 1)
