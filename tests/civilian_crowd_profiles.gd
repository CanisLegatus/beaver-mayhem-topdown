extends SceneTree
const Street=preload("res://scripts/strategy/local_crowd.gd")
const Profile=preload("res://scripts/strategy/civilian_crowd_profile.gd")
const Crowd=preload("res://scripts/transit/metro_commuters.gd")
class Sample:
 var clock_epoch:= -30.
 var phase:=0.
 var current_stop:={"id":"demo","faction":"neutral"}
 var services_plan:={"owners":{"demo":"beaver"},"enabled":false}
 var moving:=false
 var track_side:=0
 var rail_clocks:=[{"current":{"operator_id":"beaver"},"ordinal":0,"entries":[{"line":"A"}]},{"current":{"operator_id":"spacex"},"ordinal":0,"entries":[{"line":"B"}]}]
 var pose:=Vector2.ZERO
 var train:=Node3D.new()
 var gallery:={"other":Node3D.new()}
 var camera:=Camera3D.new()
 func _beaver(p:Vector3,_index:int,par:Node3D)->Sprite3D:
  var n:=Sprite3D.new()
  par.add_child(n)
  n.position=p
  return n
 func _floor(_p:Vector2)->float:return -6.4
var failures:=0
func check(ok:bool,msg:String)->void:
 print("PASS " if ok else "FAIL ",msg)
 failures+=int(not ok)
func _initialize()->void:
 process_frame.connect(_run,CONNECT_ONE_SHOT)
func _run()->void:
 for owner:String in Profile.ORIGINS:
  var totals:Dictionary={}
  for i in 16:
   var origin:=Profile.origin(owner,i,owner)
   totals[origin]=int(totals.get(origin,0))+1
  check(totals.size()==5 and totals[owner]==10,"owner majority and four minorities: "+owner)
 var cell:={"population_density":1.0}
 check(Street.target_count(cell,255.)>Street.target_count(cell,90.) and Street.target_count(cell,390.)==0,
  "evening rush is denser than lunchtime; dusk sends pedestrians home")
 var crowd=Crowd.new()
 var s:=Sample.new()
 var plat:=Node3D.new()
 root.add_child(plat)
 root.add_child(s.train)
 root.add_child(s.gallery.other)
 root.add_child(s.camera)
 s.camera.current=true
 s.camera.position=Vector3(0.,-5.,17.)
 s.camera.rotation.y=PI
 crowd.install(s,plat)
 var rows:Array=crowd.flow.residents
 var platforms:Array=rows.filter(func(r):return r.state=="wait")
 check(platforms.size()==128 and platforms.filter(func(r):return r.side==0).size()==64,"08:00 peak: physical waiting population, 64 per direction")
 check(crowd.flow.batches.values().filter(func(b):return b.layer==0).size()==1,"all ten appearances share one atlas draw batch across both platforms")
 check(Crowd.rush_target(510.)==0 and Crowd.rush_target(90.)==0 and Crowd.rush_target(255.)==48,"overnight and lunch unchanged, evening rush at capacity")
 var slots:=Crowd.waiting_slots()
 var clear:=slots.size()==48
 for j in slots.size():
  var p:Vector2=slots[j]
  clear=clear and absf(p.x)>2.5 and absf(p.x)<14. and p.y>=19.8 and p.y<22.2
  for k in j:clear=clear and p.distance_to(slots[k])>=.64
  for k in 16:clear=clear and p.distance_to(Crowd.legacy_slot(k))>=.64
 check(clear,"waiting bays clear of stairs, benches, transfer ramps, doors and other people")
 check(rows.filter(func(r):return r.aboard).size()==8,"rush includes up to four extras each carriage")
 check(crowd.people.size()==12 and crowd.high_water==12,"physical commuter cap remains 12")
 var entering:Array=crowd.people.filter(func(row):return row.state=="enter")
 var unique_positions:Dictionary={}
 for row in entering:unique_positions[row.node.position]=true
 check(unique_positions.size()==entering.size(),"both platforms spawn walkers in distinct shared concourse lanes")
 var origins:Array=crowd.people.map(func(row):return row.origin)
 check(origins.count("beaver")>6 and origins.has("spacex"),"real walkers are owner weighted including SpaceX")
 check(crowd.people.all(func(person):return person.sprite.texture!=null),"each real walker uses an imported civilian sprite")
 check(Crowd.platform_count(510.)==1 and Crowd.cabin_count(510.)==0,"quiet at midnight")
 var ids:=rows.map(func(r):return r.id)
 s.clock_epoch=510.
 for tick in 32:crowd.flow.demand(s,"beaver")
 check(rows.map(func(r):return r.id)==ids,"at lower demand NO waiting passenger is culled even while offscreen; drains via real boardings")
 # A purely unloading berth looks occupied to the old current!=empty test.
 s.rail_clocks[0].entries=[{"line":"A","alight_only":true}]
 crowd.flow.seed_station(s,"beaver",true)
 for tick in 32:crowd.flow.demand(s,"beaver")
 check(crowd.flow.residents.all(func(r):return r.side==1 and r.line=="B"),"alight-only side has no artificial queue, arrivals await an actual departure")
 quit(failures)
