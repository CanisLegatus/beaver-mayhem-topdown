extends SceneTree
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const S=preload("res://scripts/jobs/guard_supply.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
var checks:=0
var bad:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  bad+=1
  if bad<12:printerr("FAIL raccoon: ",msg)
func _initialize()->void:
 var common:=0;var mass:=0;var quiet:=0
 for seed_value in 10000:
  var v:=R.seed_state(seed_value)
  ck(R.valid(v),"valid seeded save")
  ck(v==R.seed_state(seed_value),"stable seed")
  if v.phase=="none":quiet+=1
  elif v.count>=15:mass+=1;ck(v.count<=25,"mass count")
  else:common+=1;ck(v.count>=2 and v.count<=8,"ordinary count")
 ck(common+mass>=1650 and common+mass<=1950 and mass>=140 and mass<=230,"rare distribution")
 var diverse:Dictionary=Watch.create_shift(0,23).night
 var pop:=R.seed_state(int(diverse.seed),25,2.)
 var goods:=S.fresh()
 var observed_paths:Dictionary={};var sniff_seen:=false;var motion_mix:=false
 for i in range(1,481):
  diverse.seconds=float(i)*.125;R.tick(pop,diverse,goods,{})
  var moving:=0;var sniffing:=0
  for a in pop.actors:
   if a.phase=="yard":
    if a.path.is_empty():sniffing+=1
    else:moving+=1;observed_paths[str(a.path.back())]=true
  sniff_seen=sniff_seen or sniffing>=3
  motion_mix=motion_mix or (moving>=5 and sniffing>=3)
 ck(observed_paths.size()>=15,"many distinct actual swarm destinations")
 ck(sniff_seen and motion_mix,"staggered sniff dwell and movement coexist")
 ck(pop.actors.any(func(a):return a.pace<.75) and pop.actors.any(func(a):return a.pace>1.0),"natural pace dispersion")
 var trapped:Dictionary=Watch.create_shift(0,23).night
 var tv:=R.seed_state(int(trapped.seed),2,2.)
 tv.phase="service";tv.service_due=3.;tv.service_end=4.;tv.last=3.875
 tv.actors[0].phase="hide";tv.actors[0].inside=true;tv.actors[0].pos=R.INSIDE
 tv.actors[1].phase="gone"
 trapped.seconds=4.
 var waiting:=R.tick(tv,trapped,goods,{})
 ck(tv.phase=="service" and tv.actors[0].inside and tv.actors[0].phase=="hide" and waiting.any(func(cue):return cue.kind=="service_wait"),"trapped animal cannot disappear through closed service portal")
 for i in range(33,481):
  trapped.seconds=float(i)*.125;R.tick(tv,trapped,goods,{"front":true})
  if tv.phase=="done":break
 ck(tv.phase=="done" and not tv.actors[0].inside,"service resumes when door opens and trapped animal crosses physical outlet")
 var c:Dictionary=Watch.create_shift(0,23).night
 c.raccoons=R.seed_state(c.seed,8,2.)
 c.checkin.phase="active"
 var v:Dictionary=c.raccoons
 var stock:=S.fresh()
 stock.food=5;stock.tea=10;stock.coffee=5;stock.ammo=20
 var before:=stock.duplicate()
 var climbed:=false;var litter_climb:=false
 for i in range(1,801):
  c.seconds=float(i)*.125
  R.tick(v,c,stock,{})
  ck(not v.actors.any(func(a):return a.inside),"closed portals never crossed")
  climbed=climbed or v.actors.any(func(a):return absf(a.pos.x)>7.5 and a.pos.y>1.3)
  litter_climb=litter_climb or v.actors.any(func(a):return absf(a.pos.x)>3.8 and absf(a.pos.x)<6.5 and a.pos.z< -12.25 and a.pos.y>.48)
 ck(stock==before,"closed apertures save all stock")
 ck(climbed,"actual fence climbed")
 ck(litter_climb,"hopper climbed")
 var got_inside:=false
 var damaged:=false
 for i in range(801,2401):
  c.seconds=float(i)*.125
  R.tick(v,c,stock,{"left":true})
  got_inside=got_inside or v.actors.any(func(a):return a.inside and a.entry_portal=="left")
  damaged=damaged or stock!=before
 ck(got_inside and damaged,"open window leads to damage")
 ck(v.actors.all(func(a):return not a.inside or a.entry_portal=="left"),"only actual selected aperture")
 var copy:Dictionary=bytes_to_var(var_to_bytes(c.raccoons))
 ck(R.valid(copy) and copy==v,"byte save restore exact cast")
 var new_stock:=stock.duplicate()
 var seed:=int(c.seed)
 var delay:=R.call_service(v,seed,c.seconds)
 ck(delay in range(180,301),"call 3–5 min")
 ck(R.call_service(v,seed,c.seconds)<0,"no duplicate call")
 var found:=R.dog_contact(v,c.seconds,Vector3(1.13,.04,-2.62),true)
 ck(found>=0 and R.dog_busy(v,c.seconds),"dog occupied by local animal")
 var frightened:=R.scare(v,Vector3(0.,1.,-4.43))
 ck(frightened>0,"shot noise frightens cast")
 var until:float=v.service_due
 for i in range(2401,int((until+56.)/.125)+1):
  c.seconds=float(i)*.125
  R.tick(v,c,stock,{"front":true,"left":true})
  if v.phase=="done":break
 ck(v.phase=="done" and v.actors.all(func(a):return a.phase=="gone"),"service clears")
 ck(R.valid(v),"completed save valid")
 print("RACCOON LOGIC ",checks-bad,"/",checks," common=",common," mass=",mass," quiet=",quiet," delay=",delay," damage=",v.damage)
 quit(int(bad>0))
