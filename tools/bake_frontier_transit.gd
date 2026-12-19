extends SceneTree
# Bake after the metropolis and home atlas. Exact seed 60 only.
const Pack=preload("res://scripts/world/fixed_world_pack.gd")
const Companion=preload("res://scripts/world/frontier_transit_pack.gd")
const Roads=preload("res://scripts/world/road_network.gd")
const Belt=preload("res://scripts/transit/metro_belt.gd")
const District=preload("res://scripts/world/campaign_districts.gd")
const Obstacles=preload("res://scripts/world/obstacles.gd")
const Homes=preload("res://scripts/home/residence_atlas.gd")
const C:=800.
const STEP:=100.
const WIDTH:=160.
const MetroNames=preload("res://scripts/transit/metro_names.gd")
const NAME_BY_HAMLET:=["wilddam","wildroad","wildspit","wildquarry","wildmarket","wildpine","wildmeadow","wildford",
 "wildfarm","wildbed","wildbirch","wildmill","wildport","wildgully"]
const NAMES:=["Север пустоши","Восток пустоши","Юг пустоши","Запад пустоши"]
const BIG_KEYS:=["3-0","6-3","3-6","0-3"]
const TINT:=[Color("f6a96a"),Color("c68ffa"),Color("f9d65d"),Color("5ae0a6")]
var m
var archive
var native
var bus:AStar2D
var wide_ids:PackedInt64Array
var indexed={}
var zones:Array[Array]=[[],[],[],[]]
var neutral:=[]
var stops:={}
var lines:=[]
var valid:=[]
var legs:={}
var headings:={}
var transfers:={}
var active:={}
var first_new:int
var previous:Dictionary
var before_stops:Dictionary={}

func _initialize():run.call_deferred()
func fail(text:String):
 push_error("FRONTIER_TRANSIT_BAKE "+text);quit(2)

func run():
 m=preload("res://scripts/world/world_data.gd").new();archive=Pack.new()
 if not archive.open_into(m) or not archive.install_metropolis(m):fail(str(archive.failed));return
 native=m.country
 first_new=native.preview_next_id;previous=native.segments.duplicate(true)
 rebuild_bus()
 var h:=0
 for p:Vector2 in m.hamlets:
  if m.province(cell(p))!="frontier":continue
  var label:String=MetroNames.NAMES[NAME_BY_HAMLET[h]] if h<NAME_BY_HAMLET.size() else "Форпост %d"%(h+1)
  var id:=near_node(p,760.)
  if id<0:
   if not connect_village(p):fail("no dry connector for "+label);return
   rebuild_bus()
   id=near_node(p,760.)
  if id<0:fail("no roadside node for "+label);return
  neutral.append({"name":label,"place":p,"n":h,"road":bus.get_point_position(id),"side":sector(p)})
  h+=1
 if not active.is_empty():
  native._preview_planarize(active);native._preview_reindex();rebuild_bus()
 for s:Dictionary in m.baked_transit.stops:
  before_stops[s.id]=s
 for v:Dictionary in neutral:
  var road_id:=near_node(v.road,140.)
  if road_id<0:fail(v.name+" disconnect after planarize");return
  var name:String=v.name
  var bus_site:=site(v.place,road_id,false)
  var metro_site:=site(v.place,road_id,true,bus_site.get("position",Vector2.INF))
  if metro_site.is_empty():
   metro_site=site(v.place,road_id,true)
   bus_site=site(v.place,road_id,false,metro_site.get("position",Vector2.INF))
  if bus_site.is_empty() or metro_site.is_empty():
   fail("no safe pair near %s bus=%s metro=%s"%( [name,bus_site,metro_site]));return
  var bid:="bus:frontier-%02d"%v.n;var mid:="metro:frontier-%02d"%v.n
  var entries:=v.duplicate()
  entries.bus=bid;entries.metro=mid;entries.lots=count_lots(v.place)
  entries.distance_bus=v.place.distance_to(bus_site.position);entries.distance_metro=v.place.distance_to(metro_site.position)
  install_stop(bus_site,bid,"bus",name);install_stop(metro_site,mid,"metro",name)
  if v.n<NAME_BY_HAMLET.size():stops[mid].pa_key=NAME_BY_HAMLET[v.n]
  headings[bid]=bus_site.heading
  zones[v.side].append(entries)
 for i in zones.size():
  if not route(i):fail("empty or disconnected zone %d"%i);return
 var coverage:=coverage_rows
 var diff:Dictionary={"add":{},"remove":[],"points":{}}
 for key:Vector2i in previous:
  if not native.segments.has(key):diff.remove.append(key)
 for key:Vector2i in native.segments:
  if previous.has(key) and previous[key]==native.segments[key]:continue
  diff.add[key]=native.segments[key]
  for id:int in [key.x,key.y]:
   if id>=first_new:diff.points[id]=native.graph.get_point_position(id)
 var net:Dictionary={"stops":stops.values(),"lines":lines,"valid":valid,"legs":legs,"headings":headings,"transfers":transfers}
 var result:=Companion.write(m,archive,{"road":diff,"net":net,"coverage":coverage})
 print("FRONTIER_TRANSIT_BAKE hamlets=",coverage.size()," branches=",NAMES.size()," roads_added=",diff.add.size()," result=",result)
 for row:Dictionary in coverage:print("FRONTIER_SERVES ",row.name," lots=",row.lots," bus_distance=",roundi(row.distance_bus)," rail_distance=",roundi(row.distance_metro))
 quit(0 if result==OK else 3)

