extends RefCounted
const DAY=720.0
const OPEN=270.0
const CLOSE=630.0
const VACANCY=DAY*3
const W=preload("res://scripts/strategy/war_balance.gd")
const RoadSearch=preload("res://scripts/strategy/road_search.gd")
const Obstacles=preload("res://scripts/world/obstacles.gd")
const Market=preload("res://scripts/strategy/market_shift.gd")
var market_post:Dictionary={}
const SERVICES={"tavern":"tavern","shop":"armory","workshop":"workshop"}
var service_posts={}
var coverage_clock=0.0
var route_jobs={}
var route_workers=clampi((OS.get_processor_count()-2)/3,1,W.CIVIL_ROUTE_WORKERS)
var route_tasks=preload("res://scripts/world/background_jobs.gd").new()
var route_requests={}
var max_route_slice_us=0
var model
var buildings={}
var home_counts={}
var work_counts={}
var rooms={}
var residents_by_province={}
var ambient_crowd_enabled:=false
func setup(m):
 model=weakref(m);buildings.clear();home_counts.clear();work_counts.clear();rooms.clear();service_posts.clear();coverage_clock=0.0
 for cell in m.chunks:
  for i in range(m.chunks[cell].buildings.size()):
   var b=m.chunks[cell].buildings[i];var id="building-%d-%d-%d"%[cell.x,cell.y,i]
   b["id"]=id;buildings[id]=b
   if SERVICES.has(b.type):service_posts[id]=b
 market_post=Market.prepare(m,service_posts)
func prepare(m,populate_now:bool=true):
 # Fill missing infrastructure deterministically, keeping roads and HQ parking reserved.
 for cell in m.chunks:
  if m.generation==1 and cell.y>=15:continue
  var data=m.chunks[cell]
  if data.buildings.is_empty() and (m.generation<3 or data.biome in ["town","suburb"]):
   var b=m.building(Vector2(cell)*800+Vector2(35,35),"house",m.cell_seed(cell,91))
   b.rect.size=Vector2(240,240);b.form="rectangle";b.cells=[]
   if m.generation<3 or not m.flooded(b.rect):data.buildings.append(b)
 var service_cells=[]
 var profile=preload("res://scripts/strategy/geography.gd").topology(m)
 for y in range(m.province_count):
  for x in range(m.province_count):
   # Keep the three everyday services close to the hub even in a wide province.
   # The extra outer ring adds districts, not a new walking scale.
   var base:Vector2i=profile.center(Vector2i(x,y))-Vector2i.ONE
   if m.generation<3:
    for i in range(3):service_cells.append([base+Vector2i(i,0),i])
   else:
    var parcels=[Vector2i(0,0),Vector2i(1,0),Vector2i(2,0),Vector2i(0,1),Vector2i(2,1),Vector2i(0,2),Vector2i(1,2),Vector2i(2,2)]
    var rng=RandomNumberGenerator.new();rng.seed=m.cell_seed(base,92)
    for i in range(3):service_cells.append([base+parcels.pop_at(rng.randi_range(0,parcels.size()-1)),i])
 if m.generation>=2:
  # Frontier village spacing is a local walking cadence, not a province stride.
  for edge in range(1,m.chunk_count-1,3):
   for side in [Vector2i(edge,0),Vector2i(edge,m.chunk_count-1),Vector2i(0,edge),Vector2i(m.chunk_count-1,edge)]:service_cells.append([side,(edge/3)%3])
 for entry in service_cells:
    var cell=entry[0];var i=entry[1];var data=m.chunks[cell]
    if data.get("district_theme","") in ["beaver","neutral","outcast"]:continue
    var slot=Vector2(510,35)
    if m.generation>=3:
     var alternatives=[Vector2(510,35),Vector2(35,45),Vector2(510,495),Vector2(35,495)]
     if not data.buildings.is_empty():alternatives=[Vector2(35,45),Vector2(510,35),Vector2(510,495),Vector2(35,495)]
     for candidate in alternatives:
      var site=Rect2(Vector2(cell)*800+candidate,Vector2(240,280))
      if m.flooded(site):continue
      slot=candidate
      if data.buildings.all(func(old):return not old.rect.intersects(site.grow(10))):break
    # In the pilot only, the farm yard takes the north-side frontage. Keep the
    # existing service on the other side of the main road, in the same sector.
    var pilot_post:bool=data.get("district_preview",false) and data.biome=="field"
    if pilot_post:slot=Vector2(74,503)
    var b=m.building(Vector2(cell)*800+slot,["tavern","workshop","shop"][i],m.cell_seed(cell,92))
    b.rect.size=Vector2(240,280);b.form="rectangle";b.cells=[]
    if pilot_post and data.get("district_theme","")!="spacex":b["district_service"]=true
    # Only replace a building occupying the same site, before residents are assigned.
    data.buildings=data.buildings.filter(func(old):return not old.rect.intersects(b.rect.grow(10)))
    data.buildings.append(b)
 for data in m.chunks.values():
  m.filter_props(data,func(p):
   for b in data.buildings:
    var entrance=b.rect.position+(preload("res://scripts/world/layouts.gd").door(b) if not b.get("cells",[]).is_empty() else Vector2(120,b.rect.size.y))
    if b.rect.grow(45).has_point(p.position) or Rect2(entrance-Vector2(85,20),Vector2(170,200)).has_point(p.position):return false
   return true)
 if populate_now:setup(m);bootstrap()
