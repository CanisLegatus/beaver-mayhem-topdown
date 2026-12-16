extends SceneTree
const Atlas=preload("res://scripts/world/district_atlas.gd")
const World=preload("res://scripts/world/world_data.gd")
const District=preload("res://scripts/world/campaign_districts.gd")
var checks:=0
var failed:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failed+=1
  if failed<=24:printerr("atlas failure: ",label)

func _initialize()->void:_run.call_deferred()

func _dry_model(n:int)->RefCounted:
 var m:=World.new()
 m.world_seed=n;m.generation=9;m.province_count=7;m.province_offset=3;m.chunk_count=27;m.build_owners()
 return m

func _river_hint(n:int,owners:Dictionary)->Dictionary:
 # Match the major river's early-generation band without building chunks,
 # paths or interiors. The heavy pass below uses exact terrain instead.
 var y0:=float(9+3*posmod(n,3))*800.
 var wet={}
 if posmod(n,4)==0:return wet
 for zone:String in owners:
  var c:=Atlas.coord(zone)
  var y:=float(c.y*3+4)*800.
  if absf(y-y0)<1650.:wet[zone]=true
 return wet

func _run()->void:
 var start:=Time.get_ticks_msec()
 var profiles={}
 var counts={}
 var fingerprints={}
 for n in 100:
  var m:=_dry_model(n)
  var wet:=_river_hint(n,m.owners)
  var first:=Atlas.assign(n,m.owners,wet)
  var second:=Atlas.assign(n,m.owners,wet)
  check(first==second and first.size()>=36,"deterministic coverage seed "+str(n))
  fingerprints[hash(first)]=true
  for zone:String in first:
   var p:Dictionary=first[zone]
   profiles[p.template_id]=true
   counts[p.template_id]=int(counts.get(p.template_id,0))+1
   check(p.faction==m.owners[zone] and p.faction!="outcast","no change to political starts")
   if p.profile.requires=="water":check(wet.has(zone),"water-only recipe on a wet province")
   for route:Dictionary in p.required_edges:
    check(route.to in Atlas.adjacent(m.owners,zone) and m.owners[route.to]==p.faction,"actual cardinal neighbor")
 check(profiles.size()==30 and fingerprints.size()==100,"all 30 templates real in pure selection across 100 unique seeds")
 print("DRAFT Atlas checks=%d failed=%d all=%d distinct=%d elapsed=%dms"%[checks,failed,profiles.size(),fingerprints.size(),Time.get_ticks_msec()-start])
 print("DRAFT Atlas counts: ",counts)
 var smoke:bool="--street-smoke" in OS.get_cmdline_user_args()
 if not smoke and not "--full" in OS.get_cmdline_user_args():quit(1 if failed else 0);return
 var physically={}
 var misses={}
 var seeds:=[42] if smoke else [42,7,37,89,5,9,18,51,65,77,103,149]
 for n:int in seeds:
  var m:=World.new();m.generate(n,9)
  check(not m.district_pilot.is_empty(),"pilot not erased")
  var d:Dictionary=m.district_diagnostics.get("atlas_fit",{})
  var roads:=0
  var neutral:=0
  var occupied:=0
  for plan:Dictionary in m.district_plans.values():
   if plan.faction=="neutral":neutral+=1
   check(plan.faction!="outcast" and plan.occupation_policy=="retain_district","occupation is a layer, not generator")
   if plan.has("role_street") and not plan.role_street.is_empty():
    roads+=1
    var way:Dictionary=plan.role_street
    var graph:AStar2D=m.country.graph
    var route:PackedVector2Array=way.path
    var first:=graph.get_closest_point(route[0])
    var last:=graph.get_closest_point(route[-1])
    check(first!=last and graph.get_point_position(first).is_equal_approx(route[0]) and graph.get_point_position(last).is_equal_approx(route[-1]),
     "start and end belong to the real graph, not a decorative spur")
    check(not graph.get_id_path(first,last).is_empty() and not graph.get_id_path(last,first).is_empty(),"new local street is drivable in both directions")
    check(way.width==plan.street_width and way.after>=way.before and way.after<=plan.road_fraction_range.y,"genuine route adds no pavement above role budget")
   for connected:Dictionary in plan.required_edges:
    if not m.bases.has(plan.id) or not m.bases.has(connected.to):continue
    var graph:AStar2D=m.country.graph
    var a:=graph.get_closest_point(m.bases[plan.id].road_entry)
    var b:=graph.get_closest_point(m.bases[connected.to].road_entry)
    check(not graph.get_point_path(a,b).is_empty(),"required district neighbor is reachable via final roads")
   if not plan.has("role_street"):
    if plan.faction!="neutral" and not plan.parcels.is_empty():physically[plan.template_id]=true
    continue
   check(not plan.parcels.is_empty() and m.province(plan.cell)==plan.id,"the profile physically exists on its zone")
   for site:Dictionary in plan.parcels:
    physically[site.template_id]=true;occupied+=1
    check(not m.flooded(site.footprint),"dry actual footprint")
    if site.natural_water:check(m.flooded(site.footprint.grow(270.)),"natural-water work sits by real water")
    for r:Dictionary in m.country.nearby_segments(site.cell):
     check(not District.collision_with_route(site.footprint,r,r.width*.5+11.7),"landmark never nibbles road")
  for miss:Dictionary in d.get("rejected",{}).values():misses[miss.reason]=int(misses.get(miss.reason,0))+1
  check(neutral>=2 and occupied>=28 and roads>=12,"zone plan covers full game with active roads")
  print("LIVE Atlas seed=",n," occupied=",occupied," neutral=",neutral," new_streets=",roads," misses=",d.get("rejected",{}).size())
 if not smoke:check(physically.size()==30,"all profiles received a real footprint on representative worlds")
 print("LIVE Atlas physically=",physically.size()," missing=",profiles.keys().filter(func(k):return not physically.has(k))," refusals=",misses)
 print("ATLAS checks=%d failed=%d elapsed=%dms"%[checks,failed,Time.get_ticks_msec()-start])
 quit(1 if failed else 0)
