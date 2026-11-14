extends RefCounted
const DAY=360.0
var model
var buildings={}
func setup(m):
 model=weakref(m);buildings.clear()
 for cell in m.chunks:
  for i in range(m.chunks[cell].buildings.size()):
   var b=m.chunks[cell].buildings[i];var id="building-%d-%d-%d"%[cell.x,cell.y,i]
   b["id"]=id;buildings[id]=b
func prepare(m):
 # Fill missing infrastructure deterministically, keeping roads and HQ parking reserved.
 for cell in m.chunks:
  if cell.y>=15:continue
  var data=m.chunks[cell]
  if data.buildings.is_empty():
   var b=m.building(Vector2(cell)*800+Vector2(35,35),"house",m.cell_seed(cell,91))
   b.rect.size=Vector2(240,240);b.form="rectangle";b.cells=[];data.buildings.append(b)
 for y in range(5):
  for x in range(5):
   for i in range(3):
    var cell=Vector2i(x*3+i,y*3);var data=m.chunks[cell]
    var b=m.building(Vector2(cell)*800+Vector2(510,35),["tavern","workshop","shop"][i],m.cell_seed(cell,92))
    b.rect.size=Vector2(240,280);b.form="rectangle";b.cells=[]
    # Only replace a building occupying the same site, before residents are assigned.
    data.buildings=data.buildings.filter(func(old):return not old.rect.intersects(b.rect.grow(10)))
    data.buildings.append(b)
 for data in m.chunks.values():
  data.props=data.props.filter(func(p):
   for b in data.buildings:
    var entrance=b.rect.position+(preload("res://scripts/world/layouts.gd").door(b) if not b.get("cells",[]).is_empty() else Vector2(120,b.rect.size.y))
    if b.rect.grow(45).has_point(p.position) or Rect2(entrance-Vector2(85,20),Vector2(170,200)).has_point(p.position):return false
   return true)
 setup(m);bootstrap()
func bootstrap():
 var m=model.get_ref()
 for cell in m.chunks:
  var data=m.chunks[cell]
  if data.buildings.is_empty():continue
  var homes=data.buildings
  var count=4 if data.biome in ["town","suburb"] else 2
  for i in range(count):
   var b=homes[i%homes.size()];var id="citizen-%d-%d-%d"%[cell.x,cell.y,i]
   m.investigation.register_resident(id,cell,door(b)+Vector2(-70 if i%2==0 else 70,40+i*8),"Resident")
   m.investigation.people[id]["home_cell"]=cell
   m.investigation.people[id].cell=Vector2i(m.investigation.people[id].position/800)
   m.investigation.people[id].district=m.investigation.district(m.investigation.people[id].cell)
  for b in homes:
   if b.type not in ["tavern","shop","workshop"]:continue
   var id="vendor-"+b.id
   m.investigation.register_resident(id,cell,door(b)+Vector2(65,0),"Shopkeeper")
   var p=m.investigation.people[id];p["home_cell"]=cell;p.cell=Vector2i(p.position/800);p["service"]={"tavern":"tavern","shop":"armory","workshop":"workshop"}[b.type];p["workplace"]=b.id
 for p in m.investigation.people.values():
  assign(p);p.district=m.investigation.district(p.cell)
func door(b)->Vector2:
 return b.rect.position+(preload("res://scripts/world/layouts.gd").door(b) if not b.get("cells",[]).is_empty() else Vector2(120,b.rect.size.y))+Vector2(0,30)
func work_point(p)->Vector2:
 return door(buildings[p.workplace])+Vector2(65 if p.get("service","")!="" else -65,0)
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
 if not usable(p.get("home_building","")):p["home_building"]=available[posmod(p.id.hash(),available.size())].id
 if not usable(p.get("workplace","")):p["workplace"]=available[posmod(p.id.hash()+1,available.size())].id
 if not p.has("faction"):p["faction"]="neutral" if cell.x>=15 or cell.y>=15 else "beaver" if cell.y>=9 else "redneck" if cell.x<6 else "spacex"
 p["home_cell"]=Vector2i(buildings[p.home_building].rect.position/800)
 if not p.has("schedule_offset"):p["schedule_offset"]=posmod(p.id.hash(),65)
 if not p.has("task"):p["task"]="Home"
func goal(p,s)->Vector2:
 assign(p)
 var phase=fposmod(s.time+p.schedule_offset,DAY)
 var target=door(buildings[p.home_building])-Vector2(0,90);p.task="Home"
 if phase>=55 and phase<235:
  target=work_point(p);p.task="Work" if p.position.distance_to(target)<45 else "Going to work"
 elif phase>=235 and phase<305:
  p.task="Walk"
  var zone=s.key(p.home_cell)
  # Deterministic excursion to an accessible neighbor; reevaluate ownership each tick.
  var choices=s.neighbors(zone);var destination=zone
  if not choices.is_empty():
   var candidate=choices[posmod(p.id.hash(),choices.size())]
   if s.access(p.faction,s.territories[candidate].owner):destination=candidate
  if destination!="frontier":
   var tour=s.streets.tour(destination);target=tour[posmod(p.id.hash()+int(phase/20),tour.size())]
 if p.task=="Home" and p.position.distance_to(target)>45:p.task="Going home"
 var destination_owner=s.territories[s.key(Vector2i(target/800))].owner
 if destination_owner!=p.faction and not s.access(p.faction,destination_owner) and s.key(Vector2i(target/800))!=s.key(p.home_cell):
  # Residents remain local after occupation. They retain identities and safe local work.
  target=door(buildings[p.home_building]);p.task="Home"
 p["destination"]=target
 return target
func available(p,s)->bool:
 if not p.get("alive",false) or p.get("service","")=="":return false
 if not usable(p.get("workplace","")):return false
 if buildings[p.workplace].type!={"tavern":"tavern","armory":"shop","workshop":"workshop"}.get(p.service,""):return false
 var target=goal(p,s)
 return p.task=="Work" and p.position.distance_to(target)<45 and not p.get("fleeing",false)
func advance(p,s,dt):
 var target=goal(p,s)
 if p.get("physical",false):return
 if p.position.distance_to(target)<8:return
 var planned=p.get("civil_route",[])
 if planned.is_empty() or p.get("civil_goal",Vector2.INF).distance_to(target)>50:
  planned=Array(s.logistics.route(p.position,target,p.faction))
  # Occupied residents may still walk their own streets to home/work.
  if planned.is_empty() and s.key(p.cell)==s.key(Vector2i(target/800)):planned=Array(s.logistics.route(p.position,target))
  if not planned.is_empty():planned.append(target)
  p["civil_route"]=planned;p["civil_index"]=0;p["civil_goal"]=target
 var budget=dt*50
 while budget>0 and p.get("civil_index",0)<planned.size():
  var point=Vector2(planned[p.civil_index]);var distance=p.position.distance_to(point)
  p.position=p.position.move_toward(point,budget);budget-=distance
  if p.position.distance_to(point)<1:p.civil_index+=1
 if p.get("civil_index",0)>=planned.size():p.civil_route=[]
 p.cell=Vector2i(p.position/800)