func clear_service_approaches(m):
 for b in service_posts.values():
  var portal=door(b)
  var approach=Rect2(portal-Vector2(36,40),Vector2(72,110))
  var first=Vector2i((approach.position/800).floor())
  var last=Vector2i((approach.end/800).floor())
  for y in range(first.y,last.y+1):
   for x in range(first.x,last.x+1):
    var cell=Vector2i(x,y)
    if not m.chunks.has(cell):continue
    var data=m.chunks[cell]
    m.filter_props(data,func(prop):
     return not Obstacles.solid_prop(prop.type) or not approach.intersects(Obstacles.prop_bounds(prop))
    )

func bootstrap():
 var m=model.get_ref()
 for cell in m.chunks:
  if m.generation_cancelled():return
  var data=m.chunks[cell]
  if data.buildings.is_empty():continue
  var homes=data.buildings.filter(func(b):return b.type in ["house","cabin","mansion"])
  if homes.is_empty():
   if m.generation>=8:continue
   homes=data.buildings
  var count=4 if data.biome in ["town","suburb"] else 2
  if data.has("old_hamlet") or data.get("campaign_style","")=="neutral":count=2
  elif data.get("district_theme","")=="neutral":count=3
  for i in range(count):
   var b=homes[i%homes.size()];var id="citizen-%d-%d-%d"%[cell.x,cell.y,i]
   m.investigation.register_resident(id,cell,door(b)+Transform2D(preload("res://scripts/world/lot_orientation.gd").facing(b).angle()-PI*.5,Vector2.ZERO)*Vector2(-70 if i%2==0 else 70,40+i*8),"Resident")
   m.investigation.people[id]["home_cell"]=cell
   if m.generation>=8:m.investigation.people[id]["home_building"]=b.id
   m.investigation.people[id]["fresh_home"]=true
   m.investigation.people[id].cell=Vector2i(m.investigation.people[id].position/800)
   m.investigation.people[id].district=m.investigation.district(m.investigation.people[id].cell)
 for b in service_posts.values():
  var cell=Vector2i(b.rect.position/800)
  var id="vendor-"+b.id
  m.investigation.register_resident(id,cell,door(b)+Vector2(65,0),"Shopkeeper")
  var p=m.investigation.people[id]
  p["home_cell"]=cell;p.cell=Vector2i(p.position/800)
  p["service"]=SERVICES[b.type];p["workplace"]=b.id;p["fresh_home"]=true
 for p in m.investigation.people.values():
  if m.generation_cancelled():return
  assign(p)
  if p.get("fresh_home",false):
   m.investigation.move_person(p,work_point(p) if p.get("service","")!="" else home_point(p));p.cell=Vector2i(p.position/800);p.erase("fresh_home")
  p.district=m.investigation.district(p.cell)
 rebuild_resident_index()

func rebuild_resident_index():
 var m=model.get_ref()
 residents_by_province.clear()
 for p in m.investigation.people.values():
  if not p.id.begins_with("citizen-"):continue
  var zone=m.province(p.get("home_cell",p.cell))
  if not residents_by_province.has(zone):residents_by_province[zone]=[]
  residents_by_province[zone].append(p.id)

# Occupancy is a flag on the existing investigation record, not another NPC pool.
# Only outdoor residents have agents. Nearby actors use real doorway crossings;
# for unobserved, unmaterialized residents, an off-hours address is only nominal.
const RESIDENCE_TYPES := ["house", "cabin", "mansion"]
const VISIT_START := CLOSE + 10.0
const VISIT_END := DAY - 25.0
const PRESENCE_MEMORY := 50.0

func citizen_record(p:Dictionary)->bool:
 return str(p.get("id","")).begins_with("citizen-") and p.get("service","")=="" and p.get("alive",false) and not p.get("missing",false) and p.get("state","")!="EVACUATING"

func nominal_household(p:Dictionary)->bool:
 # Story witnesses/victims, evacuated records and businesses are authoritative.
 # Only unnamed, non-interviewed residence slots become demographic records.
 if not ambient_crowd_enabled or not citizen_record(p) or p.get("occupation","")!="Resident" or p.get("knowledge",[])!=["neighbors"] or not p.get("talked",[]).is_empty() or p.has("indoors_at") or p.has("outdoors_since") or not is_residence(str(p.get("home_building",""))):return false
 var world=model.get_ref()
 if world==null:return false
 # Preview and scenario authors can give an existing citizen slot a proper
 # name. Compare to the seeded generic name, never anonymize an authored one.
 var data=world.investigation
 var h:=absi(str(p.id).hash()+int(world.world_seed))
 var ordinal:=floori(float(h)/float(data.FIRST.size()))
 return p.get("name","")=="%s %s"%[data.FIRST[h%data.FIRST.size()],data.LAST[ordinal%data.LAST.size()]]

