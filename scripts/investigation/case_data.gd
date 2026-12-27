extends RefCounted
# Persistent facts only. Nodes, UI and active combat belong to runtime systems.
const FIRST=["Gerry","Martha","Elliot","Hazel","Walter","Nora","Arthur","Clara","Oscar","Edith","Felix","Rose"]
const LAST=["Whitmore","Bennett","Hawthorne","Miller","Brooks","Fletcher","Reed","Sullivan","Hayes","Turner","Walsh","Cooper"]
const PREFIX=["Pine","Cedar","Willow","Oak","Maple","Birch","Ash","Elm"]
const SUFFIX=["Hollow","Ridge","Crossing","Valley","Heights","Grove","Meadow","Creek"]

var districts={}
var people={}
var _home_bucket_source:Dictionary={}
var _home_bucket_size:=-1
var _home_buckets:Dictionary={}

func resident_home_buckets()->Dictionary:
 if _home_bucket_size==people.size() and is_same(_home_bucket_source,people):return _home_buckets
 var result:Dictionary={}
 var provinces:Dictionary={}
 var world=model
 for person:Dictionary in people.values():
  var home:Vector2i=person.get("home_cell",person.cell)
  var zone:String=provinces.get(home,"")
  if zone.is_empty():
   zone=world.province(home);provinces[home]=zone
  if not result.has(zone):result[zone]=[]
  result[zone].append(person.id)
 _home_bucket_source=people;_home_bucket_size=people.size();_home_buckets=result
 return _home_buckets

func _reset_home_buckets()->void:
 _home_bucket_source={};_home_bucket_size=-1;_home_buckets={}

# Derived presentation index. The people dictionary remains the save/gameplay authority.
# Index current positions, not home cells: commuters and displaced witnesses may be far away.
const MARKER_CELL_SIZE:=800.0
var _marker_cells:Dictionary={}
var _marker_order:Dictionary={}
var _markers_indexed:=false

static func _marker_cell(at:Vector2)->Vector2i:
 return Vector2i((at/MARKER_CELL_SIZE).floor())

func _index_marker(id:String,at:Vector2)->void:
 if not _marker_order.has(id):_marker_order[id]=_marker_order.size()
 if not at.is_finite():return
 var cell:=_marker_cell(at)
 if not _marker_cells.has(cell):_marker_cells[cell]={}
 _marker_cells[cell][id]=true

func _reset_marker_index()->void:
 _marker_cells.clear();_marker_order.clear();_markers_indexed=false

func move_person(person:Dictionary,at:Vector2)->void:
 # Record exact positions as before; the spatial index only changes at cell boundaries.
 if _markers_indexed:
  var previous:Vector2=person.position
  if previous!=at:
   var previous_cell:=_marker_cell(previous) if previous.is_finite() else Vector2i.MIN
   var next_cell:=_marker_cell(at) if at.is_finite() else Vector2i.MIN
   if previous_cell!=next_cell:
    var id:String=person.id
    if _marker_cells.has(previous_cell):
     _marker_cells[previous_cell].erase(id)
     if _marker_cells[previous_cell].is_empty():_marker_cells.erase(previous_cell)
    _index_marker(id,at)
 person.position=at

func _marker_less(a:String,b:String)->bool:return _marker_order[a]<_marker_order[b]

func nearby_living_people(center:Vector2,radius:float)->Array[String]:
 var result:Array[String]=[]
 if not center.is_finite():return result
 if not _markers_indexed:
  for id in people:_index_marker(id,people[id].position)
  _markers_indexed=true
 var first:=_marker_cell(center-Vector2.ONE*radius)
 var last:=_marker_cell(center+Vector2.ONE*radius)
 var radius_sq:=radius*radius
 for y in range(first.y,last.y+1):
  for x in range(first.x,last.x+1):
   var cell:=Vector2i(x,y)
   if not _marker_cells.has(cell):continue
   for id in _marker_cells[cell]:
    var person:Dictionary=people[id]
    if person.alive and center.distance_squared_to(person.position)<radius_sq:result.append(id)
 # Keep original insertion/draw order, including when overlapping markers cross cells.
 result.sort_custom(_marker_less)
 return result
# Procedural interior-only locals/duty staff use the same persistent HP,
# without making another campaign resident or duplicating a household ID.
var room_vitals:Dictionary={}
var clues={}
var journal={}
var events={}
var found=false
var model_ref
var model:
 get:return model_ref.get_ref()
 set(value):model_ref=weakref(value)
