extends SceneTree
const P=preload("res://scripts/intellectual/strategy/provider.gd")
func _initialize()->void:
 for num in [40,41,42]:
  # 42 denotes the alternative rook position of WXF diagram 41 (Fig.7).
  # Figures transcribed independently from Tan & Watkinson Medina (2024).
  var s:=P.new_game("xiangqi","wxf",0);s.board.fill(null);s.turn=1
  var pp:Array=[[4,0,"K",1],[4,2,"E",1],[6,2,"H",1],[5,1,"R",1],[6,1,"H",0],[2,3,"P",1],[6,4,"P",1],[8,3,"P",1],[2,5,"P",0],[6,6,"P",0],[4,9,"K",0],[4,8,"A",0],[5,9,"A",0]]
  if num==40:pp += [[2,0,"E",1],[3,0,"A",1],[4,1,"A",1],[0,1,"R",0],[1,1,"T",0],[4,6,"P",1],[8,6,"T",1],[4,7,"E",0],[6,9,"E",0]]
  if num==41:pp += [[3,0,"A",1],[4,1,"A",1],[0,1,"T",0],[0,3,"H",0],[8,5,"P",0]];pp[5]=[2,4,"P",1];pp[7]=[8,3,"P",1];pp[8]=[2,6,"P",0]
  if num==42:pp += [[2,0,"E",1],[3,0,"A",1],[5,0,"A",1],[0,1,"R",0],[1,0,"T",0],[4,6,"P",1],[8,6,"T",1],[4,7,"E",0],[6,9,"E",0]]
  for p in pp:
   var i:int=p[1]*9+p[0];s.board[i]=P.piece(p[2],p[3]);s.board[i].uid=i
  var before:Array=P._threats(s,1).filter(func(x):return x.attacker==14 and x.victim==15)
  assert(before.size()==1 and before[0].rooted)
  var did_move:=false
  for a in P.legal_actions(s,1):
   if a.from==(5 if num==42 else 13) and a.to==(13 if num==42 else 5):
    var r:=P.apply_action(s,a);assert(r.ok);s=r.state;did_move=true
  assert(did_move)
  var after:Array=P._threats(s,1).filter(func(x):return x.attacker==14 and x.victim==15)
  assert(after.size()==1 and not after[0].rooted and not after[0].forbidden)
  print("WXF protection figure ",num," verified")
 quit()
