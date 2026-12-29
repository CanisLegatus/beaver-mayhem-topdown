extends SceneTree
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
var checks:=0
var bad:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;if bad<=16:printerr("FAIL panic ",msg)
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var count:=25 if "mass" in OS.get_cmdline_user_args() else 8
 var hand:=Watch.create_shift(0,23)
 hand.night.raids=[];hand.night.radio={};hand.night.chatter=[]
 hand.night.raccoons=R.seed_state(int(hand.night.seed),count,2.)
 var t:=Table.new();t.supply_stock=Stock.fresh();t.supply_stock.satiety=90.
 t.durak_wallet.assign([func():return 100,func(_delta):return true]);root.add_child(t);t.setup(hand,func(_action):pass,false);t.set_process(false)
 await process_frame;ck(Context.checked_in(t),"actual paid guard shift")
 var c=t.raccoons;var p=t.cozy.portals
 p.toggle("window_left",Vector3(-1.,0.,-3.1));p.toggle("window_right",Vector3(1.,0.,-3.1))
 for i in 45:await process_frame
 ck(not c.apertures().values().has(true),"physical portals closed before arrival")
 for i in range(1,241):
  t.night.seconds=i*.125;c.advance(.125)
 c.state.service_due=30.125
 var peaks:Dictionary={};var lanes:Dictionary={};var route_sizes:Dictionary={};var previous:Dictionary={};var max_delta:=0.;var max_speed:=0.;var running_ids:Dictionary={};var first_fence:=INF;var last_gone:=0.;var before:Dictionary=c.state.damage.duplicate()
 var floor_segments:=0;var floor_obstructed:=0;var collision_names:Dictionary={}
 await physics_frame;await physics_frame
 var sphere:=SphereShape3D.new();sphere.radius=.125
 var query:=PhysicsShapeQueryParameters3D.new();query.shape=sphere;query.collision_mask=1<<25
 var world:World3D=t.space.get_world_3d()
 for i in range(241,881):
  t.night.seconds=i*.125;c.advance(.125)
  for a:Dictionary in c.state.actors:
   var id:int=a.id;var pos:Vector3=a.pos
   if a.get("panic",false):
    if a.phase=="escape":
     peaks[id]=maxf(float(peaks.get(id,0.)),pos.y)
     if a.has("panic_lane"):
      var lane:int=a.panic_lane;lanes[lane]=int(lanes.get(lane,0))+int(not route_sizes.has(id));route_sizes[id]=a.path.size()
     if previous.has(id):
      var prev:Vector3=previous[id];var d:=prev.distance_to(pos)
      max_delta=maxf(max_delta,d);max_speed=maxf(max_speed,d/.125)
      if pos.y<.10 and prev.y<.10 and d>.12:running_ids[id]=true
      # Do not count stationary/elevated climbing contacts as floor collisions.
      if pos.y<.12 and prev.y<.12 and absf(pos.x)<7.25 and pos.z> -18.03 and pos.z< -4.85 and a.has("panic_lane"):
       floor_segments+=1
       for y in [.18,.34]:
        query.transform=Transform3D(Basis.IDENTITY,Vector3(pos.x,y,pos.z))
        var hit:=world.direct_space_state.intersect_shape(query,1)
        if not hit.is_empty():
         floor_obstructed+=1
         var label:String=str(hit[0].collider.get_parent().name);collision_names[label]=int(collision_names.get(label,0))+1
         if floor_obstructed<=12:print("floor contact id=",id," p=",pos," goal=",a.path[a.index] if a.index<a.path.size() else "none"," collider=",label)
         break
     if pos.y>1.75 and (absf(pos.x)>7.8 or pos.z< -18.45):first_fence=minf(first_fence,t.night.seconds)
    if a.phase=="gone":last_gone=maxf(last_gone,t.night.seconds)
   previous[id]=pos
  if c.state.phase=="done":break
  if i%32==0:await process_frame
 ck(c.state.service_started,"actual PEST engagement")
 ck(c.state.phase=="done" and c.state.actors.all(func(a):return a.phase=="gone"),"all visible actors finish exterior escape")
 ck(lanes.size()==3,"three distinct fence directions")
 ck(peaks.values().filter(func(y):return y>1.75).size()>=count-1,"each physical escape ascends a real rail")
 ck(c.state.actors.all(func(a):return absf(a.pos.x)>8.06 or a.pos.z< -18.76),"actual final exterior position, never popup disappearance")
 ck(max_delta<.5 and max_speed>2.1,"fast but physically continuous displacement")
 ck(running_ids.size()>=count-1,"independent fast run for every animal")
 ck(route_sizes.values().all(func(n):return n<=24) and R.valid(c.state),"saved path and completed state valid")
 ck(c.state.damage==before,"no more supply damage after service arrives")
 ck(first_fence<c.state.service_at+17.,"first panic fence crest quickly after engagement")
 ck(floor_obstructed<=maxi(2,roundi(floor_segments*.02)),"sampled floor path avoids actual obstacles")
 print("RACCOON PANIC ",checks-bad,"/",checks," cast=",count," exits=",lanes," crests=",peaks.values().filter(func(y):return y>1.75).size()," max m/s=",snappedf(max_speed,.01)," floor blocked=",floor_obstructed,"/",floor_segments," ",collision_names," first crest at +",snappedf(first_fence-c.state.service_at,.01)," last exit at +",snappedf(last_gone-c.state.service_at,.01))
 t.queue_free();await process_frame;await process_frame;quit(int(bad>0))
