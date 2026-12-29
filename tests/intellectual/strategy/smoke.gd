extends SceneTree
const P=preload("res://scripts/intellectual/strategy/provider.gd")
func _initialize()->void:
 for g in P.games():
  var s:=P.new_game(g.id,g.variants[0].id,42)
  print(g.id," pieces=",s.board.filter(func(p):return p!=null).size()," actions=",P.legal_actions(s).size())
  assert(P.validate(s))
  for i in 12:
   var a=P.ai_action(P.view(s,s.turn),i);var r=P.apply_action(s,a)
   assert(r.ok)
   s=r.state
  print("ok ",g.id)
 quit()