func is_residence(id:String)->bool:
 return usable(id) and buildings[id].type in RESIDENCE_TYPES

func phase_for(p:Dictionary,time:float)->float:
 return fposmod(time+OPEN+float(p.get("schedule_offset",0)),DAY)

func current_home(p:Dictionary,s=null)->String:
 if not citizen_record(p):return ""
 if nominal_household(p) and s!=null:
  var day_phase:=fposmod(s.time+OPEN,DAY)
  var dusk:=CLOSE+float(posmod(str(p.id).hash(),16))
  return str(p.home_building) if day_phase<OPEN or day_phase>=dusk else ""
 var recorded:String=p.get("indoors_at","")
 if is_residence(recorded):return recorded
 if p.get("physical",false) or s==null:return ""
 var home:String=p.get("home_building","")
 if not is_residence(home):return ""
 var elapsed:float=s.time-float(p.get("outdoors_since",-INF))
 if elapsed>=0.0 and elapsed<PRESENCE_MEMORY:return ""
 # Legacy saves already parked unmaterialized residents at a real indoor point;
 # let them leave by the same door instead of spawning a node inside the house.
 if not p.has("outdoors_since") and building_at(p.position).get("id","")==home:return home
 var phase:=phase_for(p,s.time)
 if phase<OPEN or phase>=DAY-15.0:return home
 return ""

func home_occupants(building_id:String,s=null)->Array[Dictionary]:
 var result:Array[Dictionary]=[]
 if not is_residence(building_id):return result
 var m=model.get_ref()
 for p in m.investigation.people.values():
  # Apart from matching recorded visitors, only consider this home's tenants.
  if p.get("indoors_at","")!=building_id and p.get("home_building","")!=building_id:continue
  if current_home(p,s)==building_id:
   result.append(p.duplicate(true))
 result.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.id<b.id)
 return result

func visit_target(p:Dictionary,s)->String:
 if not citizen_record(p):return ""
 var home:String=p.get("home_building","")
 if not is_residence(home):return ""
 var phase:=phase_for(p,s.time)
 if phase<VISIT_START or phase>=VISIT_END:return ""
 var day:=floori((s.time+OPEN+float(p.get("schedule_offset",0)))/DAY)
 if posmod(p.id.hash()+day,4)!=0:return ""
 var m=model.get_ref()
 var cell:=Vector2i(buildings[home].rect.position/800)
 var home_door:=door(buildings[home])
 var options:Array[String]=[]
 for y in range(cell.y-1,cell.y+2):
  for x in range(cell.x-1,cell.x+2):
   for b in m.chunks.get(Vector2i(x,y),{}).get("buildings",[]):
    var id:String=b.get("id","")
    if id==home or not is_residence(id):continue
    if home_door.distance_squared_to(door(b))>600.0*600.0:continue
    var zone:String=s.key(Vector2i(b.rect.position/800))
    if zone!=s.key(cell) and not s.access(p.faction,s.territories[zone].owner):continue
    options.append(id)
 if options.is_empty():return ""
 options.sort()
 return options[posmod((p.id+str(day)).hash(),options.size())]

func world_goal(p:Dictionary,s,plan:Dictionary)->Vector2:
 var target:=goal(p,s,plan)
 plan.erase("residence_destination")
 if not citizen_record(p) or plan.is_empty():return target
 var inside_id:String
 var task:String=plan.get("task","")
 if task in ["Home","Forced home"]:
  inside_id=p.get("home_building","")
 elif task=="Walk":
  var day:=floori((s.time+OPEN+float(p.get("schedule_offset",0)))/DAY)
  # Recompute at schedule edges, not each frame. Reject a vanished visit venue.
  var phase:=phase_for(p,s.time)
  var window:=VISIT_START<=phase and phase<VISIT_END
  if not plan.has("visit_day") or plan.visit_day!=day or plan.visit_window!=window:
   plan["visit_day"]=day;plan["visit_window"]=window;plan["visit_target"]=visit_target(p,s)
  inside_id=plan.get("visit_target","")
 elif task in ["Work","At workplace"] and is_residence(p.get("workplace","")):
  # Some legacy home-zone jobs have a residential lot as their workplace.
  # Keep these on the porch rather than animate a second occupant in the room.
  target=door(buildings[p.workplace])
  p["destination"]=target
 if is_residence(inside_id):
  target=door(buildings[inside_id])
  p["destination"]=target
  p["task"]="Visiting" if inside_id!=p.get("home_building","") else "Going home"
  plan["residence_destination"]=inside_id
 return target

