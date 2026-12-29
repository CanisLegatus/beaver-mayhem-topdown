extends SceneTree
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
const Chatter=preload("res://scripts/jobs/guard_radio_chatter.gd")
var checks:=0
var failures:=0
func ck(value:bool,what:String)->void:
 checks+=1
 if not value:
  failures+=1
  if failures<12:printerr("FAIL: ",what)
func _initialize()->void:
 var counts:Dictionary={};var profiles:=[0,0,0,0];var total_people:=0;var radio_count:=0;var wave_sizes:Dictionary={}
 for seed_value in 10000:
  var n:Dictionary=Watch.create_shift(seed_value,seed_value).night
  var plan:Array=n.raids
  var budget:=Watch.shift_budget(seed_value)
  var profile:int=budget.profile
  profiles[profile]+=1
  Radio.attach(n)
  var radio_people:=int(n.radio.get("wanted",0))
  var visitors:=plan.size()+radio_people
  ck(Watch.valid(n),"new paid save valid")
  ck(visitors==budget.total and radio_people==budget.radio,"shared exact visitor budget")
  ck(visitors>=[3,8,14,20][profile] and visitors<=[6,12,18,24][profile],"hidden intensity range")
  ck(plan==Watch.build_plan(seed_value,true),"seeded plan stable")
  counts[visitors]=int(counts.get(visitors,0))+1
  total_people+=visitors
  for i in range(1,plan.size()):
   ck(plan[i][0]-plan[i-1][0]>=Watch.MIN_SPACING,"no overlap")
  if radio_people>0:
   radio_count+=1
   wave_sizes[radio_people]=int(wave_sizes.get(radio_people,0))+1
   ck(Radio.valid(n.radio,0.),"radio warning and wave valid")
   for row:Array in plan:
    ck(n.radio.begin>=float(row[0]+row[1]+row[2])+Watch.LENGTH.escaped+4.0 or n.radio.begin+Radio.WINDOW+4.<float(row[0]),"no solo overlaps radio")
  ck(Radio.valid(n.radio,0.),"radio save valid")
  if seed_value<1000:
   Chatter.attach(n)
   ck(n.chatter.size() in [1,2],"one or two atmospheric exchanges")
   for event in n.chatter:
    ck(absf(float(event[0])-float(n.radio.get("warn_at",-100.)))>18.,"no overlap with actual warning")
   if n.chatter.size()==2:ck(n.chatter[1][0]-n.chatter[0][0]>=120 and n.chatter[0][1]!=n.chatter[1][1],"space and variety")
  var saved:Dictionary=bytes_to_var(var_to_bytes(n))
  Radio.attach(saved)
  ck(saved.radio==n.radio and saved.raids==n.raids,"save/reload keeps entire schedule")
  n.checkin.phase="active"
  var missed:=n.duplicate(true)
  Watch.tick(missed,Watch.duration(n))
  ck(missed.finished and missed.lost==mini(plan.size(),Watch.LOT) and Watch.valid(missed,true),"empty yard never loses more bags than solo visits")
  var guarded:=n.duplicate(true)
  guarded.front_guard=true
  Watch.tick(guarded,Watch.duration(n))
  ck(guarded.finished and guarded.lost==0 and Watch.valid(guarded,true),"presence deters all scheduled visitors")
 for i in 4:
  ck(absf(float(profiles[i])/10000.-[.30,.50,.17,.03][i])<.025,"intensity frequency")
 ck(total_people/10000.>9. and total_people/10000.<11.,"mean visitors near ten, same per-minute intensity")
 ck(radio_count>=1000 and radio_count<=2300 and wave_sizes.size()==4,"rare radio events with all four sizes")
 ck(Chatter.EXCHANGES.size()==30,"thirty fictional exchanges")
 var dialog:Dictionary=Watch.create_shift(0,0).night
 dialog.chatter=[[100,0,false]]
 dialog.seconds=100.
 var first:=Chatter.sample(dialog)
 ck(first.start and first.text==Chatter.EXCHANGES[0][0],"first line and audio only once")
 dialog.seconds=103.2
 var second:=Chatter.sample(dialog)
 ck(not second.start and second.text==Chatter.EXCHANGES[0][1],"second speaker after 3.2s")
 dialog.radio={"warn_at":103.}
 ck(Chatter.sample(dialog).is_empty(),"real warning suppresses banter")
 dialog.seconds=115.
 ck(Chatter.sample(dialog).is_empty(),"captions expire")
 print("R15 visitor mood ",checks-failures,"/",checks," counts=",counts," profiles=",profiles," mean=",total_people/10000.," radio=",radio_count," sizes=",wave_sizes)
 quit(int(failures>0))