func rebuild_bus():
 var roads:=Roads.new();roads.setup(m)
 var graph:=roads.bus_graph()
 # Keep choices on the same road component as the canonical outer bus.
 var hub:Dictionary=m.baked_transit.stops.filter(func(a):return a.id=="bus:zone-3-0").front()
 var src:=graph.get_closest_point(hub.road_position)
 var seen:Dictionary={src:true};var queue:Array[int]=[src];var i:=0
 while i<queue.size():
  for n:int in graph.get_point_connections(queue[i]):
   if not seen.has(n):seen[n]=true;queue.append(n)
  i+=1
 bus=AStar2D.new();bus.reserve_space(queue.size())
 for id in queue:bus.add_point(id,graph.get_point_position(id))
 for id in queue:
  for next:int in graph.get_point_connections(id):
   if id<next and seen.has(next):bus.connect_points(id,next)
 wide_ids=bus.get_point_ids()

static func cell(p:Vector2)->Vector2i:return Vector2i((p/C).floor())
func sector(p:Vector2)->int:
 var d:Vector2=p-Vector2.ONE*m.world_size()*.5
 if absf(d.x)>absf(d.y):return 1 if d.x>0 else 3
 return 2 if d.y>0 else 0

func near_node(p:Vector2,d:float)->int:
 var id:=bus.get_closest_point(p)
 if bus.get_point_position(id).distance_to(p)>d:return -1
 return id

func grid(p:Vector2)->Vector2i:return Vector2i((p/STEP).floor())
func world(p:Vector2i)->Vector2:return Vector2(p)*STEP+Vector2.ONE*STEP*.5

func build_index(c:Vector2i)->Array:
 if indexed.has(c):return indexed[c]
 var a:Array=[]
 for yy in range(c.y-1,c.y+2):
  for xx in range(c.x-1,c.x+2):
   for b:Dictionary in m.chunks.get(Vector2i(xx,yy),{}).get("buildings",[]):a.append(b.rect)
 for b:Dictionary in Homes.SITES.values():
  var r:Rect2=b.rect
  if cell(r.position).distance_to(c)<3:
   a.append(r.grow(34.));a.append(Rect2(b.door,Vector2.ZERO).expand(b.path).grow(36.))
 for b:Dictionary in m.bases.values():
  if Vector2i(b.cell).distance_to(c)<3:a.append(b.rect);a.append(b.parking)
 for s:Dictionary in m.baked_transit.stops:
  if cell(s.position).distance_to(c)<3:
   a.append(s.get("footprint",Rect2(Vector2(s.position)-Vector2.ONE*45.,Vector2.ONE*90.)))
 indexed[c]=a
 return a