func enter_residence(p:Dictionary,id:String,point:Vector2)->bool:
 if not citizen_record(p) or not is_residence(id) or point.distance_squared_to(door(buildings[id]))>10.0*10.0:return false
 p["indoors_at"]=id
 p["physical"]=false
 p["fleeing"]=false
 p["task"]="Home" if id==p.get("home_building","") else "Visiting"
 model.get_ref().investigation.move_person(p,door(buildings[id]))
 p["cell"]=Vector2i(p.position/800)
 p["civil_route"]=[]
 route_jobs.erase(p.id)
 return true

func leave_due(p:Dictionary,id:String,s)->bool:
 if not is_residence(id):return true
 var phase:=phase_for(p,s.time)
 if id!=p.get("home_building",""):return phase>=VISIT_END or phase<VISIT_START
 if phase>=OPEN and phase<CLOSE:return phase>=OPEN+posmod(p.id.hash(),17)
 if phase>=CLOSE and phase<DAY-15.0:return true
 return false

func mark_outdoor(p:Dictionary,time:float)->void:
 if not citizen_record(p):return
 p.erase("indoors_at")
 p["outdoors_since"]=time

func door(b)->Vector2:
 var orientation=preload("res://scripts/world/lot_orientation.gd")
 return b.rect.position+orientation.local_door(b)+orientation.facing(b)*30
func building_at(point:Vector2)->Dictionary:
 var m=model.get_ref()
 var cell=m.chunks.get(Vector2i(point/800.0),{})
 for b in cell.get("buildings",[]):
  if not b.rect.has_point(point):continue
  if b.get("cells",[]).is_empty() or preload("res://scripts/world/lot_orientation.gd").contains(b,point-b.rect.position):return b
 return {}

func doorway_route(from:Vector2,to:Vector2)->Dictionary:
 var origin=building_at(from)
 var destination=building_at(to)
 var exit=PackedVector2Array()
 var entry=PackedVector2Array()
 var same_room=not origin.is_empty() and origin==destination
 if origin==destination:return {"exit":exit,"entry":entry,"same_room":same_room}
 if not origin.is_empty():
  var near_door=door(origin)
  var forward=preload("res://scripts/world/lot_orientation.gd").facing(origin)
  exit=PackedVector2Array([near_door-forward*64,near_door-forward*30,near_door])
 if not destination.is_empty():
  var near_door=door(destination)
  var forward=preload("res://scripts/world/lot_orientation.gd").facing(destination)
  entry=PackedVector2Array([near_door,near_door-forward*30,near_door-forward*64])
 return {"exit":exit,"entry":entry,"same_room":same_room}

func work_point(p)->Vector2:
 return inside(p.workplace,p.get("work_slot",0))
func usable(id)->bool:
 if not buildings.has(id) or buildings[id].get("destroyed",false):return false
 var b=buildings[id];var m=model.get_ref();var cell=Vector2i(b.rect.position/800)
 return b in m.chunks.get(cell,{}).get("buildings",[])
func assign(p):
 var m=model.get_ref();var cell=p.get("home_cell",p.cell)
 var available=m.chunks.get(cell,{}).get("buildings",[]).filter(func(b):return not b.get("destroyed",false))
 if available.is_empty():
  for data in m.chunks.values():
   if not data.buildings.is_empty():
    available=data.buildings.filter(func(b):return not b.get("destroyed",false))
    if not available.is_empty():break
 if available.is_empty():return
 var native_dam:bool=m.chunks.get(cell,{}).has("beaver_dam_site")
 var native_outcast:bool=m.chunks.get(cell,{}).has("outcast_site")
 var native_hamlet:bool=m.chunks.get(cell,{}).has("old_hamlet")
 var homes=available.filter(func(b):return b.type in ["house","cabin","mansion"] and (native_dam or not b.has("beaver_dam_role")) and (native_outcast or not b.has("outcast_role")) and (native_hamlet or not b.has("hamlet_role")))
 if homes.is_empty():
  var best=INF
  for b in buildings.values():
   if b.type not in ["house","cabin","mansion"] or b.get("destroyed",false):continue
   if not native_dam and b.has("beaver_dam_role"):continue
   if not native_outcast and b.has("outcast_role"):continue
   if not native_hamlet and b.has("hamlet_role"):continue
   var distance=b.rect.get_center().distance_squared_to(Vector2(cell)*800+Vector2(400,400))
   if distance<best:homes=[b];best=distance
 if not homes.is_empty() and (not usable(p.get("home_building","")) or buildings[p.home_building].type not in ["house","cabin","mansion"]):p["home_building"]=homes[posmod(p.id.hash(),homes.size())].id
 if not p.has("home_building"):return
 if not p.has("home_slot"):
  p["home_slot"]=home_counts.get(p.home_building,0);home_counts[p.home_building]=p.home_slot+1
 if not usable(p.get("workplace","")) and p.get("service","")=="":p["workplace"]=available[posmod(p.id.hash()+1,available.size())].id
 if not p.has("work_slot"):
  p["work_slot"]=work_counts.get(p.workplace,0);work_counts[p.workplace]=p.work_slot+1
 if not p.has("faction"):p["faction"]=m.owner_at(cell)
 p["home_cell"]=Vector2i(buildings[p.home_building].rect.position/800)
 if not p.has("schedule_offset"):p["schedule_offset"]=posmod(p.id.hash(),65)
 if not p.has("task"):p["task"]="Home"
