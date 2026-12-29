extends SceneTree
const P=preload("res://scripts/intellectual/strategy/provider.gd")
# Factual board locations and move cycles independently keyed from WXF 2018
# Chapter 5, printed pp.40–60,66–68,75–79,87–94. No rulebook text or source engine code copied.
const CASES=[
 [1,"a9t d9a f9k c8t e8a h8R a7e h7P i6p e1K",[],["h8h9","f9f8","h9h8","f8f9"],1],
 [2,"e8k c1p d0K f0R g0E h0T",[],["f0e0","e8f8","e0f0","f8e8"],1],
 [3,"e9R d8k f7R c4E a3h d2p e2E e1p d0K",[],["f7f8","d8d7","e9d9","d7e7","d9e9","e7d7","f8f7","d7d8"],1],
 [4,"d9a e9k f9r f8t e7e b7P e6R e0T f0K",["e6e7","f8e8"],["e7f7","e8f8","f7e7","f8e8"],-1],
 [5,"f9t i8r e7k h7P d6P f5P g4P f3p g3H f2A e1T f1K g0r h0h",[],["f5e5","f3e3","e5f5","e3f3"],1],
 [6,"d9a e9k g9e e8a e7e a6r e6T h6R a5p a3P e2p e1p f0K",[],["h6g6","g9i7","g6h6","i7g9"],-1],
 [7,"c9e f9k e7e h7P d6H b5R i5p g4P f3p i3r i2h e1p f0K",[],["d6c8","f9f8","c8d6","f8f9"],-1],
 [8,"d9a e9k f9a e8h e7e e6T a5p e5p i5p c3T c2t e1K",[],["c3g3","c2g2","g3c3","g2c2"],-1],
 [9,"c9e d9h e9k f9a b8h e8a f8P g8P a7h e7e a6p f5t c4T e2E e1A a0r c0E d0K f0A h0h",["c4e4","f5e5"],["e4h4","e5h5","h4e4","h5e5"],-1],
 [10,"f9k c8T d8P e8P a2E e2p a1r e0K",[],["e8f8","f9e9","e0f0","e2f2","f8e8","e9f9","f0e0","f2e2"],-1],
 [11,"c9e d9a e9k e8a e7e i6p f5R i4P a3h b2r e2T b0t c0E d0A e0K f0A g0E",[],["f5h5","e9f9","h5f5","f9e9"],-1],
 [12,"c9e d9a e9k i9r c8R e8a h8T c7R d7t e7e c6H f6P f5T i5p e2p e1p h1p f0K",[],["f5e5","e9f9","e5f5","f9e9"],-1],
 [14,"e9k f9a e8a c8R a7T a6p i6r b5P h5h e3h e2E e0K g0E",[],["c8c9","e8d9","c9c8","d9e8"],-1],
 [15,"b9R d9T f9a g9e h9r e8k e7e a6p i6p c5p a3r c3P g3P c0E e0K f0A",[],["b9b8","e8e9","b8b9","e9e8"],-1],
 [16,"d9k f9a e8a g8P i7r c5R c3P b2p e1A f1h i1h d0T e0K f0A",[],["c5c9","d9d8","c9c5","d8d9"],-1],
 [17,"a9h c9r d9a f9a d8h e8k e7e a6p c6p g5e i5p c4P a3P d3R i3P e2E e1A c0E e0K f0A",[],["d3h3","e8e9","h3d3","e9e8"],-1],
 [19,"c9e d9a e9k e8a e7e c6p i6p g5p c4P d4p e3P c2H h2T c1T d1r e1A d0A e0K",["h2h1","d1d3"],["h1h3","d3d1","h3h1","d1d3"],1],
 [20,"c9e d9a e9k e8a e7e i6p c5p g5p a3H d3r e3P g2H h2T a1T e1A e0K g0E",["h2h3","d3d1"],["h3h1","d1d3","h1h3","d3d1"],1],
 [26,"e9k f9a g9e e8a e7e h6T a5P b5P h5P i5P e2E e1A a0r d0A e0K g0E i0r",["h6i6","i0h0"],["i6a6","a0b0","a6h6","h0i0","h6b6","b0a0","b6i6","i0h0"],-1],
 [29,"c9e e9k f9a e8a e7e e2E i2R e1A g1r h1t e0K f0A",[],["i2h2","h1i1","h2i2","i1h1"],-1],
 [30,"c9e d9a e9k e8a e7e g5t f4R e3t e2T e1H d0A e0K f0A",["f4g4","g5c5"],["g4c4","c5g5","c4g4","g5c5"],-1],
 [31,"d9k f9a e8a a6p c6H g6h e5p g5e i5t e4t h4R a3P e2T e1A c0E e0K g0p",[],["h4i4","i5h5","i4h4","h5i5"],-1],
 [32,"c9e d9k f9a e8a e7e a5t b4R d3r e2E e1A e0K f0A g0E",["b4a4","a5e5"],["a4e4","e5a5","e4a4","a5e5"],1],
 [33,"e9k f9a g9e e8a e7e d6r e6T h6R e3h e2E e1A e0K f0A g0E i0t",[],["h6i6","i0h0","i6h6","h0i0"],1],
 [34,"d9a e9k f9a g8R h7t e1A d0A e0K g0p",["g8h8","h7c7"],["h8c8","c7h7","c8h8","h7c7"],1],
 [35,"e9k e8a e7e g6t d4R e3t e2T e1H d0A e0K f0A",["d4g4","g6c6"],["g4c4","c6g6","c4g4","g6c6"],1],
 [36,"b9r c9e d9a e9k f9a g9e c7t i7h e6p i6p a5p h4R a3P c3P e3P g3P i3P c2H g2H e1A c0E d0A e0K g0E",["h4c4","c7g7"],["c4g4","g7c7","g4c4","c7g7"],1],
 [37,"c9e d9a e9k e8a e7e a6p c5p g5h a3P c3P g3r d2A e2E a1t e1H i1h b0R c0E e0K f0A",[],["b0b1","a1a0","b1b0","a0a1"],1],
 [38,"c9e d9a e9k f9a g9e c7t i6R a5p e5p g5p a3P c3P e3P g3P i3P a2E c2H b1r e1A c0E e0K f0A",["i6c6","c7h7"],["c6h6","h7c7","h6c6","c7h7"],1],
 [39,"c9e d9a e9k f9a a8T f8r g8H e7e g7h b6R c6p i6p g5p c4P e3t g3P i3t e2E i2T e1A e0K f0A g0E",[],["b6b8","f9e8","b8b5","e8f9","b5b8","f9e8","b8b6","e8f9"],1],
 [40,"b9T c9e d9a e9k a8R e8a f8r g8H e7e g7h c6p i6p g5p c4P e3p g3P i3t e2E e1A e0K f0A g0E",["b9b8","e8f9"],["b8b7","f9e8","b7b8","e8f9","b8b3","f9e8","b3b8","e8f9"],1],
 [41,"c9e d9a e9k f9a a8T f8r g8H e7e g7h a6H i6p c5p g5p i4P c3P g3P e1A e0K f0A",["a6b8","f9e8"],["b8c6","e8f9","c6d8","f9e8","d8c6","e8f9","c6b8","f9e8"],1],
 [90,"c9e d9a e9k g9r e8a b7T e7e g5p h1R a0t c0E d0A e0K",["h1a1","a0b0"],["a1b1","b0a0","b1a1","a0b0"],1],
 [91,"c9e d9a e9k e8a e7e a6T b6T d5r b4R f3r e2E e1A a0t e0K f0A g0E",[],["b4a4","a0b0","a4b4","b0a0"],1],
 [103,"c9e d9k d8t e7e f7H b6R e6p d3r d2R f2p d1K",[],["b6b3","d3d4","b3b4","d4d6","b4b6","d6d3"],-1],
 [53,"a9T b9t d9a e9k e8a g8P c6p b5P g4T a2E d2p c1p f1p e0K",["g4b4","b9c9"],["b4c4","c9b9","c4b4","b9c9"],1],
 [54,"d9k f9a e8a e7e h9t i9T g5P h5P c4T c3p e3r e2E e1A e0K f0A g0E",["c4h4","h9g9"],["h4g4","g9h9","g4h4","h9g9"],-1],
 [55,"f9a g9e e8k h8P f7a g7h i7e a6p c6p g6p i5p c4P h4H g3P i3P a2E f1p i1t d0K e0T",[],["h4f5","g7i6","f5h4","i6g7"],1],
 [67,"e9k f9a e8a e7e a6p i6p e4T e3P e2E d1K d0A e0t g0E",["d1e1","e0f0"],["e1f1","f0e0","f1e1","e0f0"],-1],
 [68,"d9k g9e i9r e8a f7a i7e d6P e6P h5P a2E f2H i2E f1K e0p",[],["f1e1","e0f0","e1f1","f0e0"],-1],
 [69,"e9k g9e i9t h8P d7a d1K",[],["h8i8","i9h9","i8h8","h9i9"],-1],
 [70,"e9k f9a g9e e8a e7e g7h e6p h6P c5p i5P h2T e1A e0K",[],["h6g6","g7h9","g6h6","h9g7"],-1],
 [71,"d9a g9e i9r e8a f8k i7e h6P a2E d2H e2H i2E d1K e0p",[],["d1e1","e0d0","e1d1","d0e0"],1],
 [72,"b9t d9a e9k a8H c8P d8H e8a f5P e2E f2p d0p f0K h0p",[],["c8b8","b9c9","b8c8","c9b9"],1],
 [73,"c9e d9a e9k e8a e7e b6r c6p a5P d5R e4p f4p a2T b2T e1p f0K",[],["a5b5","b6a6","b5a5","a6b6"],1],
 [74,"d9r e9k g9e e8a d7a e7e h7r f6R h6H e4p e2E e1A d0A e0K g0E",[],["f6e6","e4f4","e6f6","f4e4","f6e6","e4d4","e6d6","d4e4","d6e6","e4f4","e6f6","f4e4"],1],
]
func idx(coord:String)->int:
 return (9-int(coord[1]))*9+"abcdefghi".find(coord[0])
func run_case(c:Array)->bool:
 var s:=P.new_game("xiangqi","wxf",0);s.board.fill(null)
 for p in c[1].split(" "):
  var i:=idx(p.substr(0,2));var r:String=p[2];s.board[i]=P.piece(r.to_upper(),0 if r==r.to_upper() else 1);s.board[i].uid=i
 s.positions=[P._key(s)]
 for m in c[2]+c[3]+c[3]+c[3]+c[3]:
  if s.status!="playing":break
  var a:Dictionary={}
  for l in P.legal_actions(s,s.turn):
   if l.from==idx(m.substr(0,2)) and l.to==idx(m.substr(2,2)):a=l;break
  if a.is_empty():print("CASE ",c[0]," illegal ",m," ply ",s.history.size());return false
  s=P.apply_action(s,a).state
 var okay:bool=s.status!="playing" and int(s.winner)==int(c[4]);print("CASE ",c[0]," ",s.status," winner ",s.winner," expected ",c[4]," plies ",s.history.size());return okay
func _initialize()->void:
 var count:=0
 for c in CASES:
  if run_case(c):count+=1
 print("casebook ",count,"/",CASES.size())
 quit(0 if count==CASES.size() else 1)
