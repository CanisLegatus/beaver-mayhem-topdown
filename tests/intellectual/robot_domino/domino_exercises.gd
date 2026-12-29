extends SceneTree
const G=preload("res://scripts/intellectual/robot_domino/provider.gd")
const D=preload("res://scripts/intellectual/robot_domino/domino.gd")
func equal(a,b)->bool:return JSON.parse_string(JSON.stringify(a))==b
func _initialize():
 var data=JSON.parse_string(FileAccess.get_file_as_string("res://tests/intellectual/robot_domino/domino_expected.json"))
 var book=JSON.parse_string(FileAccess.get_file_as_string("res://assets/books/intellectual/domino.json"))
 var checks=0;var fails=0
 for v in data:
  var c:Dictionary=data[v];var options={}
  for chapter in book.chapters:
   for page in chapter.pages:
    var e=page.get("exercise",{})
    if e.get("variant")==v and int(e.seed)==int(c.seed):options=e.options
  var s=G.new_game("domino",v,int(c.seed),options)
  var ok=not s.is_empty() and G.validate(s) and equal(s.ends,c.initial_ends) and equal(s.hands,c.initial_hands) and equal(s.last,c.initial_last) and s.turn==0 and equal(s.scores,c.initial_scores)
  checks+=1;if not ok:fails+=1
  if s.is_empty():print("INIT FAIL ",v);continue
  var view=G.view(s,0)
  for i in range(1,s.n):
   checks+=1;if not view.hands[i].all(func(x):return x==-1):fails+=1
  var r=G.apply_action(s,c.solution)
  var n=r.state
  ok=r.ok and G.validate(n) and equal(n.ends,c.expected_ends) and equal(n.scores,c.expected_scores) and equal(n.hand_scores,c.expected_hand_scores) and n.phase==c.expected_phase and n.status==c.expected_status and equal(n.hands[0],c.expected_hand) and equal(n.winning_seats,c.expected_winning_seats)
  checks+=1;if not ok:fails+=1
  print(v," action ",c.solution.id," ends ",n.ends," scores ",n.scores," hand sums ",n.hand_scores," phase ",n.phase," ok ",ok)
 print("DOMINO EXERCISES ",checks-fails,"/",checks);quit(int(fails>0))