# Only an active resident owns this optional cache. Persistent records and saves contain no
# scheduler state. Walking/arrival are still evaluated from the resident's real position.
func goal(p,s,plan=null)->Vector2:
 if plan==null:plan={}
 if not schedule_matches(p,s,plan):
  build_schedule(p,s,plan)
 if plan.is_empty():return p.position
 var target:Vector2=plan.target
 var task:String=plan.task
 if task=="At fair" and p.position.distance_squared_to(target)>=8.0*8.0:
  task="Going to fair"
 if task=="Home" and p.position.distance_squared_to(target)>45.0*45.0:
  task="Going home"
 elif task=="Work" or task=="At workplace":
  if p.position.distance_squared_to(target)>=45.0*45.0:task="Going to work"
 p.task="Home" if task=="Forced home" else task
 p["destination"]=target
 return target

func schedule_matches(p,s,plan:Dictionary)->bool:
 if plan.is_empty() or s.time<plan.checked_at or s.time>=plan.expires:return false
 if plan.home!=p.get("home_building","") or plan.work!=p.get("workplace","") or plan.service!=p.get("service","") or plan.faction!=p.get("faction","") or plan.home_slot!=p.get("home_slot",0) or plan.work_slot!=p.get("work_slot",0) or plan.home_cell!=p.get("home_cell",p.cell) or plan.offset!=p.get("schedule_offset",0):return false
 if plan.checked_at==s.time:return true
 # Verify only the two buildings and the access decisions this plan actually depends on.
 # Changes to unrelated territories or line-of-sight geometry do not invalidate a schedule.
 if not usable(plan.home) or plan.work_usable!=usable(plan.work):return false
 for zone in plan.access:
  if plan.access[zone]!=s.access(plan.faction,s.territories[zone].owner):return false
 plan.checked_at=s.time
 return true

func build_schedule(p,s,plan:Dictionary):
 plan.clear()
 if not usable(p.get("home_building","")) or (p.get("service","")=="" and not usable(p.get("workplace",""))):assign(p)
 if not p.has("home_building") or not p.has("workplace"):return
 var vendor=p.get("service","")!=""
 var offset=0 if vendor else p.schedule_offset
 var phase=fposmod(s.time+OPEN+offset,DAY)
 var target=home_point(p);var task="Home"
 var start=OPEN
 var work_usable=usable(p.workplace)
 if work_usable:
  var work=work_point(p)
  if vendor:start=commute_start(p)
  if phase>=start and phase<CLOSE:
   target=work
   task="Work" if phase>=OPEN else "At workplace"
 var market:Dictionary=market_shift_for(p,s)
 if not market.is_empty() and market.venue in ["going","stall"]:
  target=market.point
  task="At fair"
 var decision_access={}
 var phase_end=DAY
 var boundaries:Array=[start,OPEN,CLOSE,DAY-15]
 if not market.is_empty():boundaries.append_array([market.depart,market.start,market.end,market.back])
 for boundary in boundaries:
  if boundary>phase:phase_end=minf(phase_end,boundary)
 if not vendor and phase>=CLOSE and phase<DAY-15:
  task="Walk"
  phase_end=minf(phase_end,(floorf(phase/20.0)+1.0)*20.0)
  var zone=s.key(p.home_cell)
  var choices=s.neighbors(zone);var destination=zone
  if not choices.is_empty():
   var candidate=choices[posmod(p.id.hash(),choices.size())]
   decision_access[candidate]=s.access(p.faction,s.territories[candidate].owner)
   if decision_access[candidate]:destination=candidate
  if destination!="frontier":
   var tour=s.streets.tour(destination);target=tour[posmod(p.id.hash()+int(phase/20),tour.size())]
 var destination_zone=s.key(Vector2i(target/800))
 if destination_zone!=s.key(p.home_cell):
  decision_access[destination_zone]=s.access(p.faction,s.territories[destination_zone].owner)
  if not decision_access[destination_zone]:
   target=home_point(p);task="Forced home"
 plan.merge({"home":p.home_building,"work":p.workplace,"service":p.get("service",""),"faction":p.get("faction",""),"home_slot":p.get("home_slot",0),"work_slot":p.get("work_slot",0),"home_cell":p.get("home_cell",p.cell),"offset":p.get("schedule_offset",0),"work_usable":work_usable,"checked_at":s.time,"expires":s.time+(phase_end-phase),"access":decision_access,"target":target,"task":task})
