extends SceneTree
const P=preload("res://scripts/intellectual/strategy/provider.gd")
func _initialize()->void:
 for g in P.games():
  var path:="res://assets/intellectual/strategy/teaching_"+str(g.id)+".json"
  var expected:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
  var s:=P.new_game(g.id,g.variants[0].id,int(expected.seed),{"difficulty":int(expected.difficulty)})
  for record in expected.records:
   var a:Dictionary={}
   for legal in P.legal_actions(s,s.turn):
    if legal.id==record.id:a=legal;break
   assert(not a.is_empty());assert(a.label==record.label);assert(s.turn==int(record.side))
   var r:=P.apply_action(s,a);assert(r.ok)
   assert(r.state.history[-1].check==record.check)
   s=r.state;assert(P.validate(s))
  assert(expected.status==s.status);assert(int(expected.winner)==s.winner)
  assert(JSON.stringify(expected.final_board)==JSON.stringify(JSON.parse_string(JSON.stringify(s.board))))
  print(g.id," actual replay ",expected.records.size()," plies; ",s.status," / ",s.message)
 quit()
