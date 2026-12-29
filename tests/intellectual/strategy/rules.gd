extends SceneTree
const P=preload("res://scripts/intellectual/strategy/provider.gd")
var checks:=0
var failures:=0
func ck(condition:bool,what:String)->void:
 checks+=1
 if not condition:failures+=1;push_error(what)
func blank(g:String)->Dictionary:
 var s:=P.new_game(g,{"shogi":"standard","dai_shogi":"hodges","xiangqi":"wxf"}[g],1)
 s.board.fill(null);s.hands=[{},{}];return s
func setp(s:Dictionary,x:int,y:int,r:String,side:int)->int:
 var n:int=y*s.w+x;s.board[n]=P.piece(r,side);s.board[n].uid=n;return n
func to_list(s:Dictionary,i:int)->Array:
 return P.raw(s,i).map(func(a):return a.to)
func _initialize()->void:
 var s:=blank("shogi")
 setp(s,4,8,"K",0);setp(s,4,0,"K",1);setp(s,3,4,"P",0);s.hands[0]={"P":1,"N":1}
 var actions:=P.legal_actions(s)
 ck(not actions.any(func(a):return a.get("drop","")=="P" and a.to%9==3),"nifu forbidden")
 ck(not actions.any(func(a):return a.get("drop","")=="N" and a.to<18),"dead knight drop")
 ck(not actions.any(func(a):return a.get("drop","")=="P" and a.to<9),"dead pawn drop")
 var pawn:=setp(s,0,1,"P",0)
 ck(P.legal_actions(s).any(func(a):return a.from==pawn and a.to==0 and a.get("promote",false)),"forced promotion")
 ck(not P.legal_actions(s).any(func(a):return a.from==pawn and a.to==0 and not a.get("promote",false)),"no dead move")
 s=blank("shogi");setp(s,4,8,"K",0);setp(s,4,0,"K",1)
 setp(s,4,2,"G",0);setp(s,2,1,"R",0);setp(s,6,1,"R",0);setp(s,3,0,"P",1);setp(s,5,0,"P",1)
 s.hands[0]={"P":1}
 ck(not P.legal_actions(s).any(func(a):return a.get("drop","")=="P" and a.to==13),"uchi-fuzume")
 s=blank("dai_shogi")
 var lion:=setp(s,7,7,"LN",0);setp(s,7,6,"P",1);setp(s,7,5,"P",1);setp(s,0,0,"K",1);setp(s,14,14,"K",0)
 var moves:=P.legal_actions(s)
 var cand=moves.filter(func(a):return a.from==lion and a.via==97 and a.to==82)
 # y6 index97 y5 index82 from112
 ck(cand.size()==1,"lion route")
 if not cand.is_empty():
  var r:=P.apply_action(s,cand[0])
  ck(r.ok and r.state.board[97]==null and r.state.board[82].role=="LN" and r.state.board[112]==null,"double capture")
 ck(moves.any(func(a):return a.from==lion and a.via==97 and a.to==lion),"igui")
 var sh:=blank("xiangqi")
 setp(sh,4,9,"K",0);setp(sh,4,0,"K",1);setp(sh,4,5,"P",0)
 var cannon:=setp(sh,0,5,"T",0);setp(sh,0,2,"R",1)
 ck(not to_list(sh,cannon).has(18),"cannon no screen")
 setp(sh,0,4,"P",0)
 ck(to_list(sh,cannon).has(18),"cannon one screen")
 setp(sh,0,3,"P",1)
 ck(not to_list(sh,cannon).has(18),"cannon two screens")
 var horse:=setp(sh,6,5,"H",0);setp(sh,6,4,"P",0)
 ck(not to_list(sh,horse).has(33),"horse blocked leg")
 var elephant:=setp(sh,2,6,"E",0)
 ck(not to_list(sh,elephant).has(40),"elephant cannot cross river")
 ck(not P._check(sh,0),"generals not facing")
 sh.board[49]=null # general file y5 x4
 ck(P._check(sh,0),"facing generals check")
 print("Strategy edge cases ",checks," errors ",failures)
 quit(0 if failures==0 else 1)