static func clock_text(time:float)->String:
 var minutes=int(fposmod(time+OPEN,DAY)*1440/DAY)
 return "%02d:%02d"%[minutes/60,minutes%60]

func staff_at(id)->Dictionary:
 var people=model.get_ref().investigation.people
 var original=people.get("vendor-"+id,{})
 return people.get(original.get("replacement_id",""),original)

# Calendar is shared by the exterior sign, the interior counter and the
# actor schedule. Salaried shop workers are not anonymous crowd extras.
static func counter_open(time:float)->bool:
 var phase:=fposmod(time+OPEN,DAY)
 return phase>=OPEN and phase<CLOSE

static func service_hours()->String:
 return "%s–%s"%[clock_text(0.0),clock_text(CLOSE-OPEN)]

func market_shift_for(p:Dictionary,s)->Dictionary:
 var id:String=market_post.get("id","")
 if id.is_empty() or p.get("workplace","")!=id or not usable(id) or not is_managed_staff(p):return {}
 var result:=market_post.duplicate()
 result["venue"]=Market.venue(market_post,fposmod(s.time+OPEN,DAY))
 return result

func market_waypoints(p:Dictionary,s,from:Vector2,to:Vector2)->PackedVector2Array:
 # Optional walk sequence only for this market's one actor. The native street
 # motor still owns every metre and its original door, nav and collisions.
 var shift:=market_shift_for(p,s)
 if shift.is_empty():return PackedVector2Array()
 var points:PackedVector2Array=shift.path
 if shift.venue in ["going","stall"] and to==shift.point:
  if from.distance_squared_to(to)<30.0*30.0:return PackedVector2Array()
  points=points.duplicate()
  points.reverse()
  if building_at(from).get("id","")!=shift.id:
   # If the vendor was already out (cold chunk, recovery from panic), join
   # the closest public point instead of sending them back through the shop.
   var index:=0
   for i in range(1,points.size()):
    if from.distance_squared_to(points[i])<from.distance_squared_to(points[index]):index=i
   points=points.slice(index)
  return points
 if shift.venue in ["returning","counter"] and to==work_point(p) and from.distance_squared_to(shift.point)<100.0*100.0:
  return points
 return PackedVector2Array()

func market_hours()->String:
 if market_post.is_empty():return ""
 return "%s–%s"%[clock_text(float(market_post.start)-OPEN),clock_text(float(market_post.end)-OPEN)]

func fair_status(s)->Dictionary:
 if market_post.is_empty():return {}
 var id:String=market_post.id
 var hours:=market_hours()
 var staff:Dictionary=staff_at(id)
 var shift:Dictionary=market_shift_for(staff,s)
 var venue:String=shift.get("venue","")
 var label:="Ярмарка закрыта · "+hours
 var ready:=false
 var state:="closed"
 if not usable(id):
  state="unavailable";label="Ярмарка недоступна"
 elif staff.is_empty() or not staff.get("alive",false):
  state="vacant";label="Нет продавца · "+hours
 elif staff.get("fleeing",false) and venue in ["going","stall"]:
  state="sheltering";label="Продавец в укрытии · "+hours
 elif venue=="going" or venue=="stall":
  ready=venue=="stall" and staff.get("physical",false) and available_here(staff,s,staff.position)
  state="open" if ready else "commute"
  label=("Ярмарка открыта · " if ready else "Продавец идёт к прилавку · ")+hours
 return {"point":market_post.point,"state":state,"label":label,"ready":ready,"staff_id":staff.get("id","")}

func is_managed_staff(p:Dictionary)->bool:
 var id:String=p.get("workplace","")
 return service_posts.has(id) and p.get("service","")!="" and staff_at(id).get("id","") == p.get("id","?")

func commute_start(p:Dictionary)->float:
 if not usable(p.get("home_building","")) or not usable(p.get("workplace","")):return OPEN
 return OPEN-clampf(home_point(p).distance_to(work_point(p))*1.6/42+25,35,OPEN)

func service_spawn_allowed(p:Dictionary,s,seen:float)->bool:
 if not is_managed_staff(p):return true
 var phase:=fposmod(s.time+OPEN,DAY)
 # A recent, real pedestrian may resume a commute after crossing a chunk
 # boundary. At night a new viewer may not conjure a vendor outside.
 return (phase>=commute_start(p) and phase<CLOSE) or (s.time>=seen and s.time-seen<24.0)

