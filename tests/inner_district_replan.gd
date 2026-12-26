extends SceneTree
# Reads and exercises the same runtime archive used by the game. Compare the
# exact playable V3 and opt-in V4 atlas, without touching user data or saves.
const Loader=preload("res://scripts/world/experiment_loader.gd")
const D=preload("res://scripts/world/inner_district_pack.gd")
const O=preload("res://scripts/world/lot_orientation.gd")
const Geometry=preload("res://scripts/world/campaign_districts.gd")
var checks:=0
var bad:=0

func test(passed:bool,n:String)->void:
 checks+=1
 if not passed:bad+=1;printerr("FAIL ",n)

func _initialize():run.call_deferred()

func covered(model)->Dictionary:
 var result={"count":0,"near":0,"far":0,"none":0,"houses_far":0,"by_zone":{},"strata":{}}
 var inhabited:Dictionary={}
 for p:Dictionary in model.investigation.people.values():
  if p.get("alive",false) and not p.get("home_building","").is_empty():inhabited[p.home_building]=true
 for b in model.civilians.buildings.values():
  var p:Vector2=b.rect.position+O.local_door(b)
  var c:=D.cell(p);var z:Vector2i=model.topology.zone(c)
  if z.x<0:continue
  var dist:=INF
  for e in model.country.nearby_segments(c):
   dist=minf(dist,p.distance_to(Geometry2D.get_closest_point_to_segment(p,e.a,e.b))-float(e.width)*.5)
  result.count+=1
  if dist<=80.:result.near+=1
  if dist>200.:
   result.far+=1
   if b.type=="house":result.houses_far+=1
  if is_inf(dist):result.none+=1
  var group="occupied_house" if b.type in ["house","cabin","mansion"] and inhabited.has(b.id) else "unoccupied_dwelling" if b.type in ["house","cabin","mansion"] else "agricultural_barn" if b.type=="barn" else "service_other"
  if not result.strata.has(group):result.strata[group]=[0,0,0]
  result.strata[group][0]+=1
  if dist>200.:result.strata[group][1]+=1
  if is_inf(dist):result.strata[group][2]+=1
  if not result.by_zone.has(z):result.by_zone[z]=[0,0,0,0]
  result.by_zone[z][0]+=1
  if dist>200.:result.by_zone[z][1]+=1
  if group=="occupied_house":
   result.by_zone[z][2]+=1
   if dist>200.:result.by_zone[z][3]+=1
 return result

