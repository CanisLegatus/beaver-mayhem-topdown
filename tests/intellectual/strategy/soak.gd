extends SceneTree
const P=preload("res://scripts/intellectual/strategy/provider.gd")
func _initialize()->void:
 for g in P.games():
  var s:=P.new_game(g.id,g.variants[0].id,42,{"difficulty":1})
  for i in 200:
   if s.status!="playing":break
   var a:=P.ai_action(P.view(s,s.turn),i);var r:=P.apply_action(s,a)
   assert(r.ok)
   s=r.state
   assert(P.validate(s))
  print(g.id," status=",s.status," plies=",s.history.size())
 quit()
