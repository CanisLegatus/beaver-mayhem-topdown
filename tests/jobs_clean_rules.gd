extends SceneTree
const C=preload("res://scripts/jobs/clean_shift.gd")
const Craft=preload("res://scripts/jobs/craft.gd")
var total=0
var bad=0

func check(p:bool,message:String)->void:
 total+=1
 if not p:bad+=1;printerr("FAIL cleaner: "+message)

func initial(n:int,tier:int)->Dictionary:return Craft.create("cleaner",n,tier)

func _initialize()->void:
 var rt:=Time.get_ticks_msec()
 var sums=[0,0,0]
 var worst=[0,0,0]
 var samples=[{}, {}, {}]
 for tier in 3:
  var count:=1 if tier==0 else 96
  for seed in count:
   var n:=(seed*9001+37)%10000
   var s:=initial(n,tier)
   var marks=s.all.map(func(a):return a[0])
   var unique={}
   for spot:int in marks:unique[spot]=true
   check(C.valid(s) and not s.reference.is_empty(), "fresh validated, constructive solution "+str([tier,n]))
   check(s.bases.all(func(p):return p not in s.walls and p not in marks) and marks.all(func(p):return p not in s.walls) and unique.size()==marks.size(),"distinct accessible station and stain loci")
   samples[tier][hash([s.walls,s.all,s.bases])]=true
   sums[tier]+=s.reference.size();worst[tier]=maxi(worst[tier],s.reference.size())
   for j in s.reference.size():
    var a:int=s.reference[j]
    var before:int=s.moves
    C.turn(s,a)
    check(s.moves==before+1 and s.done==(j==s.reference.size()-1), "each witnessed action is accepted and finish is final")
    if j==int(s.reference.size()/2):check(C.valid(s), "mid-route state replays exactly")
   check(s.dirty.is_empty() and s.p in s.bases and s.errors==0,"witness ends on station at full pay")
 for i in [1,2]:check(samples[i].size()>85,"layouts vary across 96 seeds: %d"%samples[i].size())
 var p:=initial(37,0)
 var fresh:=p.duplicate(true)
 C.turn(p,1)
 check(p.charge==3 and p.dirty.size()==p.total-1 and p.moves==1,"brush consumes exactly one and removes dust")
 C.turn(p,C.MODE+1)
 C.turn(p,C.RINSE)
 check(p.charge==3 and p.tool==0 and p.moves==1,"equipment cannot swap or refill away from station")
 C.turn(p,C.UNDO)
 for key in ["p","dirty","charge","tool","moves","history"]:check(p[key]==fresh[key],"complete undo: "+key)
 C.turn(p,6)
 check(p.charge==4 and p.dirty.size()==p.total and p.moves==1,"wrong tool may cross but never removes stain")
 C.turn(p,0)
 C.turn(p,C.MODE+1)
 C.turn(p,6)
 check(p.charge==2 and p.dirty.size()==p.total-1,"water spends exactly two on a matching tread")
 C.turn(p,C.UNDO)
 check(p.p==0 and p.charge==4 and p.tool==1 and p.dirty.size()==p.total,"undo returns consumable, stain and position together")
 C.turn(p,C.UNDO)
 check(p.tool==0,"undo returns previous attachment")
 var altered:=p.duplicate(true);altered.charge=3
 check(not C.valid(altered),"fake tank save is rejected")
 altered=p.duplicate(true);altered.all[0][1]=2
 check(not C.valid(altered),"fake immutable stain save is rejected")
 altered=p.duplicate(true);altered.history.append(29)
 check(not C.valid(altered),"nonadjacent forged action is rejected")
 for i in 12:C.turn(p,6);C.turn(p,0)
 for a in p.reference:C.turn(p,a)
 check(p.done and p.errors==5,"detour has visible bounded penalty; no debt")
 print("Cleaner model: ",total-bad,"/",total,", witness mean steps ",[sums[0],sums[1]/96,sums[2]/96],", worst ",worst,", ",Time.get_ticks_msec()-rt," ms for full suite on Linux")
 quit(1 if bad else 0)