func point_clear(at:Vector2,padding:float)->bool:
 if not Rect2(Vector2.ZERO,Vector2.ONE*m.world_size()).grow(-padding-2.).has_point(at):return false
 var box:=Rect2(at-Vector2.ONE*padding,Vector2.ONE*padding*2.)
 if m.flooded(box):return false
 for r:Rect2 in build_index(cell(at)):
  if r.intersects(box):return false
 return true

func connect_village(p:Vector2)->bool:
 var candidates:Array[Dictionary]=[]
 var seen:={}
 for id:int in wide_ids:
  var q:=bus.get_point_position(id);var dist:=q.distance_squared_to(p)
  if dist>48000.*48000. or not point_clear(q,84.):continue
  var key:=Vector2i((q/600.).floor())
  if not seen.has(key) or dist<seen[key].dist:seen[key]={"p":q,"dist":dist}
 candidates.assign(seen.values());candidates.sort_custom(func(a,b):return a.dist<b.dist)
 for i in mini(32,candidates.size()):
  var target:Vector2=candidates[i].p
  if target.distance_to(p)>28000. and i>10:break
  var path:=grid_path(p,target)
  if path.is_empty():continue
  var prev_id:int=native._preview_point(target)
  for j in range(path.size()-1,-1,-1):
   var at:=path[j];var next:int=native._preview_point(at)
   native._preview_add_edge(prev_id,next,WIDTH,true);prev_id=next;active[cell(at)]=true
  print("FRONTIER_NEW_ROAD from=",path[0]," join=",target," nodes=",path.size())
  return true
 return false

func grid_path(p:Vector2,target:Vector2)->PackedVector2Array:
 var a:=grid(p);var b:=grid(target)
 var r:=Rect2i(a.min(b),(a-b).abs()+Vector2i.ONE).grow(24)
 r=r.intersection(Rect2i(Vector2i.ZERO,Vector2i.ONE*int(m.world_size()/STEP)))
 var field:=AStarGrid2D.new()
 field.region=r;field.cell_size=Vector2.ONE*STEP;field.offset=Vector2.ONE*STEP*.5
 field.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER;field.update()
 for y in range(r.position.y,r.end.y):
  for x in range(r.position.x,r.end.x):
   var k:=Vector2i(x,y)
   if not point_clear(world(k),136.):field.set_point_solid(k,true)
 if field.is_point_solid(b):
  # Only the existing road node is lenient; every new approach square
  # certainly holds the full painted cross-section and two drive lanes.
  if not point_clear(world(b),86.):return PackedVector2Array()
  field.set_point_solid(b,false)
 for reach in range(0,7):
  for y in range(-reach,reach+1):
   for x in range(-reach,reach+1):
    if maxi(absi(x),absi(y))!=reach:continue
    var u:=a+Vector2i(x,y)
    if not r.has_point(u) or field.is_point_solid(u) or m.province(cell(world(u)))!="frontier":continue
    var path:=field.get_point_path(u,b)
    if not path.is_empty() and path[0].distance_to(p)<745.:return path
 return PackedVector2Array()

func free_props(at:Vector2,radius:float)->bool:
 for y in range(cell(at).y-1,cell(at).y+2):
  for x in range(cell(at).x-1,cell(at).x+2):
   var k:=Vector2i(x,y)
   if not m.topology.world.has_point(k):return false
   for prop:Dictionary in m.chunk_at(k).get("props",[]):
    if Obstacles.solid_prop(prop.type) and Obstacles.prop_bounds(prop).grow(radius).has_point(at):return false
 return true

