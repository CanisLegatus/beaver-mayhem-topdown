extends SceneTree
# Authored Harbor geometry and deterministic surface wave/crossflow cases.
const Lab=preload("res://scripts/jobs/maritime/lab.gd")
const V=preload("res://scripts/jobs/maritime/voyage.gd")
var n:=0
var bad:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,what:String)->void:
 n+=1
 if not ok:bad+=1;printerr("FAIL BERTH ",what)
func _test()->void:
 var boat:=Lab.new();root.add_child(boat)
 var cfg:={"port_id":"north-harbor-authority","voyage_id":1,"fuel":65.,"hull":88.}
 boat.set_voyage(cfg);boat.begin(null,null);boat.set_physics_process(false)
 check(boat.actual_port and not boat.voyage.berth_obstacles.is_empty(),"real authored campaign slip colliders")
 var best:=0.
 var worst:=INF
 for state in [.18,.52,.9]:
  for wait in [0.,1.,3.,5.,12.]:
   for thr in [.25,.5,.75,1.]:
    var v=V.new()
    v.setup(cfg)
    v.berth_obstacles.assign(boat.voyage.berth_obstacles)
    v.sea_state=state;v.sea_target=state
    var started:bool=v.depart()
    var intersects:=false
    for i in int(wait*60.):
     v.advance(1./60.)
     intersects=intersects or v.touches_dock(v.p)
    v.throttle=thr
    for i in 2700:
     v.advance(1./60.)
     intersects=intersects or v.touches_dock(v.p)
    best=maxf(best,v.p.y);worst=minf(worst,v.p.y)
    check(started and not intersects and v.p.y>60. and v.speed>1.0,"sheltered departure no clipping %s / %s / %s -> %s"%[state,wait,thr,v.p])
 var crash=V.new()
 crash.setup(cfg)
 crash.berth_obstacles.assign([Rect2(-4.,10.,8.,8.)])
 crash.depart();crash.throttle=1.
 for i in 240:crash.advance(1./60.)
 check(crash.p.y<5. and not crash.touches_dock(crash.p) and crash.speed<.2 and crash.hull<88.,"actual solid head-on hit still blocks and damages")
 check(crash.current_at(Vector2(0.,120.)).is_equal_approx(V.new().current_at(Vector2(0.,120.))),"unchanged open-water current")
 print("BERTH COLLISION ",n-bad,"/",n," least_n=",worst," max_n=",best)
 boat.queue_free();await process_frame
 quit(int(bad>0))
