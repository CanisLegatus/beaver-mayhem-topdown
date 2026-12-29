extends SceneTree
const G=preload("res://scripts/intellectual/robot_domino/provider.gd")
const D=preload("res://scripts/intellectual/robot_domino/domino.gd")
var checks:=0;var bad=[]
func ck(b:bool,msg:String)->void:
 checks+=1
 if not b:bad.append(msg)
func _initialize():
 var start:=Time.get_ticks_msec()
 var matches=0;var actions=0
 for v in D.VARIANTS:
  for difficulty in range(1,4):
   for requested in [2,3,4]:
    var n=4 if requested==3 and v in ["kozel","sea_kozel","osel"] else requested
    var s=G.new_game("domino",v,100+difficulty*7+requested,{"players":requested,"difficulty":difficulty,"limit":35,"zhuchka":true})
    ck(s.n==n and s.difficulty==difficulty,"options "+v)
    var j=0
    while s.status=="playing" and j<1500:
     ck(G.validate(s),"valid "+v)
     var obs=G.view(s,s.turn)
     ck(obs.difficulty==difficulty and obs.player_count==n,"visible difficulty")
     for k in range(n):
      if k!=s.turn:ck(obs.hands[k].all(func(x):return x==-1),"hidden opponent tiles")
     var move=G.ai_action(obs,j+19)
     ck(move==G.ai_action(obs,j+19),"deterministic policy")
     var r=G.apply_action(s,move)
     ck(r.ok,"legal AI")
     if not r.ok:break
     s=r.state;j+=1;actions+=1
    ck(s.status=="finished" and G.validate(s),"terminal "+v+" "+str(difficulty)+" "+str(n))
    matches+=1
 # Exact identical public view for two hidden arrangements of equal sizes.
 var s=D.init("classic",12,{"players":2,"difficulty":3})
 var seat:int=s.turn;var other:int=(seat+1)%s.n;var alternate=s.duplicate(true)
 var unknown:int=alternate.hands[other][0]
 alternate.hands[other][0]=alternate.bone[0];alternate.bone[0]=unknown
 var o=D.view(s,seat);var oo=D.view(alternate,seat)
 ck(o==oo and D.ai(o,77)==D.ai(oo,77),"hidden tile swap does not change observation or AI")
 s.erase("difficulty")
 ck(D.valid(s) and D.view(s,seat).difficulty==2,"pre-difficulty saved states default to normal")
 # Opening of classic hand has multiple legal plays: beginner varies among
 # legal moves across seeds, normal and strong are different public policies.
 var sample=D.view(D.init("classic",22,{"players":2}),0)
 var sample_state=D.init("classic",22,{"players":2});sample=D.view(sample_state,sample_state.turn)
 var seen={}
 sample.difficulty=1
 for seed_ in range(32):seen[D.ai(sample,seed_).id]=true
 ck(seen.size()>1,"beginner actually explores multiple legal moves")
 var advanced=D.init("all_fives",1,{"players":2,"difficulty":3,"lesson":"all_fives"})
 var choice=D.ai(D.view(advanced,0),17);var r=D.apply(advanced,choice)
 ck(r.ok and int(r.state.scores[0])-int(advanced.scores[0])>=10,"advanced finds scoring half combination")
 var kozel=D.init("kozel",3,{"players":4,"difficulty":3,"lesson":"kozel"})
 r=D.apply(kozel,D.ai(D.view(kozel,0),12))
 ck(r.ok and r.state.phase=="settled" and r.state.hand_winner==0,"advanced immediately sheds last tile")
 print("DOMINO DIFFICULTY ",checks-bad.size(),"/",checks," matches ",matches," actions ",actions," ms ",Time.get_ticks_msec()-start," failures ",bad.slice(0,20))
 quit(int(not bad.is_empty()))
