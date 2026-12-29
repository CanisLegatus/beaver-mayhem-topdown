extends SceneTree
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const S=preload("res://scripts/jobs/guard_supply.gd")
var checks:=0
var bad:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL ",msg)
func fixture(seed_value:int,count:int)->Dictionary:
 var v:=R.seed_state(seed_value,count,0.)
 v.phase="active";v.last=40.
 for a in v.actors:
  a.phase="yard";a.pos=Vector3(float(a.side)*2.,.04,-6.5);a.next=1000.
 return v
func _initialize()->void:
 var seed_value:=0
 var fails:=0
 for seed_id in range(1000):
  if R.service_will_fail(seed_id,1,25):fails+=1;seed_value=seed_id
  ck(not R.service_will_fail(seed_id,1,8),"small never defeats")
 ck(fails>=105 and fails<=195,"15 percent mass rate")
 var v:=fixture(seed_value,25);var stock:=S.fresh();var n:={"seed":seed_value,"seconds":40.,"finished":false}
 v.service_due=40.125
 var defeated:=0
 for tick_id in range(321,641):
  n.seconds=tick_id*.125
  for cue in R.tick(v,n,stock,{}):
   if cue.kind=="service_defeat":defeated+=1
 ck(defeated==1 and v.phase=="active" and v.service_failed,"failed service returns to live infestation")
 ck(v.actors.filter(func(a):return a.get("trophy_helmet",false)).size()==5,"trophies on selected survivors")
 ck(v.actors.any(func(a):return a.get("roof_requested",false) or a.phase=="roof"),"roof request survives")
 ck(R.valid(bytes_to_var(var_to_bytes(v))),"defeat saved")
 ck(R.call_service(v,seed_value,n.seconds)<0,"no call before van clears")
 for tick_id in range(641,721):
  n.seconds=tick_id*.125;R.tick(v,n,stock,{})
 ck(v.service_due<0. and R.call_service(v,seed_value,n.seconds)>0 and v.service_attempt==2,"call available after van clears")
 var p:=fixture(34,20)
 var a:Dictionary=p.actors[0]
 a.phase="pressure";a.pressure_portal="front";a.pos=R.FRONT_APPROACH
 var first:=-1.;var breach:=-1.
 n={"seed":34,"seconds":40.,"finished":false}
 for i in range(321,600):
  n.seconds=i*.125
  for cue in R.tick(p,n,stock,{}):
   if cue.kind=="pressure" and first<0.:first=n.seconds
   if cue.kind=="breach" and breach<0.:breach=n.seconds
 ck(first>=0. and breach-first>=10. and breach-first<=30.,"10–30 seconds from physical arrival")
 var s:=fixture(31,8);a=s.actors[0]
 var sack_pos:=Vector3(-.55,.061,-10.45)
 var sacks:Array=[{"index":0,"pos":sack_pos,"intact":true}]
 a.phase="sack";a.sack_index=0;a.sack_anchor=sack_pos+Vector3(0.,-.021,-.4);a.sack_start=-1.;a.sack_next=0.;a.pos=Vector3(sack_pos.x,.66,sack_pos.z)
 n={"seed":31,"seconds":40.,"finished":false};var destroy:=0
 for i in range(321,561):
  n.seconds=i*.125
  for cue in R.tick(s,n,stock,{},sacks):
   if cue.kind=="sack_destroy":destroy+=1
 ck(destroy==0,"no premature loss")
 n.seconds=70.125
 for cue in R.tick(s,n,stock,{},sacks):
  if cue.kind=="sack_destroy":destroy+=1
 ck(destroy==1 and s.destroyed_sacks==[0],"single timed loss")
 var stopped:=fixture(31,8);a=stopped.actors[0]
 a.phase="sack";a.sack_index=0;a.sack_anchor=sack_pos+Vector3(0.,-.021,-.4);a.sack_start=40.;a.sack_next=0.;a.pos=Vector3(sack_pos.x,.66,sack_pos.z)
 ck(R.scare(stopped,a.pos,.25)==1,"startled climber")
 n={"seed":31,"seconds":40.,"finished":false};var false_loss:=0
 for i in range(321,641):
  n.seconds=i*.125
  for cue in R.tick(stopped,n,stock,{},sacks):
   if cue.kind=="sack_destroy":false_loss+=1
 ck(false_loss==0 and stopped.destroyed_sacks.is_empty(),"interrupted rummage never loses sack")
 var w:=fixture(34,20)
 a=w.actors[0];a.phase="pressure";a.pressure_portal="left";a.pos=Vector3(-.43,1.30,-4.56)
 n={"seed":34,"seconds":40.,"finished":false}
 n.seconds=40.125;R.tick(w,n,stock,{"left":true})
 ck(a.phase=="enter_room" and a.pos.y>1.0 and not a.inside,"opening window continues actual sill route")
 for i in range(322,400):
  n.seconds=i*.125;R.tick(w,n,stock,{"left":true})
 ck(a.inside,"crosses only opened physical window")
 var h:=fixture(42,8);a=h.actors[0]
 a.phase="inside";a.inside=true;a.pos=R.INSIDE
 ck(R.hit(h,0) and not R.hit(h,0),"hit once permanent")
 n={"seed":42,"seconds":40.,"finished":false}
 for i in range(321,500):
  n.seconds=i*.125;R.tick(h,n,stock,{})
 ck(a.phase=="hide" and a.get("permanent_retreat",false),"hit waits for physical escape")
 for i in range(500,1100):
  n.seconds=i*.125;R.tick(h,n,stock,{"rear":true})
  if a.phase=="gone":break
 ck(a.phase=="gone" and not a.inside,"hit walks exit permanently")
 print("RACCOON DEFEAT ",checks-bad,"/",checks," failures=",fails)
 quit(int(bad>0))
