extends RefCounted
var model_ref
var displaced={}
var archive={}
var schedule_groups=[]
var group_count=0
var group_cursor=0
var max_advance_us=0
var pending_residents={}
func setup(model,_state):
 model_ref=weakref(model)
 rebuild_schedule(model)

func rebuild_schedule(m):
 schedule_groups=[[],[],[],[],[],[],[],[]]
 for id in m.investigation.people:
  schedule_groups[posmod(id.hash(),8)].append(id)
 group_count=m.investigation.people.size()
func snapshot():return {"displaced":displaced.duplicate(true),"archive":archive.duplicate(true)}
func restore(data):displaced=data.get("displaced",{});archive=data.get("archive",{});pending_residents.clear()
func model():return model_ref.get_ref() if model_ref!=null else null
func evacuate(s,zone,old_owner):
 var m=model()
 if m==null:return
 var destination="";var distance=INF
 for t in s.territories.values():
  if t.owner!=old_owner or t.id==zone:continue
  var d=t.control.distance_to(s.territories[zone].control)
  if d<distance:distance=d;destination=t.id
 if destination=="":
  for t in s.territories.values():
   if t.owner=="beaver" and t.id!=zone:destination=t.id;break
 if destination=="":return
 var shelter=s.territories[destination]
 for p in m.investigation.people.values():
  if not p.alive or s.key(p.cell)!=zone:continue
  var route=s.logistics.route(p.position,shelter.control)
  if route.is_empty():continue
  p["previous_address"]=m.investigation.address(p.id);p["refuge_zone"]=destination;p["home_origin"]=p.get("home_origin",p.position)
  p["evac_route"]=Array(route);p["evac_index"]=0;p["physical"]=false;p["missing"]=true;p["state_before_war"]=p.state;p.state="EVACUATING"
  displaced[p.id]={"destination":destination,"origin":zone,"time":s.time}
  m.investigation.record("evac-"+p.id,p.name+" fled "+s.place(zone)+". Refugee registration is available at "+s.place(destination)+".","Displaced witness")
 # Move original papers to a physical archive and leave a physical forwarding copy.
 var clues_moved=false
 for id in m.investigation.clues.keys():
  var paper=m.investigation.clues[id]
  if s.key(paper.cell)!=zone or paper.has("forward"):continue
  var duplicate=paper.duplicate(true);duplicate.id=id+"-forward-"+zone+"-"+str(int(s.time));duplicate["forward"]=destination;duplicate.found=false
  m.investigation.clues[duplicate.id]=duplicate
  paper.cell=shelter.cell;paper.position=shelter.control+Vector2(60,0);paper["archive"]=destination;paper.found=false;archive[id]=destination
  clues_moved=true
 if clues_moved:m.investigation.clue_sites_changed.emit()
 s.event("Residents evacuated and evidence archived from "+s.place(zone)+" to "+s.place(destination))
func advance(s,dt,defer_residents=false):
 var m=model()
 if m==null:return
 var began=Time.get_ticks_usec()
 m.civilians.update_staff(s)
 # Physical residents are driven by their nodes. Far records keep identity, not walks.
 if s.local_simulation_center.is_finite():
  pending_residents.clear()
  max_advance_us=maxi(max_advance_us,Time.get_ticks_usec()-began)
  return
 if group_count!=m.investigation.people.size():rebuild_schedule(m)
 var ids=schedule_groups[group_cursor]
 group_cursor=(group_cursor+1)%schedule_groups.size()
 for id in ids:
  if defer_residents:pending_residents[id]=dt
  else:advance_resident(m,s,id,dt)
 max_advance_us=maxi(max_advance_us,Time.get_ticks_usec()-began)

func pump_residents(s,deadline:int):
 if pending_residents.is_empty():return
 var m=model()
 for id in pending_residents.keys():
  if Time.get_ticks_usec()>=deadline:break
  var dt=pending_residents[id]
  pending_residents.erase(id)
  advance_resident(m,s,id,dt)

func advance_resident(m,s,id,dt):
 var p=m.investigation.people.get(id,{})
 if p.is_empty() or not p.alive:return
 if p.state=="EVACUATING":
  p.state=p.get("state_before_war","CALM")
  p.erase("evac_route");p.erase("evac_index")
 if not p.get("physical",false):
  var elapsed=s.time-p.get("simulated_at",s.time-dt)
  p["simulated_at"]=s.time;m.civilians.advance(p,s,minf(elapsed,8.0))
 p.district=m.investigation.district(p.cell)

func arrive(s,p):
 var m=model();var t=s.territories[p.refuge_zone]
 var chosen=t.control+Vector2(45,30)
 for row in range(9):
  var found=false
  for column in range(9):
   var point=t.control+Vector2((column-4)*80,35+row*80);var cell=Vector2i(point/800)
   if not m.chunks.has(cell) or not t.bounds.grow(-30).has_point(point):continue
   var clear=true
   for building in m.chunks[cell].buildings:
    if building.rect.grow(24).has_point(point):clear=false
   for prop in (m.chunk_at(cell).get("props",[]) if m.world_pack!=null else m.chunk_props(m.chunks[cell])):
    if prop.type not in ["wheat","corn","flowers","roots","garden"] and prop.position.distance_to(point)<42:clear=false
   for other in m.investigation.people.values():
    if other.id!=p.id and other.alive and other.position.distance_to(point)<36:clear=false
   if clear:chosen=point;found=true;break
  if found:break
 m.investigation.move_person(p,chosen);p.cell=Vector2i(chosen/800);p.district=m.investigation.district(p.cell);p.state=p.get("state_before_war","CALM");p.physical=false
 s.event(p.name+" registered at the refugee quarters of "+s.place(t.id))
func on_tick(s):
 # Autonomous special raids prefer custody/convoys over ordinary economic targets.
 if s.target.get("raid_cooldown",0)>0:return
 s.target.raid_cooldown=300.0
 var target_zone=s.key(Vector2i(s.custody_position()/800))
 for f in s.FACTIONS:
  if not s.hostile(f,s.target.owner):continue
  if s.target.state=="In Transit" and not s.target.route.is_empty():
   var point=s.interception_waypoint()
   var best="";var distance=INF
   for t in s.territories.values():
    if t.owner!=f or t.garrison<6:continue
    var d=t.control.distance_to(point)
    if d<distance:distance=d;best=t.id
   if best!="" and distance<3200:
    if s.intercept_convoy(f,best)!="":s.target.raid_cooldown=150;return
  if s.can_attack(f,target_zone):
   var id=s.order(f,target_zone,6)
   if id!="":s.operations[id].purpose="target-raid";s.event(f+" launches a custody operation at "+s.place(target_zone));return