func storefront(id:String,s)->Dictionary:
 if not service_posts.has(id) or not usable(id):
  return {"state":"unavailable","label":"Заведение недоступно","hours":service_hours(),"ready":false}
 var hours:=service_hours()
 if not counter_open(s.time):
  return {"state":"closed","label":"Закрыто · "+hours,"hours":hours,"ready":false}
 var staff:Dictionary=staff_at(id)
 if staff.is_empty():
  return {"state":"vacant","label":"Нет продавца · "+hours,"hours":hours,"ready":false}
 if not staff.get("alive",false):
  var left:=maxi(0,ceili(float(staff.get("died_at",s.time))+VACANCY-s.time))
  return {"state":"vacant","label":"Вакансия · %d:%02d до замены"%[left/60,left%60],"hours":hours,"ready":false}
 if staff.get("fleeing",false):
  return {"state":"sheltering","label":"Продавец в укрытии · "+hours,"hours":hours,"ready":false}
 var market:Dictionary=market_shift_for(staff,s)
 match market.get("venue",""):
  "going":return {"state":"market","label":"Продавец идёт на площадь · "+market_hours(),"hours":hours,"ready":false}
  "stall":return {"state":"market","label":"Продавец на площади · "+market_hours(),"hours":hours,"ready":false}
  "returning":return {"state":"commute","label":"Продавец возвращается с площади · "+hours,"hours":hours,"ready":false}
 if not available(staff,s):
  return {"state":"commute","label":"Продавец идёт на работу · "+hours,"hours":hours,"ready":false}
 return {"state":"open","label":"Открыто · "+hours,"hours":hours,"ready":true,"staff_id":staff.id}

func post_status(id,s)->String:
 return storefront(id,s).label

func update_staff(s):
 if s.time<coverage_clock:return
 coverage_clock=s.time+2.0
 var m=model.get_ref()
 var people:Dictionary=m.investigation.people
 for id in service_posts:
  # Healthy or unstaffed businesses need no expensive authored-site
  # membership/geometry check. Preserve that check for real vacancies.
  var original:Dictionary=people.get("vendor-"+id,{})
  var person:Dictionary=people.get(original.get("replacement_id",""),original)
  if person.is_empty() or person.alive or not usable(id):continue
  if not person.has("died_at"):person["died_at"]=s.time
  if s.time-person.died_at<VACANCY:continue
  var b=service_posts[id]
  var zone=s.key(Vector2i(b.rect.position/800))
  var replacement={};var nearest=INF
  for resident_id in residents_by_province.get(zone,[]):
   var p=m.investigation.people.get(resident_id,{})
   if p.is_empty() or not p.alive or p.get("service","")!="" or s.key(p.home_cell)!=zone:continue
   var distance=p.position.distance_squared_to(b.rect.get_center())
   if distance<nearest:replacement=p;nearest=distance
  if replacement.is_empty():continue
  replacement["service"]=SERVICES[b.type];replacement["workplace"]=id
  replacement["work_slot"]=0;replacement["civil_route"]=[]
  m.investigation.people["vendor-"+id]["replacement_id"]=replacement.id
  s.event(replacement.name+" now works at "+s.place(zone)+" "+b.type)

func _staff_ready(p:Dictionary,s)->bool:
 if not p.get("alive",false) or p.get("service","")=="" or p.get("fleeing",false):return false
 if not usable(p.get("workplace","")):return false
 if buildings[p.workplace].type!={"tavern":"tavern","armory":"shop","workshop":"workshop"}.get(p.service,""):return false
 return counter_open(s.time)

func available(p,s)->bool:
 # Interior/record-only queries must never resolve the fair vendor.
 return available_here(p,s,p.get("position",Vector2.INF),true)

func available_here(p:Dictionary,s,at:Vector2,counter_only:=false)->bool:
 if not _staff_ready(p,s):return false
 # World motion normally mirrors the node into the record each update, but
 # trades freeze motion. Reject either stale side against the same venue.
 var recorded:Vector2=p.get("position",Vector2.INF)
 var shift:=market_shift_for(p,s)
 match shift.get("venue","counter"):
  "stall":
   return not counter_only and at.distance_squared_to(shift.point)<38.0*38.0 and recorded.distance_squared_to(shift.point)<38.0*38.0
  "counter":
   var counter:=work_point(p)
   return at.distance_squared_to(counter)<45.0*45.0 and recorded.distance_squared_to(counter)<45.0*45.0
  _:return false
func needs_route(p,target:Vector2)->bool:
 return p.get("civil_route",[]).is_empty() or not p.get("civil_door_route",false) or p.get("civil_goal",Vector2.INF).distance_to(target)>50

func route_request(p,s,target:Vector2)->Dictionary:
 var doors=doorway_route(p.position,target)
 var start:Vector2=p.position if doors.exit.is_empty() else doors.exit[-1]
 var finish:Vector2=target if doors.entry.is_empty() else doors.entry[0]
 var query=s.logistics.request(start,finish,p.faction)
 query["local_fallback"]=s.key(p.cell)==s.key(Vector2i(target/800))
 return {"query":query,"doors":doors,"target":target,"position":p.position,"faction":p.faction,"roads":s.logistics.roads}

