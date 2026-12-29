extends SceneTree
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
var checks:=0
var bad:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;if bad<15:printerr("FAIL motion ",msg)
func _initialize()->void:_test.call_deferred()
func motion_samples(hz:int)->Array[Vector3]:
 var a:Dictionary=R.seed_state(44,2,0.).actors[0]
 a.pos=Vector3.ZERO;a.pace=.84
 R._path(a,[Vector3(.15,0,0),Vector3(.4,0,0),Vector3(.4,0,2.),Vector3(2.,0,2.)],"yard")
 var last:=0.;var samples:Array[Vector3]=[]
 for i in range(1,hz*4+1):
  var now:=float(i)/float(hz)
  while last+R.STEP<=now+.0000001:last+=R.STEP;R._walk(a,last,{})
  samples.append(R.render_position(a,last,now,{}))
 return samples
func _test()->void:
 var sixty:=motion_samples(60);var thirty:=motion_samples(30)
 var previous:=Vector3.ZERO
 for i in sixty.size():
  var delta:=sixty[i].distance_to(previous)
  ck(delta>0.005 and delta<=.84/60.+.0002,"60 Hz continuous distance incl corners")
  previous=sixty[i]
 for i in thirty.size():ck(thirty[i].distance_to(sixty[2*i+1])<.0002,"same position at matched 30 and 60 Hz times")
 var n:Dictionary=Watch.create_shift(0,23).night
 var v:=R.seed_state(int(n.seed),25,2.)
 var stock:=Stock.fresh();stock.food=5;stock.ammo=20;stock.tea=10;stock.coffee=5
 var routes:Dictionary={};var endpoints:Dictionary={};var left:=false;var right:=false;var any_idle:=false;var floor_only:=true
 for i in range(1,2700):
  n.seconds=i*.125;R.tick(v,n,stock,{"left":true,"right":true,"front":true,"rear":true})
  for a in v.actors:
   if a.inside and a.phase=="inside":
    if not a.path.is_empty():
     endpoints[str(a.path.back())]=true;routes[str(a.path)]=true
     for p in a.path:floor_only=floor_only and p.y<=.20
    else:any_idle=true
   if a.phase=="enter_room" and a.inside:
    left=left or a.path.back()==R.ROOM_POINTS[0]
    right=right or a.path.back()==R.ROOM_POINTS[7]
 ck(floor_only,"floor waypoints only after entering room")
 ck(routes.size()>=15 and endpoints.size()>=8 and left and right and any_idle,"diverse indoor routes, two desk descents, dwell")
 ck(bytes_to_var(var_to_bytes(v))==v and R.valid(v),"routes and forage state preserved")
 var crew:=R.seed_state(44,2,0.);crew.phase="active";crew.last=4.875;crew.service_due=5.
 for a in crew.actors:a.phase="yard";a.pos=Vector3(1.,.04,-8.);a.next=50.
 n.seconds=5.;R.tick(crew,n,stock,{})
 ck(crew.phase=="service" and not crew.service_started and crew.actors[0].phase=="yard","van arrives before crew engages")
 for i in range(41,104):n.seconds=i*.125;R.tick(crew,n,stock,{})
 ck(not crew.service_started,"no scare in crew's actual walk approach")
 n.seconds=13.;R.tick(crew,n,stock,{})
 ck(crew.service_started and crew.actors[0].phase=="escape","crew engagement after eight seconds starts escape")
 # A dog cannot grab a tabletop raccoon; once grounded, contact freezes the
 # same actor in the aisle until the deterministic fight ends.
 var fight:=R.seed_state(44,2,0.);fight.phase="active";fight.last=2.
 var animal:Dictionary=fight.actors[0];animal.inside=true;animal.phase="inside";animal.pos=Vector3(.65,.82,-3.8)
 fight.actors[1].phase="gone"
 ck(R.dog_contact(fight,2.,Vector3(.65,.04,-3.),true)<0,"no tabletop fight")
 animal.pos=R.ROOM_POINTS[5];animal.forage="ammo";animal.loot_next=0.
 ck(R.dog_contact(fight,2.,Vector3(.65,.04,-2.5),true)==0,"grounded fight lock")
 var dog_path:=R.dog_route(Vector3(2.10,.028,-1.35),Vector3(-.45,.04,-2.35))
 ck(not dog_path.is_empty() and dog_path.back().distance_squared_to(Vector3(-.45,.028,-2.35))<.001,"dog bed-to-fight route through aisle")
 var home:=R.dog_route(Vector3(-.45,.028,-2.35),Vector3(2.10,.028,-1.35))
 ck(not home.is_empty() and home.back()==Vector3(2.10,.028,-1.35),"dog returns to bedding via aisle")
 var initial=stock.duplicate();var saved_pos:Vector3=animal.pos
 for i in range(17,70):n.seconds=i*.125;R.tick(fight,n,stock,{})
 ck(animal.pos==saved_pos and stock==initial,"fight target neither moves nor loots")
 # Actual trimesh geometry check of graph with collision shape at both y
 # levels. No mock rectangles or optimistic bounding boxes.
 var t:=Table.new();t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true])
 root.add_child(t);t.setup(Watch.create_shift(0,23),func(_action):pass,false);t.set_process(false)
 await process_frame;ck(Context.checked_in(t),"physical paid guard shift")
 await process_frame;await physics_frame;await physics_frame
 var sphere:=SphereShape3D.new();sphere.radius=.125
 var query:=PhysicsShapeQueryParameters3D.new();query.shape=sphere;query.collision_mask=1<<25
 var world:World3D=t.space.get_world_3d();var edges:=0
 for i in R.ROOM_POINTS.size():
  for j in R.ROOM_EDGES[i]:
   if j<i:continue
   edges+=1;var a:Vector3=R.ROOM_POINTS[i];var b:Vector3=R.ROOM_POINTS[j]
   var steps:=ceili(a.distance_to(b)/.05);var blocked:=false
   for k in range(steps+1):
    var pos:=a.lerp(b,float(k)/float(steps))
    for y in [.18,.34]:
     query.transform=Transform3D(Basis.IDENTITY,Vector3(pos.x,y,pos.z))
     if not world.direct_space_state.intersect_shape(query,1).is_empty():blocked=true
   ck(not blocked,"physical aisle edge %d→%d"%[i,j])
 print("RACCOON MOTION ",checks-bad,"/",checks," routes=",routes.size()," destinations=",endpoints.size()," collision_edges=",edges)
 t.queue_free();await process_frame;quit(int(bad>0))
