extends SceneTree
const P=preload("res://scripts/intellectual/strategy/provider.gd")
func _initialize()->void:
 for g in P.games():
  var ids:Array={"shogi":["promote"],"dai_shogi":["double_capture","horned_falcon","soaring_eagle","prince","royal_finish"],"xiangqi":["screen"]}[g.id]
  for id in ids:
   var s:=P.new_game(g.id,g.variants[0].id,0,{"problem":id})
   var solved:=false
   for a in P.legal_actions(s):
    if a.id==s.problem.solutions[0]:
     solved=P.apply_action(s,a).state.status=="won"
   if not solved:push_error("Invalid exercise "+g.id);quit(1);return
   print("Playable exercise verified: ",g.id,"/",id)
 quit()