func site(hi:Vector2,road_id:int,metro:bool,other:Vector2=Vector2.INF)->Dictionary:
 var closest:=bus.get_point_position(road_id)
 var candidates:Array[Dictionary]=[]
 for id:int in wide_ids:
  var w:=bus.get_point_position(id)
  if w.distance_to(hi)>1230. or m.province(cell(w))!="frontier":continue
  candidates.append({"id":id,"pos":w,"rank":w.distance_squared_to(closest)})
 candidates.sort_custom(func(a,b):return a.rank<b.rank)
 for s:Dictionary in candidates:
  var p:Vector2=s.pos
  for next:int in bus.get_point_connections(s.id):
   var axis:Vector2=p.direction_to(bus.get_point_position(next))
   if axis.is_zero_approx():continue
   for sign_:float in [-1.,1.]:
    var n:=axis.orthogonal()*sign_
    for dist:float in ([184.,214.,251.,290.,326.,360.,434.,480.] if metro else [148.,166.,184.,212.,232.]):
     for along:float in [0.,36.,-36.,64.,-64.,96.,-96.,144.,-144.,200.,-200.]:
      var at:=p+n*dist+axis*along
      if at.distance_to(hi)>1400. or m.province(cell(at))!="frontier":continue
      if other.is_finite() and at.distance_to(other)<166.:continue
      if not point_clear(at,90. if metro else 49.):continue
      var safe:=true
      for seg:Dictionary in native.nearby_segments(cell(at)):
       var q:=Geometry2D.get_closest_point_to_segment(at,seg.a,seg.b)
       if q.distance_to(at)<float(seg.width)*.5+(96. if metro else 66.):safe=false;break
      if not safe or not free_props(at,60. if metro else 49.):continue
      var entry:=at+at.direction_to(p)*(40. if metro else 0.)
      var throat:=entry.move_toward(p,entry.distance_to(p)*.54)
      if not point_clear(throat,24.) or not free_props(throat,20.):continue
      var heading:=axis if axis.orthogonal().dot(n)>0. else -axis
      return {"position":at,"road_position":p,"road_id":s.id,"street_entrance":entry,"heading":heading}
 return {}

func install_stop(s:Dictionary,id:String,mode:String,name:String):
 s.merge({"id":id,"name":name,"mode":mode,"zone":"frontier","province":"frontier","faction":"neutral"})
 if mode=="metro":
  s.footprint=Rect2(s.position-Vector2.ONE*66.,Vector2.ONE*132.)
  s.access_path=PackedVector2Array([s.street_entrance,s.road_position])
  s.transfer_lines=[]
 else:s.erase("street_entrance") # The real coach door supplies its live exit coordinate.
 stops[id]=s

func add_line(mode:String,id:String,name:String,ids:Array,side:int):
 var data:Dictionary={"id":id,"mode":mode,"name":name,"stop_ids":ids,"frontier_transport":true}
 if mode=="metro":
  data.circular=false;data.tint=TINT[side]
  for s:String in ids:
   if stops.has(s):stops[s].transfer_lines.append(id)
   else:transfers[s]=[id]
 else:data.bus_headway=120.0
 lines.append(data);valid.append(id)

func route(i:int)->bool:
 var z:=zones[i]
 if z.is_empty():return false
 var key:String=BIG_KEYS[i]
 var bus_hub:String="bus:zone-"+key
 var rail_hub:String="metro:zone-"+key
 if not before_stops.has(bus_hub) or not before_stops.has(rail_hub):return false
 var site_hub:Vector2=before_stops[bus_hub].road_position
 var index:=bus.get_closest_point(site_hub)
 var bus_list:Array=[bus_hub];var rail_list:Array=[rail_hub]
 # Greedy nearest next settlement, beginning at the live outer interchange.
 # One route touches each normal public hamlet once, with a timed return.
 while not z.is_empty():
  z.sort_custom(func(a,b):return site_hub.distance_squared_to(a.road)<site_hub.distance_squared_to(b.road))
  var v:Dictionary=z.pop_front()
  var next:int=stops[v.bus].road_id
  var path:=bus.get_point_path(index,next)
  if path.size()<2:return false
  var a:String=bus_list[-1];var b:String=v.bus
  legs[a+">"+b]=path
  path=path.duplicate();path.reverse();legs[b+">"+a]=path
  bus_list.append(v.bus);rail_list.append(v.metro)
  site_hub=v.road;index=next
  coverage_rows.append(v)
 add_line("bus","bus:П%d"%(i+1),"Автобус "+NAMES[i],bus_list,i)
 add_line("metro","metro:П%d"%(i+1),"Метро "+NAMES[i],rail_list,i)
 return true

var coverage_rows:Array[Dictionary]=[]
func count_lots(at:Vector2)->int:
 var n:=0
 for r:Rect2 in build_index(cell(at)):
  if r.get_center().distance_to(at)<1600.:n+=1
 return n
