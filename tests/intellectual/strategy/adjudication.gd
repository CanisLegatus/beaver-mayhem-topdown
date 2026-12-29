extends SceneTree
const P=preload("res://scripts/intellectual/strategy/provider.gd")
var checks:=0
var failures:=0
func ck(value:bool,what:String)->void:
 checks+=1
 if not value:failures+=1;push_error(what)
func blank(g:String)->Dictionary:
 var s:=P.new_game(g,"standard" if g=="shogi" else "wxf",1)
 s.board.fill(null);s.hands=[{},{}];return s
func setp(s:Dictionary,x:int,y:int,r:String,side:int)->int:
 var n:int=y*s.w+x;s.board[n]=P.piece(r,side);s.board[n].uid=n;return n
func commit_start(s:Dictionary)->void:s.positions=[P._key(s)]
func move(s:Dictionary,src:int,dst:int)->Dictionary:
 for a in P.legal_actions(s,s.turn):
  if a.from==src and a.to==dst:return P.apply_action(s,a).state
 ck(false,"illegal move "+str(src)+">"+str(dst));return s
func threat(s:Dictionary,attacker:int,victim:int,side:int)->Dictionary:
 for t in P._threats(s,side):
  if t.attacker==attacker and t.victim==victim:return t
 return {}
func _initialize()->void:
 var s:=blank("xiangqi")
 setp(s,4,9,"K",0);setp(s,4,0,"K",1);setp(s,4,5,"P",0)
 var horse:=setp(s,0,5,"H",0);var rook:=setp(s,1,3,"R",1);setp(s,1,0,"R",1)
 ck(threat(s,horse,rook,0).get("forbidden",false),"WXF 20.6 horse against protected chariot")
 s=blank("xiangqi");setp(s,4,9,"K",0);setp(s,4,0,"K",1);setp(s,4,5,"P",0)
 var r1:=setp(s,0,5,"R",0);var r2:=setp(s,0,2,"R",1)
 ck(not threat(s,r1,r2,0).get("forbidden",true),"WXF 20.7 reciprocal same type allowed")
 s.board[r2]=null;var pawn:=setp(s,0,2,"P",1)
 ck(threat(s,r1,pawn,0).is_empty(),"WXF 20.3 uncrossed pawn exempt")
 s=blank("xiangqi");setp(s,5,9,"K",0);setp(s,4,0,"K",1);setp(s,4,8,"R",0);setp(s,4,1,"R",1)
 var victim:=setp(s,3,1,"H",1);var attacker:=setp(s,3,5,"R",0)
 ck(threat(s,attacker,victim,0).get("forbidden",false),"WXF 19.15 pinned false root")
 var mix:Array=[{"side":0,"check":true,"chase":[]},{"side":1,"check":false,"chase":[3]},{"side":0,"check":true,"chase":[]},{"side":1,"check":false,"chase":[3]}]
 ck(P._cycle_class(mix,0,"xiangqi")==[2,1],"WXF 3.1.H all check worse than all chase")
 mix[2].check=false;mix[2].chase=[4]
 ck(P._cycle_class(mix,0,"xiangqi")==[0,1],"WXF 20.2 alternate check and chase not perpetual check")
 mix[3].chase=[5]
 ck(P._cycle_class(mix,0,"xiangqi")==[0,0],"WXF 20.4 alternate victims allowed")
 s=blank("xiangqi");setp(s,4,9,"K",0);setp(s,4,0,"K",1);setp(s,4,5,"P",0);commit_start(s)
 for i in range(3):
  s=move(s,85,84);s=move(s,4,5);s=move(s,84,85);s=move(s,5,4)
  if i==1:ck(s.status=="playing" and s.has("repetition_warning"),"WXF third repeat warning")
 ck(s.status=="draw","WXF fourth nonviolating repeat draws")
 s=blank("xiangqi");setp(s,4,9,"K",0);setp(s,4,0,"K",1);setp(s,4,5,"P",0);commit_start(s);s.quiet_plies=99
 s=move(s,85,84);ck(s.status=="draw","WXF 50 moves each natural count")
 # WXF official Diagram 10; factual placement transcribed from Tan and
 # Watkinson Medina (2024), Fig.8, CC BY 4.0, arXiv:2412.17334.
 s=blank("xiangqi")
 for pp in [[5,0,"K",1],[2,1,"T",0],[3,1,"P",0],[4,1,"P",0],[0,7,"E",0],[4,7,"P",1],[0,8,"R",1],[4,9,"K",0]]:setp(s,pp[0],pp[1],pp[2],pp[3])
 commit_start(s)
 for i in range(3):
  for pair in [[13,14],[5,4],[85,86],[67,68],[14,13],[4,5],[86,85],[68,67]]:
   s=move(s,pair[0],pair[1])
 ck(s.status=="draw","WXF official diagram 10 perpetual kill / unaccepted sacrifice is draw")
 s=blank("shogi")
 setp(s,4,0,"K",0);setp(s,4,8,"K",1)
 for x in range(9):setp(s,x,1,"P",0)
 setp(s,0,2,"G",0);s.hands[0]={"R":2,"B":2,"P":1}
 commit_start(s)
 ck(P._declaration(s,0)==31,"JSA 31-point camp declaration")
 var a=P.legal_actions(s).filter(func(x):return x.id=="declare_impasse")
 ck(a.size()==1,"JSA declaration reachable")
 if not a.is_empty():ck(P.apply_action(s,a[0]).state.status=="won","JSA 31-point win")
 s.hands[0].P=0
 ck(P._declaration(s,0)==30,"JSA 24-30 points")
 a=P.legal_actions(s).filter(func(x):return x.id=="declare_impasse")
 if not a.is_empty():ck(P.apply_action(s,a[0]).state.status=="draw","JSA 30-point draw")
 for g in P.games():
  var q:=P.new_game(g.id,g.variants[0].id,0,{"difficulty":1})
  var suggested:=P.suggest(q,0)
  ck(not suggested.is_empty() and P.apply_action(q,suggested).ok,g.id+" real Work.hint")
 print("Adjudication checks ",checks," failures ",failures)
 quit(0 if failures==0 else 1)
