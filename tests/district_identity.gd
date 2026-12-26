extends SceneTree
const Loader=preload("res://scripts/world/experiment_loader.gd")
const V=preload("res://scripts/world/district_identity.gd")
const I=preload("res://scripts/world/inner_district_pack.gd")
const Orientation=preload("res://scripts/world/lot_orientation.gd")
const Ob=preload("res://scripts/world/obstacles.gd")
const Geometry=preload("res://scripts/world/campaign_districts.gd")
var checked:=0
var bad:=0
func _initialize():run.call_deferred()
func expect(condition:bool,reason:String)->void:
 checked+=1
 if condition:return
 bad+=1
 if bad<=35:printerr("FAIL "+reason)

func run()->void:
 var x:=Loader.new().prepare_fixed(true,I.V6_ID)
 var y:=Loader.new().prepare_fixed(true,V.ID)
 if not x.has("model") or not y.has("model"):printerr("LOAD ",x.keys()," ",y.get("error",""));quit(2);return
 var a=x.model;var b=y.model;var d=V.read()
 var important=I.read_pack(I.V6_PATH).lots
 expect(d.plans.size()==49 and a.owners==b.owners,"all districts and owners")
 expect(a.bases==b.bases and a.civic_sites==b.civic_sites,"HQ, civic services")
 expect(a.baked_home==b.baked_home and a.baked_transit==b.baked_transit and a.world_pack.guard_plots==b.world_pack.guard_plots,"residences, metro, guard plot data")
 expect(a.investigation.people.size()==b.investigation.people.size(),"NPC count unchanged")
 var a_lots:Dictionary=a.civilians.buildings;var b_lots:Dictionary=b.civilians.buildings
 var zone_stats={}
 for z in d.plans:zone_stats[z]={"before":0,"after":0,"people":0,"work_remaps":0,"factories":0,"distant_a":0,"distant_b":0,"sites":0,"area":0.0}
 for id:String in a_lots:
  var former:Dictionary=a_lots[id];var current:Dictionary=b_lots.get(id,{})
  var z:String=a.province(I.cell(former.rect.position))
  if former.type=="house" and zone_stats.has(z):
   zone_stats[z].before+=1
   if int(a.civilians.home_counts.get(id,0))>0 and distance(a,former)>200.:zone_stats[z].distant_a+=1
  if d.rehomes.has(id):
   expect(current.is_empty() and not important.has(id),"retired only unprotected "+id)
  else:expect(not current.is_empty() and former.rect==current.rect and a.civilians.door(former)==b.civilians.door(current),"each existing footprint and door "+id)
 for id:String in b_lots:
  var row:Dictionary=b_lots[id]
  var z:String=b.province(I.cell(row.rect.position))
  if not zone_stats.has(z):continue
  if row.type=="house":
   zone_stats[z].after+=1
   if int(b.civilians.home_counts.get(id,0))>0 and distance(b,row)>200.:zone_stats[z].distant_b+=1
  if row.get("identity_role","") in ["sawmill","sx_hangar","sx_lab"]:zone_stats[z].factories+=1
 for id:String in a.investigation.people:
  var before:Dictionary=a.investigation.people[id]
  var after:Dictionary=b.investigation.people.get(id,{})
  expect(not after.is_empty() and after.name==before.name and after.occupation==before.occupation and after.knowledge==before.knowledge,"identity and dialogue preserved "+id)
  var home:String=str(before.get("home_building",""))
  var work:String=str(before.get("workplace",""))
  var z:String=a.province(before.get("home_cell",before.cell))
  if zone_stats.has(z):zone_stats[z].people+=1
  expect(after.get("home_building","")==d.rehomes.get(home,home) and after.get("workplace","")==d.rehomes.get(work,work),"every home and workplace exact "+id)
  if d.rehomes.has(home):
   var dest:String=after.home_building
   var rect:Rect2=b_lots[dest].rect
   var home_pos:Vector2=b.civilians.home_point(after)
   var outside:Vector2=b.civilians.door(b_lots[dest])
   var route:Dictionary=b.civilians.doorway_route(outside,home_pos)
   expect(int(after.home_slot)<b.civilians.rooms[dest].size() and b.civilians.home_counts[dest]<=V.MAX_AT_HOME and b.province(after.home_cell)==z and rect.has_point(home_pos) and route.entry.size()==3 and route.entry[0].is_equal_approx(outside),"new valid unique home slot + route into door "+id)
  if d.rehomes.has(work):
   if zone_stats.has(z):zone_stats[z].work_remaps+=1
   expect(b.civilians.usable(after.workplace) and b.civilians.work_counts[after.workplace]<=8,"local resident placeholder workplace reassignment "+id)
 for id in a.country.segments:
  expect(b.country.segments.get(id,{})==a.country.segments[id],"preserved all previous roads")
 var graph:AStar2D=b.country.graph
 for s:Dictionary in d.sites:
  var c:=I.cell(s.pad.position)
  zone_stats[s.zone].sites+=1;zone_stats[s.zone].area+=s.pad.get_area()
  var chunk:Dictionary=b.chunk_at(c)
  expect(not b.flooded(s.pad) and chunk.get("identity_sites",[]).any(func(q):return q.pad==s.pad),"published dry pad")
  if not s.road.is_empty():
   var first:int=a.country.graph.get_closest_point(s.road[0])
   var last:int=b.country.preview_point_ids.get(b.country._preview_key(s.road[-1]),-1)
   expect(first>=0 and last>=0 and graph.get_point_path(first,last).size()>=2,"real connected access endpoints")
   for i in range(1,s.road.size()):
    var p:Vector2=s.road[i-1];var q:Vector2=s.road[i]
    var ps:int=first if i==1 else b.country.preview_point_ids[b.country._preview_key(p)]
    var qs:int=b.country.preview_point_ids[b.country._preview_key(q)]
    expect(graph.are_points_connected(ps,qs) and graph.are_points_connected(qs,ps) and s.width==(58. if s.kind in V.FIELD else 104.),"valid bidirectional real road")
    for pc:Vector2i in I.area(I.box(p,q,s.width*.5)):
     var lookup:Dictionary=b.chunk_at(pc)
     for prop:Dictionary in lookup.get("props",[]):
      if Ob.solid_prop(prop.type):expect(not Geometry.collision_with_route(Ob.prop_bounds(prop),{"a":p,"b":q},s.width*.5),"no obstacle within new real road")
  for item:Dictionary in s.lots:
   var lot:Dictionary=b_lots.get(item.id,{})
   expect(not lot.is_empty() and lot.rect==item.rect and lot.visible_entrance and item.link.distance_to(item.door)<280.,"physical serviced structure "+item.id)
 var f:=FileAccess.open(OS.get_environment("DISTRICT_V7_METRICS"),FileAccess.WRITE)
 f.store_line("zone,canonical_profile,program,houses_v6,houses_v7,people,rehomed_people,nominal_workplace_reassignments,new_plots,new_factories,plot_land_area,occupied_houses_far_v6,occupied_houses_far_v7")
 for z in d.plans:
  var op:Dictionary=d.plans[z];var s:Dictionary=zone_stats[z]
  f.store_line("%s,%s,%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d"%[z,op.template,op.kind,s.before,s.after,s.people,op.rehomed,s.work_remaps,s.sites,s.factories,int(s.area),s.distant_a,s.distant_b])
  expect(s.sites>0,"canonical role gets visible physical manifestation "+str(z))
 f.close()
 expect(b.world_pack.cache.size()<=36,"page cap invariant")
 print("V7_ASSERT %d/%d people=%d retirement=%d programs=%d new_lots=%d cached=%d"%[checked-bad,checked,b.investigation.people.size(),d.rehomes.size(),d.sites.size(),b_lots.size()-a_lots.size()+d.rehomes.size(),b.world_pack.cache.size()])
 quit(0 if bad==0 else 1)

func distance(m,row:Dictionary)->float:
 var door:Vector2=m.civilians.door(row)
 var best:=INF
 for edge:Dictionary in m.country.nearby_segments(I.cell(door)):
  best=minf(best,door.distance_to(Geometry2D.get_closest_point_to_segment(door,edge.a,edge.b))-edge.width*.5)
 return best