func generate(data):
 _reset_marker_index()
 _reset_home_buckets()
 model=data;districts.clear();people.clear();room_vitals.clear();clues.clear();journal.clear();events.clear();found=false
 var rng=RandomNumberGenerator.new();rng.seed=model.world_seed
 var a=rng.randi_range(0,7);var b=rng.randi_range(0,7)
 for y in range(ceili(model.chunk_count/2.0)):
  for x in range(ceili(model.chunk_count/2.0)):districts[Vector2i(x,y)]="%s %s"%[PREFIX[(x+a)%8],SUFFIX[(y+b)%8]]
 var cells=[Vector2i(model.spawn/800)+Vector2i(1,-1)]
 while cells.size()<7:
  var cell=Vector2i(rng.randi_range(2,model.chunk_count-4),rng.randi_range(2,model.chunk_count-4))
  if model.generation>=3 and not model.dry_story_cell(cell):continue
  if cell not in cells and cell!=model.trump.cell and cell!=model.tavern.cell:cells.append(cell)
 for i in range(cells.size()):
  var cell=cells[i];var id="witness-%d"%i
  if cell!=model.tavern.cell:model.force_building(cell,["house","workshop","tavern"][i%3])
  var base=Vector2(cell)*800
  people[id]={"id":id,"name":"%s %s"%[FIRST[(i+a)%FIRST.size()],LAST[(i+b)%LAST.size()]],"cell":cell,"position":base+Vector2(600,285),"district":district(cell),"occupation":["Resident","Mechanic","Innkeeper"][i%3],"trust":0,"disposition":"Cautious","loyalty":"Corporation" if i==1 else "Local","knowledge":["deliveries","neighbors"],"alive":true,"state":"CALM","outcome":"help" if i==0 else "betray" if i==1 else ["help","evade","unknown"][rng.randi_range(0,2)],"next":"witness-%d"%(1 if i==0 else rng.randi_range(2,6)),"alternate":"witness-%d"%rng.randi_range(0,6),"talked":[]}
  if people[id].get("next","")==id:people[id].next="witness-%d"%((i+1)%7)
  if people[id].get("alternate","")==id:people[id].alternate="witness-%d"%((i+2)%7)
  # Preserve legacy snapshot layout and generation RNG; these records have no field interaction.
  clues["paper-%d"%i]={"id":"paper-%d"%i,"cell":cell,"position":base+Vector2(450,440),"found":false,"to":"witness-%d"%rng.randi_range(0,6),"target":i>=4}
func district(cell:Vector2i)->String:return districts.get(Vector2i(floori(cell.x/2.0),floori(cell.y/2.0)),"Beyond the woodland")
func address(id:String)->String:
 var p=people[id]
 return "%s, %s, %s%s"%[p.name,p.occupation,p.district," (refugee headquarters)" if p.has("refuge_zone") else ""]
func target_description()->String:
 if model.trump.get("state","")=="Awaiting Transfer":return "The visitor left by Roadster. The residence expects his return for further paperwork."
 return "The blond visitor is in %s. %s"%[district(model.trump.cell),"Look for the southern entrance." if model.trump.inside else "Look near the crossroads."]
func record(id:String,text:String,status="Unverified"):
 var category="Documents" if id.begins_with("paper-") else "People" if id.begins_with("witness-") or id.begins_with("lost-") else "Verified facts" if status=="Confirmed" else "Leads / rumours"
 journal[id]={"text":text,"status":status,"category":category}
func talk(id:String,topic:String)->String:
 var p=people[id]
 if not p.alive:return "The witness is dead. Ask another resident."
 if topic not in p.talked:p.talked.append(topic)
 p.trust+=1
 if topic=="Who are you?":return address(id)
 if topic=="What is this place?":return "This is %s. The map shows the surrounding districts and their locations."%p.district
 if topic=="Anything unusual?":return "Try speaking to another witness. The map can help you find residents."
 var index=int(id.trim_prefix("witness-"))
 if topic=="Where is another witness?":
  var next=p.get("next","witness-0");var text="Ask "+address(next)+"."
  record(next,text);return text
 if p.outcome=="betray" and p.state=="CALM":
  p.state="CALLED_SUPPORT";events[id]={"phase":"delay","remaining":5.0,"group":"betray-"+id}
  record("warning-"+id,p.name+" paused and reached for a radio.","Unverified")
  return "Wait here. I need to make a call… [A radio crackles behind the counter.]"
 if p.state=="BETRAYAL_FAILED" or p.outcome=="help":
  if index>=4:
   var text=target_description();record("target",text);return text
  var text="Ask "+address(p.get("next","witness-0"))+"."
  record("lead-"+id,text);return text
 var text="I cannot tell you more. Try asking "+address(p.get("alternate","witness-2"))+"."
 record("lead-"+id,text);return text