func run()->void:
 var base=Loader.new().prepare_fixed(true,D.V5_ID)
 if not base.has("model"):printerr(base);quit(1);return
 var origin=base.model
 var before=covered(origin)
 var accepted:=D.read_pack(D.V5_PATH)
 var d:=D.read_pack(D.V6_PATH)
 if d.is_empty():quit(2);return
 var old_coords:Dictionary={}
 for id in d.lots:old_coords[id]=origin.civilians.buildings[id].rect
 var before_frontier=origin.country.segments.values().filter(func(e):return origin.topology.zone(D.cell(e.a)).x<0 or origin.topology.zone(D.cell(e.b)).x<0).size()
 var landmarks=[origin.bases.duplicate(true),origin.civic_sites.duplicate(true),origin.baked_transit.duplicate(true),origin.baked_home.duplicate(true)]
 origin.investigation.model=null
 origin=null;base.clear()
 var result=Loader.new().prepare_fixed(true,D.V6_ID)
 if not result.has("model"):printerr(result);quit(1);return
 var m=result.model
 var after=covered(m)
 test(d.edges.slice(0,accepted.edges.size())==accepted.edges,"every accepted V4 edge identical")
 var archive=m.world_pack
 test(m.bases==landmarks[0],"every original HQ, parking bay and driveway is byte-equivalent")
 test(m.civic_sites==landmarks[1],"civic sites and foot/vehicle access unchanged")
 test(m.baked_transit==landmarks[2],"all original bus/metro geometry unchanged")
 test(m.baked_home==landmarks[3],"existing landmark house untouched")
 test(before.count==after.count and after.far<before.far*.97,"material accessibility improvement across real provinces")
 test(after.none<before.none,"fewer isolated lots")
 test(m.country.segments.values().filter(func(e):return m.topology.zone(D.cell(e.a)).x<0 or m.topology.zone(D.cell(e.b)).x<0).size()==before_frontier,"no new roads in the wild frontier")
 var baseline:Dictionary=archive.case_baseline()
 for id in archive.inner_people:
  for key in archive.inner_people[id]:test(baseline.people[id][key]==m.investigation.people[id][key],"save baseline "+id+" "+key)
 var lot_seen:Dictionary={}
 var max_distance:=0.
 for id in d.lots:
  if accepted.lots.has(id):
   test(d.lots[id]==accepted.lots[id] and m.civilians.buildings[id].rect==old_coords[id],"preserved approved V4 lot "+id)
   continue
  var plan:Dictionary=d.lots[id]
  var b:Dictionary=m.civilians.buildings[id]
  var c:=D.cell(b.rect.position)
  var row:Dictionary=m.chunk_at(c)
  test(row.buildings.any(func(x):return is_same(x,b)),"destination lot identity "+id)
  var from:=D.cell(old_coords[id].position)
  if from!=c:test(not m.chunks[from].buildings.any(func(x):return x.get("id","")==id),"no duplicate old lot "+id)
  test(not m.flooded(b.rect),"dry lot "+id)
  test(row.buildings.all(func(x):return is_same(x,b) or not x.rect.intersects(b.rect)),"no house overlap "+id)
  var goal:Vector2=plan.path[1];var p:Vector2=plan.path[0]
  var best:=INF
  for e in m.country.nearby_segments(c):
   best=minf(best,p.distance_to(Geometry2D.get_closest_point_to_segment(p,e.a,e.b))-float(e.width)*.5)
  max_distance=maxf(max_distance,best)
  test(best<=52. and (goal-p).dot(b.entrance_normal)>20.,"walkway faces usable road "+id)
  for obstacle in row.props:
   test(not Geometry.collision_with_route(DamageBox(obstacle),{"a":p,"b":goal},8.),"walkway clear "+id)
  lot_seen[id]=true
 var graph:AStar2D=m.country.graph
 var stats_by_zone:Dictionary={}
 var second_access:=0
 for n in d.neighborhoods:
  if not n.has("transaction"):continue
  for id in n.released:test(d.lots.has(id) and not accepted.lots.has(id),"released lot was fully reallocated")
  if not stats_by_zone.has(n.zone):stats_by_zone[n.zone]=[0,0,0,0]
  stats_by_zone[n.zone][0]+=1;stats_by_zone[n.zone][1]+=n.lots
  var bnd:Rect2=m.topology.bounds(n.zone)
  var uv:Vector2=(n.center-bnd.position)/bnd.size
  if uv.x>.25 and uv.y>.25 and uv.x<.75 and uv.y<.75:stats_by_zone[n.zone][2]+=1
  if n.has("second_access"):
   second_access+=1;stats_by_zone[n.zone][3]+=1
   var pair:Array=n.endpoints
   test(graph.get_point_path(graph.get_closest_point(pair[0]),graph.get_closest_point(pair[1])).size()>=2,"second access is physical")
  var mid:int=graph.get_closest_point(n.center)
  var anchor:int=m.country.preview_point_ids.get(m.country._preview_key(n.anchor),-1)
  test(mid>=0 and anchor>=0 and graph.get_point_position(mid).distance_to(n.center)<=43. and graph.get_point_path(anchor,mid).size()>=(2 if n.has("through") else 4),"neighbourhood is attached to existing graph "+str(n.zone))
 for edge in d.edges.slice(accepted.edges.size()):
  var a:int=m.country.preview_point_ids.get(m.country._preview_key(edge.a),-1)
  var b:int=m.country.preview_point_ids.get(m.country._preview_key(edge.b),-1)
  test(a>=0 and b>=0 and graph.are_points_connected(a,b),"actual road graph edge")
  var c:=D.cell((edge.a+edge.b)*.5)
  var terrain:Dictionary=m.chunk_at(c)
  for prop in terrain.props:
   test(not Geometry.collision_with_route(DamageBox(prop),edge,edge.w*.39),"road clear "+str(c))
  test(archive.cache.size()<=archive.CACHE_LIMIT,"streaming cache bound maintained")
 print("DISTRICT_V5 ",JSON.stringify({"far":before.far,"none":before.none,"near":before.near,"houses_far":before.houses_far}))
 print("DISTRICT_V6 ",JSON.stringify({"far":after.far,"none":after.none,"near":after.near,"houses_far":after.houses_far}))
 print("DISTRICT_STRATA ",JSON.stringify({"v5":before.strata,"v6":after.strata,"columns":["total","far_gt_200","no_edge_3x3"]}))
 for z in before.by_zone:
  print("DISTRICT_ZONE ",z," v5/v6=",before.by_zone[z],"/",after.by_zone[z]," new_sites/lots/inner_50pct/second_access=",stats_by_zone.get(z,[0,0,0,0]))
 print("DISTRICT_SECOND_ACCESS ",second_access)
 print("DISTRICT_ASSERT ",checks-bad,"/",checks," max moved frontage distance=",max_distance," cached=",archive.cache.size()," delta_regions=",d.neighborhoods.size())
 m.investigation.model=null
 quit(0 if bad==0 else 1)

func DamageBox(p:Dictionary)->Rect2:
 return preload("res://scripts/world/obstacles.gd").prop_bounds(p)
