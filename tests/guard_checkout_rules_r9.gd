extends SceneTree
const N=preload("res://scripts/jobs/guard_night.gd")
const L=preload("res://scripts/jobs/guard_shift_ledger.gd")
const R=preload("res://scripts/jobs/guard_radio_wave.gd")
const S=preload("res://scripts/jobs/guard_supply.gd")
const C=preload("res://scripts/jobs/freecell.gd")
const Gate=preload("res://scripts/jobs/shift_check_in.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL ",what)
func _initialize()->void:_test.call_deferred()

func _test()->void:
 var signatures:Dictionary={}
 var opening_stats:Array[Vector2i]=[]
 for level in 3:
  var gains:int=L.PRIZES[level]
  var min_transfers:=999
  var opening:=Vector2i.ZERO
  for seed in 48:
   var made:=C.certified_deal(seed,level,seed%5+1)
   var s:Dictionary=made.state
   var key:=str(s.cols)
   check(C.valid(s) and not signatures.has(key) and s.cols.map(func(col):return col.size())==C.CAPACITIES,"layout unique/full %d:%d"%[level,seed])
   signatures[key]=true
   min_transfers=mini(made.exchanges,min_transfers)
   opening+=C.challenge_profile(s)
   for step:Array in made.solution:
    if not C.move(s,step[0],step[1],step[2],false).ok:break
   check(C.valid(s) and s.done and s.home==[13,13,13,13],"actual certified rules %d:%d"%[level,seed])
  opening_stats.append(opening)
  print("Guard difficulty ",level," min certificate transfers ",min_transfers," · $",gains,
   " · opening Aces=",float(opening.x)/48.," · blockers=",float(opening.y)/48.)
 check(opening_stats[1].x<opening_stats[0].x and opening_stats[2].x<opening_stats[1].x,"hard variants statistically expose fewer Aces")
 check(opening_stats[1].y>opening_stats[0].y and opening_stats[2].y>opening_stats[1].y,"hard variants require uncovering more blockers")
 check(opening_stats[2].y>=48*7,"expert Ace blockers average at least 7 across sampled decks")

 var s:=N.create_shift(42,123)
 var n:Dictionary=s.night
 var l:Dictionary=n[L.KEY]
 check(C.valid(s) and n.checkin.duration==N.SHIFT_DURATION and s.cols.all(func(col):return col.is_empty()) and N.pay(s)==50,"empty shift and base payroll")
 check(N.valid(n) and N.tick(n,15.).is_empty() and n.seconds==0.,"before check-in no events or clock")
 check(Gate.begin(n.checkin,func():return 0,func(_delta):return false),"physical gate backend starts once")
 check(not Gate.begin(n.checkin,func():return 0,func(_delta):return false),"no restart")
 var hard:Dictionary=C.certified_deal(42,1,1).state
 check(C.selection(hard,11,0).is_empty() and not C.error(hard,0,hard.cols[0].size()-1,11).is_empty(),"expert cell reduction applies to moves too")
 check(C.follows(7,6,2) and not C.follows(7,19,2) and C.follows(7,19,0),"Baker's Game checks suit vs alternating color")

 # No repeat payment from the same completed deal. Durak/expenses are already cash.
 l.deal=1;check(L.book_deal(n,1)==25 and L.book_deal(n,1)==0,"each completed deal is paid once")
 l.deal=2;check(L.book_deal(n,2)==40,"second completed deal adds, no cap")
 L.note_interception(n,"rifle");L.note_interception(n,"dog");L.note_wallet(n,"durak",10)
 var stock:=S.fresh()
 var counts:=S.make_counts()
 counts.coffee=1;stock.coffee=0
 var wallet:=[100]
 var total:=S.quote(stock,counts,true)
 check(S.place(stock,n,counts,true,func():return wallet[0],func(delta):wallet[0]+=delta;return true)>0 and wallet[0]==100-total and l.goods+l.delivery==total,"order already paid; detailed supply ledger agrees")
 var gross:=50+25+40+15+10
 for bags in 7:
  n.lost=bags
  var x:=L.breakdown(n)
  check(x.gross==gross and x.penalty==roundi(gross*bags/6.) and x.paid==gross-x.penalty and x.net==gross-x.penalty+10-total,"one sixth of aggregate, not six rounded straws")
 n.lost=0;n.delivery={}

 # Real timing: approaching thieves don't enter a camped front yard.
 n.raids=[[32,4,8,0,0,0,0],[103,4,8,0,0,0,0]]
 n.front_guard=true;N.tick(n,36.)
 check(n.stage=="quiet" and n.index==1 and n.lost==0,"camping discards opportunity without loss or award")
 n.front_guard=false;N.tick(n,67.)
 check(n.stage=="approach" and n.index==1,"thieves resume after leaving front yard")
 check(N.free_shot(n,true) and not N.free_shot(n,true) and l.rifle==2,"approach interception counts once, no gain firing at fleeing actors")
 N.tick(n,4.)
 n.radio=R.plan(n.seed,[],true)
 n.radio.begin=140.;n.radio.warn_at=120.
 N.tick(n,33.)
 n.front_guard=true
 R.step(n)
 check(n.radio.started and n.radio.done and n.radio.actors.is_empty(),"radio wave cannot enter occupied front yard")
 n.front_guard=false
 N.tick(n,N.duration(n)-n.seconds-.5)
 check(not n.finished and N.clock(n)=="08:58","night-weighted clock: not complete half a second early")
 var morning:=N.tick(n,.5)
 check(n.finished and n.seconds==N.SHIFT_DURATION and N.clock(n)=="09:00" and morning==["morning"] and N.valid(n,true),"precise active 24 min boundary")
 check(N.tick(n,9.).is_empty() and n.seconds==N.SHIFT_DURATION and N.valid(n,true),"no work events after time")
 print("Guard shift R9 rules ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
