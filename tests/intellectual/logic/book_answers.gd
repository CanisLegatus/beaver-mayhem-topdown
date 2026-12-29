extends SceneTree
# Worked examples in the five books must stay tied to authoritative rules.
const P=preload("res://scripts/intellectual/logic/provider.gd")
const MM=preload("res://scripts/intellectual/logic/mastermind.gd")
const LO=preload("res://scripts/intellectual/logic/lights_out.gd")
const EI=preload("res://scripts/intellectual/logic/einstein.gd")
var bad=[]
var checks=0
func ck(value:bool,text:String):
 checks+=1
 if not value:bad.append(text)
func _initialize():
 var s=P.new_game("mastermind","code4",27)
 var guesses=[[0,0,1,1],[2,2,3,3],[4,4,5,5],[0,2,3,4],[0,4,3,2]]
 var feedback=[[1,0],[1,1],[1,0],[2,2],[4,0]]
 var remaining=[256,52,24,1,1]
 for i in guesses.size():
  for v in guesses[i]:s=P.apply_action(s,{"type":"peg","color":v}).state
  s=P.apply_action(s,{"type":"submit"}).state
  ck([s.history[-1].exact,s.history[-1].color]==feedback[i],"Mastermind book exact feedback")
  ck(MM.candidates(P.view(s,0)).size()==remaining[i],"Mastermind remaining hypotheses")
 ck(s.status=="won","Mastermind completed worked example")
 s=P.new_game("lights_out","7x7",38,{"difficulty":3})
 var sol=LO.solve(s.n,s.board)
 var steps=[5,9,11,16,22,28,29,36,37,38,41,43,44,47]
 ck(sol.minimum==14 and sol.nullity==0 and sol.solution==steps,"7x7 printed unique solution")
 for i in steps:s=P.apply_action(s,{"type":"press","cell":i}).state
 ck(s.status=="won","Lights book solution wins")
 s=P.new_game("ricochet","10x10",19,{"difficulty":3})
 var positions=[[59,75,41,20],[59,79,41,20],[69,79,41,20],[64,79,41,20]]
 ck(s.optimal==4,"Ricochet printed optimal")
 var actions=s.certificate.duplicate()
 for i in actions.size():
  s=P.apply_action(s,actions[i]).state
  ck(s.robots==positions[i],"Ricochet worked route coordinates")
 ck(s.status=="won","Ricochet worked route wins")
 s=P.new_game("einstein","hard",57)
 var result=EI.solve(s.n,s.categories,s.clues)
 ck(result.count==1 and result.visited==4,"Einstein hard unique proof")
 ck(result.solution==[2,0,1,3,4,4,2,1,3,0,4,0,1,2,3,1,2,4,3,0,3,2,0,4,1],"Einstein printed table exact")
 for variant in ["normal","misere"]:
  s=P.new_game("sprouts",variant,7,{"spots":1})
  for i in 2:
   var a=P.ai_action(P.view(s,s.turn),9+i)
   var res=P.apply_action(s,a)
   ck(res.ok,"One spot worked move exists")
   s=res.state
  ck(s.moves==2 and s.status!="playing","One spot terminates on second move")
  ck(s.winning_seats==[1 if variant=="normal" else 0],"One spot normal/misere correct winner")
 print("BOOK ANSWERS ",checks," failures ",bad)
 quit(0 if bad.is_empty() else 1)
