extends SceneTree
const Data=preload("res://scripts/world/world_data.gd")
const State=preload("res://scripts/strategy/world_state.gd")
const TargetIndex=preload("res://scripts/strategy/vehicle_target_index.gd")
var failures=0
var checks=0

func _initialize():call_deferred("run")

func check(ok,msg):
 checks+=1
 if not ok:failures+=1;push_error("FAIL "+msg)

# Original shipped v0.10.5 schedule (before extracting its decision cache).
func reference_goal(c,p,s)->Vector2:
 if not c.usable(p.get("home_building","")) or (p.get("service","")=="" and not c.usable(p.get("workplace",""))):c.assign(p)
 if not p.has("home_building") or not p.has("workplace"):return p.position
 var vendor=p.get("service","")!=""
 var phase=fposmod(s.time+c.OPEN+(0 if vendor else p.schedule_offset),c.DAY)
 var target=c.home_point(p);p.task="Home"
 if c.usable(p.workplace):
  var work=c.work_point(p)
  var start=c.OPEN-clampf(target.distance_to(work)*1.6/42+25,35,c.OPEN) if vendor else c.OPEN
  if phase>=start and phase<c.CLOSE:
   target=work
   if p.position.distance_to(target)>=45:p.task="Going to work"
   else:p.task="Work" if phase>=c.OPEN else "At workplace"
 if not vendor and phase>=c.CLOSE and phase<c.DAY-15:
  p.task="Walk"
  var zone=s.key(p.home_cell);var choices=s.neighbors(zone);var destination=zone
  if not choices.is_empty():
   var candidate=choices[posmod(p.id.hash(),choices.size())]
   if s.access(p.faction,s.territories[candidate].owner):destination=candidate
  if destination!="frontier":
   var tour=s.streets.tour(destination);target=tour[posmod(p.id.hash()+int(phase/20),tour.size())]
 if p.task=="Home" and p.position.distance_to(target)>45:p.task="Going home"
 var dest=s.key(Vector2i(target/800));var owner=s.territories[dest].owner
 if owner!=p.faction and not s.access(p.faction,owner) and dest!=s.key(p.home_cell):
  target=c.home_point(p);p.task="Home"
 p["destination"]=target
 return target

func run():
 var m=Data.new();m.generate(42)
 var s=State.new();s.setup(m)
 var c=m.civilians
 var people=m.investigation.people.values()
 var picks=[]
 for p in people:
  if p.get("service","")!="" and picks.size()<4:picks.append(p)
 for p in people:
  if p.id.begins_with("citizen-") and picks.size()<12:picks.append(p)
 var sample_steps=0;var reused_steps=0
 for p in picks:
  var plan={}
  var cached=p.duplicate(true);var original=p.duplicate(true)
  var owner=s.territories[s.key(p.home_cell)].owner
  var choices=s.neighbors(s.key(p.home_cell))
  for step in range(1530):
   s.time=step*.5-100
   # Deliberately change position while leaving the schedule unchanged.
   cached.position=c.home_point(p) if step%5==0 else c.work_point(p) if step%5==1 else p.position+Vector2(65,40)
   original.position=cached.position
   if not choices.is_empty() and step==1200:s.territories[choices[0]].owner=p.faction
   if not choices.is_empty() and step==1220:s.territories[choices[0]].owner=owner
   var previous_expiry=plan.get("expires",-INF)
   var before=reference_goal(c,original,s)
   var now=c.goal(cached,s,plan)
   check(before==now and cached.task==original.task,"schedule parity %s step %d"%[p.id,step])
   sample_steps+=1
   if previous_expiry==plan.get("expires",-1):reused_steps+=1
 check(reused_steps>sample_steps*.95,"reuse plans through stable half-second world ticks")
 # A working vendor responds to a destroyed shop and a subsequent restoration at once on the next tick.
 var vendor=picks[0].duplicate(true);var plan={}
 s.time=100
 check(c.goal(vendor,s,plan)==c.work_point(vendor),"vendor reports actual work location")
 c.buildings[vendor.workplace]["destroyed"]=true;s.time+=.5
 check(c.goal(vendor,s,plan)==c.home_point(vendor),"destroyed shop invalidates the plan")
 c.buildings[vendor.workplace]["destroyed"]=false;s.time+=.5
 check(c.goal(vendor,s,plan)==c.work_point(vendor),"restored shop invalidates the plan")
 # Exact candidate set, insertion order, strict distance and bucket movement.
 var index=TargetIndex.new();var nodes={}
 var rng=RandomNumberGenerator.new();rng.seed=302
 for i in range(52):
  var n=Node2D.new();root.add_child(n)
  n.position=Vector2(rng.randf_range(-1200,1200),rng.randf_range(-1200,1200));nodes[i]=n
 nodes[0].position=Vector2(650,0);nodes[1].position=Vector2(-650,0);nodes[2].position=Vector2(-55,0);nodes[3].position=Vector2(55,0)
 var at=index.nearby(nodes,Vector2.ZERO,650.0*650.0,1)
 check(nodes[0] not in at and nodes[1] not in at,"strict sight edge excluded on both sides")
 check(at.find(nodes[2])<at.find(nodes[3]),"equal distance keeps original registry order across buckets")
 nodes[0].position=Vector2(1,1);index.moved(nodes[0])
 check(index.nearby(nodes,Vector2.ZERO,650.0*650.0,1).front()==nodes[0],"crossing into a bucket updates before next AI decision")
 for i in range(450):
  var changed=nodes[rng.randi_range(0,nodes.size()-1)]
  changed.position=Vector2(rng.randf_range(-1200,1200),rng.randf_range(-1200,1200));index.moved(changed)
  var pos=Vector2(rng.randf_range(-1200,1200),rng.randf_range(-1200,1200))
  var radius=rng.randf_range(70,1700) # blind/normal plus an expanded special player range
  var radius_squared=radius*radius
  var expected=nodes.values().filter(func(node):return node.position.distance_squared_to(pos)<radius_squared)
  check(index.nearby(nodes,pos,radius_squared,2+i/100)==expected,"indexed vehicle parity "+str(i))
 for n in nodes.values():n.free()
 print("NEAR_AI_BUDGET checks=",checks," failures=",failures," schedule_reused=",reused_steps,"/",sample_steps)
 quit(failures)