func install_route(p,request:Dictionary,streets:PackedVector2Array):
 var doors=request.doors
 if not streets.is_empty() or doors.same_room:
  var planned=Array(doors.exit)
  planned.append_array(Array(streets))
  planned.append_array(Array(doors.entry))
  planned.append(request.target)
  p["civil_route"]=planned
 p["civil_index"]=0
 p["civil_goal"]=request.target
 p["civil_door_route"]=true

func advance(p,s,dt,plan_now=false):
 if is_residence(p.get("indoors_at","")):return
 var target=goal(p,s)
 if p.get("physical",false) or p.position.distance_to(target)<8:return
 if needs_route(p,target):
  var runtime=s.motion.scheduler.get_ref() if s.motion.scheduler!=null else null
  if not plan_now and is_instance_valid(runtime) and runtime.is_processing():
   route_jobs[p.id]=minf(8.0,dt+route_jobs.get(p.id,0.0))
   return
  var request=route_request(p,s,target)
  var streets=PackedVector2Array() if request.doors.same_room else RoadSearch.route(request.roads,request.query)
  install_route(p,request,streets)
 walk(p,dt)

func walk(p,dt):
 var planned=p.get("civil_route",[])
 var budget=dt*50
 var at:Vector2=p.position
 while budget>0 and p.get("civil_index",0)<planned.size():
  var point=Vector2(planned[p.civil_index]);var distance=at.distance_to(point)
  at=at.move_toward(point,budget);budget-=distance
  if at.distance_to(point)<1:p.civil_index+=1
 if p.get("civil_index",0)>=planned.size():p.civil_route=[]
 model.get_ref().investigation.move_person(p,at)
 p.cell=Vector2i(p.position/800)

func pump_routes(s,deadline:int):
 if route_jobs.is_empty():return
 var began=Time.get_ticks_usec()
 var people=model.get_ref().investigation.people
 for id in route_requests.keys():
  if Time.get_ticks_usec()>=deadline:break
  if not route_tasks.ready(id):continue
  var streets=route_tasks.take(id)
  var request=route_requests[id]
  route_requests.erase(id)
  var p=people.get(id,{})
  if p.is_empty() or not p.alive or p.get("physical",false):
   route_jobs.erase(id)
   continue
  if p.position!=request.position or p.faction!=request.faction:continue
  if not is_same(request.roads,s.logistics.roads) or request.query.allowed!=s.logistics.allowed_zones(p.faction):continue
  if goal(p,s).distance_to(request.target)>50:continue
  install_route(p,request,streets)
  walk(p,route_jobs[id])
  route_jobs.erase(id)
 # queued IDs already in flight accumulate elapsed time until their result is applied.
 for id in route_jobs.keys():
  if route_tasks.tasks.size()>=route_workers or Time.get_ticks_usec()>=deadline:break
  if route_requests.has(id):continue
  var p=people.get(id,{})
  if p.is_empty() or not p.alive or p.get("physical",false):
   route_jobs.erase(id)
   continue
  var target=goal(p,s)
  if p.position.distance_to(target)<8:
   route_jobs.erase(id)
   continue
  if not needs_route(p,target):
   walk(p,route_jobs[id])
   route_jobs.erase(id)
   continue
  var request=route_request(p,s,target)
  if request.doors.same_room:
   install_route(p,request,PackedVector2Array())
   walk(p,route_jobs[id])
   route_jobs.erase(id)
   continue
  route_requests[id]=request
  route_tasks.submit(id,RoadSearch.route.bind(request.roads,request.query))
 max_route_slice_us=maxi(max_route_slice_us,Time.get_ticks_usec()-began)

func stop_routes():
 route_tasks.drain()
 route_requests.clear()
 route_jobs.clear()

func home_point(p)->Vector2:return inside(p.home_building,p.get("home_slot",0))
func inside(id,index)->Vector2:
 var b=buildings[id]
 if not rooms.has(id):
  # Generate geometry once, with exactly the same collision layout as the streamed house.
  var geometry=preload("res://scripts/world/building_geometry.gd").new();geometry.setup(b)
  var candidates=[]
  var portal=door(b)
  var forward=preload("res://scripts/world/lot_orientation.gd").facing(b)
  var center=portal-forward*130
  for y in range(20,int(b.rect.size.y)-20,40):
   for x in range(20,int(b.rect.size.x)-20,40):
    var point=b.rect.position+Vector2(x,y)
    if geometry.contains_floor(point) and not geometry.blocked(point,19) and point.distance_to(portal)>70:candidates.append(point)
  candidates.sort_custom(func(a,c):return a.distance_squared_to(center)<c.distance_squared_to(center))
  if candidates.is_empty():candidates.append(portal-forward*90)
  rooms[id]=candidates
 var slots=rooms[id]
 return slots[posmod(index,slots.size())]
