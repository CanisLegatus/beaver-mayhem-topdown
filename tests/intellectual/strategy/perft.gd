extends SceneTree
const P=preload("res://scripts/intellectual/strategy/provider.gd")
func _initialize()->void:
 for g in ["shogi","xiangqi"]:
  var s:=P.new_game(g,"standard" if g=="shogi" else "wxf",0)
  var one:=P.legal_actions(s).size()
  var two:=0
  for a in P.legal_actions(s):two+=P._legal(P._put(s,a,0),1).size()
  print(g," perft1=",one," perft2=",two)
  assert(one==(30 if g=="shogi" else 44))
  assert(two==(900 if g=="shogi" else 1920))
 quit()
