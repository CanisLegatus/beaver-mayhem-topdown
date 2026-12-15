extends SceneTree
# Deterministic gameplay probes, including repeatability, recovery and legacy
# serialization of every result. The live UI/audio trip has its own fixture.
const Services=preload("res://scripts/jobs/services.gd")
const R=preload("res://scripts/jobs/radio_model.gd")
const Craft=preload("res://scripts/jobs/craft.gd")
const F=preload("res://scripts/jobs/fishing_shift.gd")
var checks:=0
var failures:=0
var condition_plays:=[0,0,0]
var max_reception:=0.0
var max_fight:=0.0
var tension_max:=0.0

func _initialize():_run.call_deferred()

func _check(value:bool,what:String)->void:
 checks+=1
 if not value:failures+=1;printerr("FAIL radio/fish: ",what)

func _dial(s:Dictionary,wanted:Dictionary)->void:
 for i in 50:
  var target:=roundi(R.center(wanted,s.clock,s.level))
  var gap:int=target-s.dial
  if gap==0:return
  Services.turn("radio",s,0 if gap<=-6 else 3 if gap>=6 else 1 if gap<0 else 2)

func _capture(s:Dictionary,row:Dictionary)->bool:
 for repeat in 5:
  for i in range(500):
   if i%15==0:_dial(s,row)
   if R._can_record(s,R.sense(s)):break
   R.tick(s,.04)
  Services.turn("radio",s,5)
  if s.capture<0:continue
  for i in range(180):
   if s.capture<0:break
   R.tick(s,.04)
  if s.tape>=0 and s.carriers[s.tape].code==row.code:
   max_reception=maxf(max_reception,s.record)
   return true
 return false

func _radio(s:Dictionary)->void:
 var goal:Dictionary=s.carriers.filter(func(row):return row.code==s.goal)[0]
 Services.turn("radio",s,9)
 _check(not s.done and s.errors==0,"cannot guess/pay before reception")
 Services.turn("radio",s,4)
 _check(_capture(s,goal),"actual packet remains recoverable through fading n="+str(s.n))
 if s.tape<0:return
 var tape:int=s.tape
 for i in 3:Services.turn("radio",s,6+(1-int(goal.data[i])) if i==0 else 6+goal.data[i])
 Services.turn("radio",s,9)
 _check(not s.done and s.errors==1 and s.tape==tape,"wrong message preserves recording")
 for i in 3:Services.turn("radio",s,8)
 for b in goal.data:Services.turn("radio",s,6+b)
 Services.turn("radio",s,9)
 _check(s.done,"three correct widths through a real frame")
 var recovered:Dictionary=bytes_to_var(var_to_bytes(s))
 _check(s==recovered,"radio team state serializes without scene objects")

func _hook(s:Dictionary)->void:
 Craft.turn("fish",s,6+F.depth_for(s.species,s.level))
 Craft.turn("fish",s,9+s.species)
 Craft.turn("fish",s,0)
 for i in 220:
  if s.phase!="wait":break
  Craft.tick("fish",s,.035)
 if s.phase=="bite":Craft.turn("fish",s,1)

func _fish(s:Dictionary)->void:
 for k in 3:
  var previous:int=s.species
  _hook(s)
  _check(s.phase=="hook","correct bait and water zone lead to decisive bite")
  for i in 2400:
   if s.phase!="hook":break
   tension_max=maxf(tension_max,s.strain)
   if s.distance<=1.45 and s.strain>=.18 and s.strain<=.84:
    max_fight=maxf(max_fight,s.time)
    Craft.turn("fish",s,5)
    break
   var move:=4 if s.strain>.86 else 3 if s.beat==2 and s.force>.53 and s.strain>.20 else 2
   if s.fight!=["reel","neutral","release"][move-2]:Craft.turn("fish",s,move)
   Craft.tick("fish",s,.025)
  _check(s.fish==k+1 and previous in s.lures,"adapted tension control nets actual fish n="+str(s.n))
 _check(s.done and s.weight>1.65 and s.errors==0 and s.lures.size()==3,"three styles cleared without arbitrary losses")
 _check(bytes_to_var(var_to_bytes(s))==s,"fishing pattern persists without scene objects")

func _run()->void:
 for j in 96:
  var radio:=Services.create("radio",j)
  condition_plays[radio.level]+=1
  _radio(radio)
  _fish(Craft.create("fish",j))
 # Adverse controls are not cosmetic.
 var fake:=Craft.create("fish",2)
 Craft.turn("fish",fake,6+(F.depth_for(fake.species,fake.level)+1)%3)
 Craft.turn("fish",fake,9+(fake.species+1)%3)
 Craft.turn("fish",fake,0)
 for i in 130:Craft.tick("fish",fake,.05)
 _check(fake.phase=="idle" and fake.fish==0 and fake.errors==0,"wrong lure AND depth means only nibbles, no lost wages")
 _hook(fake)
 Craft.turn("fish",fake,4)
 for i in 120:Craft.tick("fish",fake,.04)
 _check(fake.phase=="idle" and fake.errors==1,"continuous payout drops the fish")
 _hook(fake)
 Craft.turn("fish",fake,2)
 for i in 150:Craft.tick("fish",fake,.04)
 _check(fake.phase=="idle" and fake.fish==0 and fake.errors==2,"reel spam really snaps stressed line")
 var radio:=Services.create("radio",2)
 var decoy:Dictionary=radio.carriers.filter(func(row):return row.code!=radio.goal)[0]
 Services.turn("radio",radio,4)
 _check(_capture(radio,decoy),"clean decoy exists")
 for bit in decoy.data:Services.turn("radio",radio,6+bit)
 Services.turn("radio",radio,9)
 _check(not radio.done and radio.errors==1,"loud wrong carrier cannot win")
 print("JOBS MODEL ",checks-failures,"/",checks," conditions=",condition_plays," record=",max_reception," max fight=",max_fight," peak strain=",tension_max)
 quit(1 if failures>0 else 0)