const VALIDATION_CELL:=800.
# For Gen11, nearest road nodes and reachability are exact; a source-rooted
# traversal replaces a fresh A* route for every witness and ordinary resident.
func _validation_index(graph:AStar2D)->Dictionary:
 var index:Dictionary={}
 var ordinal:=0
 for id:int in graph.get_point_ids():
  if graph.get_point_connections(id).is_empty():continue
  var point:=graph.get_point_position(id)
  var cell:=Vector2i((point/VALIDATION_CELL).floor())
  if not index.has(cell):index[cell]=[]
  index[cell].append([point,id,ordinal])
  ordinal+=1
 return index

func _validation_nearest(index:Dictionary,p:Vector2)->int:
 var cell:=Vector2i((p/VALIDATION_CELL).floor())
 var best:=INF
 var order:=2147483647
 var id:=-1
 var limit:int=model.chunk_count+1
 for layer in limit:
  for y in range(-layer,layer+1):
   for x in range(-layer,layer+1):
    if maxi(absi(x),absi(y))!=layer:continue
    for row in index.get(cell+Vector2i(x,y),[]):
     var d:=p.distance_squared_to(row[0])
     if d<best or (d==best and int(row[2])<order):
      best=d;id=row[1];order=row[2]
  var lo:=Vector2(cell-Vector2i.ONE*layer)*VALIDATION_CELL
  var hi:=Vector2(cell+Vector2i.ONE*(layer+1))*VALIDATION_CELL
  var unseen:=minf(minf(p.x-lo.x,p.y-lo.y),minf(hi.x-p.x,hi.y-p.y))
  if unseen*unseen>best:break
 return id

func _validation_connected(graph:AStar2D,start:int)->Dictionary:
 if not graph.has_point(start):return {}
 var seen:Dictionary={start:true}
 var queue:Array[int]=[start]
 var i:=0
 while i<queue.size():
  var at:=queue[i];i+=1
  for next:int in graph.get_point_connections(at):
   if seen.has(next):continue
   seen[next]=true;queue.append(next)
 return seen

func validate()->Array:
 var errors=[]
 if not model.chunks.has(model.trump.cell):errors.append("missing target")
 var roads=preload("res://scripts/world/road_network.gd").new();roads.setup(model)
 var origin=roads.nearest(model.spawn)
 var index:Dictionary=_validation_index(roads.graph) if model.generation>=11 else {}
 var reachable:Dictionary=_validation_connected(roads.graph,origin) if model.generation>=11 else {}
 var target:int=_validation_nearest(index,model.trump.position) if model.generation>=11 else roads.nearest(model.trump.position)
 var target_accessible:bool=reachable.has(target) if model.generation>=11 else not roads.graph.get_id_path(origin,target).is_empty()
 if not target_accessible:errors.append("unreachable target")
 for p in people.values():
  var home_cell=p.get("home_cell",p.cell)
  if not model.chunks.has(home_cell) or model.chunks[home_cell].buildings.is_empty():errors.append("missing home")
  var connected:bool=reachable.has(_validation_nearest(index,p.position)) if model.generation>=11 else not roads.graph.get_id_path(origin,roads.nearest(p.position)).is_empty()
  if not connected:errors.append("unreachable witness")
  for key in ["next","alternate"]:
   if p.has(key) and not people.has(p[key]):errors.append("broken witness link")
  if p.district!=district(p.cell):errors.append("wrong address")
 return errors
func civilian_lost(id:String,p:Dictionary,when:float)->void:
 p["died_at"]=when;p["physical"]=false
 record("lost-"+id,str(p.get("name","Житель"))+" is dead. Other witnesses remain available.","Source lost")

func snapshot()->Dictionary:return {"people":people,"room_vitals":room_vitals,"clues":clues,"journal":journal,"events":events,"found":found}
func restore(state:Dictionary):
 _reset_marker_index()
 _reset_home_buckets()
 var vitals:Variant=state.get("room_vitals",{})
 room_vitals=vitals if vitals is Dictionary else {}
 for id in state.get("people",{}):
  if people.has(id):people[id].merge(state.people[id],true)
  else:people[id]=state.people[id]
 for id in state.get("clues",{}):
  if clues.has(id):clues[id].merge(state.clues[id],true)
  else:clues[id]=state.clues[id]
 journal=state.get("journal",{});events=state.get("events",{});found=state.get("found",false)

func register_resident(id:String,cell:Vector2i,pos:Vector2,occupation:String):
 if people.has(id):return
 var hash_value=absi(id.hash()+model.world_seed)
 people[id]={"id":id,"name":"%s %s"%[FIRST[hash_value%FIRST.size()],LAST[int(hash_value/FIRST.size())%LAST.size()]],"cell":cell,"position":pos,"district":district(cell),"occupation":occupation,"trust":0,"disposition":"Reserved","loyalty":"Local","knowledge":["neighbors"],"alive":true,"state":"CALM","outcome":"unknown","talked":[]}
 if _markers_indexed:_index_marker(id,pos)
