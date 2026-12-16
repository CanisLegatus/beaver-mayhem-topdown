extends SceneTree
## District composition and genuine refusal fixtures; no more guessing by
## number of centerlines. Grid samples estimate each area union just once.
const Atlas=preload("res://scripts/world/district_atlas.gd")
const World=preload("res://scripts/world/world_data.gd")
const Planner=preload("res://scripts/world/district_planner.gd")
var tests:=0
var failures:=0

func _initialize()->void:_run.call_deferred()
func check(ok:bool,msg:String)->void:
 tests+=1
 if not ok:failures+=1;printerr("FAIL composition: ",msg)

func _hit(point:Vector2,a:Vector2,b:Vector2,width:float)->bool:
 return Geometry2D.get_closest_point_to_segment(point,a,b).distance_squared_to(point)<=width*width

func _walk(world:RefCounted,cell:Vector2i)->Dictionary:
 var d:Dictionary=world.chunks[cell]
 var path=[]
 var pads=[]
 var narrow:Array=d.get("pedestrian_streets",[])
 for line:Dictionary in d.get("campaign_walks",[]):path.append(line.path)
 for parcel:Dictionary in d.get("planned_parcels",[]):
  if parcel.use=="plaza":pads.append(parcel.footprint)
  if parcel.has("path"):path.append(parcel.path)
 for civic:Dictionary in world.civic_sites.get(world.province(cell),{}).values():
  if civic.cell==cell and civic.has("foot_access"):path.append(civic.foot_access)
 return {"paths":path,"plazas":pads,"lanes":narrow}

func _estimate(world:RefCounted,zone:String,cells:Array)->Dictionary:
 var roadway:=0
 var walkable:=0
 var sample_count:=0
 var built:=0.
 var plots:=0
 var residents:=0
 for row:Dictionary in world.investigation.people.values():
  if str(row.id).begins_with("citizen-") and row.get("home_cell",Vector2i(-1,-1)) in cells:residents+=1
 for cell:Vector2i in cells:
  var data:Dictionary=world.chunks[cell]
  var real_roads:Array=world.country.nearby_segments(cell)
  var pedestrian:=_walk(world,cell)
  for b:Dictionary in data.buildings:built+=b.rect.get_area();plots+=1
  if world.bases[zone].cell==cell:built+=world.bases[zone].rect.get_area();plots+=1
  var origin:=Vector2(cell)*800.
  for y in 20:
   for x in 20:
    sample_count+=1
    var point:=origin+Vector2(x*40.+20.,y*40.+20.)
    var on_road:=false
    for edge:Dictionary in real_roads:
     if _hit(point,edge.a,edge.b,float(edge.width)*.5):on_road=true;break
    if on_road:roadway+=1;continue
    var on_walk:bool=pedestrian.plazas.any(func(rect):return rect.has_point(point))
    if not on_walk:
     for lane:Dictionary in pedestrian.lanes:
      if _hit(point,lane.a,lane.b,lane.width*.5):on_walk=true;break
    if not on_walk:
     for path:PackedVector2Array in pedestrian.paths:
      for j in range(1,path.size()):
       if _hit(point,path[j-1],path[j],22.):on_walk=true;break
      if on_walk:break
    walkable+=int(on_walk)
 return {"zone":zone,"chunks":cells.size(),"vehicle_pct":snappedf(100.*roadway/sample_count,.01),
  "dedicated_walk_pct":snappedf(100.*walkable/sample_count,.01),"built_pct":snappedf(built/(float(cells.size())*640000.)*100.,.01),
  "buildings":plots,"resident_addresses":residents}

func _region(world:RefCounted,zone:String)->Array:
 var cells=[]
 var centre:Vector2i=world.bases[zone].cell
 for y in range(-1,2):
  for x in range(-1,2):cells.append(centre+Vector2i(x,y))
 return cells

func _run()->void:
 var a:=World.new();a.generate(42,8)
 var b:=World.new();b.generate(42,9)
 var centre:String=b.district_pilot.plaza.zone
 var suburb:String=b.district_pilot.origin_station.zone
 for zone:String in [centre,suburb]:
  var cells:=_region(b,zone)
  var item:Vector2i=b.district_plans[zone].cell
  var g8:=_estimate(a,zone,cells)
  var g9:=_estimate(b,zone,cells)
  var c8:=_estimate(a,zone,[item])
  var c9:=_estimate(b,zone,[item])
  print("COMPOSITION sector ",zone," Gen8 ",g8," Gen9 ",g9)
  print("COMPOSITION focal cell ",item," Gen8 ",c8," Gen9 ",c9," density-target ",b.district_plans[zone].profile.density_target)
  if zone==centre:
   check(float(c8.vehicle_pct)-float(c9.vehicle_pct)>=4. and c9.dedicated_walk_pct>=8.,"center cuts asphalt by four p.p. and now has eight p.c. dedicated footways")
   check(float(g9.built_pct)-float(_estimate(b,suburb,_region(b,suburb)).built_pct)>=.30,
    "real compact centre exceeds suburb built share by .3 p.p.")
  else:check(c8.vehicle_pct==c9.vehicle_pct,"street capacity outside the centre is unchanged")
  check(g9.dedicated_walk_pct>=g8.dedicated_walk_pct,"new parcels contribute dedicated pedestrian space")
  check(g9.buildings>g8.buildings,"same sector has the added real building")
 var dry:=World.new();dry.generate(44,9)
 check(dry.river_points.is_empty(),"real seed 44 has no river")
 var water_count:=0
 for plan:Dictionary in dry.district_plans.values():
  for parcel:Dictionary in plan.parcels:water_count+=int(parcel.get("natural_water",false))
 check(water_count==0,"no phantom berth, lock or wet utility assigned without a river")
 print("NEGATIVE no-river seed 44: ",water_count," natural-water parcels")
 var intents:=Atlas.assign(b.world_seed,b.owners,Atlas.wet_zones(b))
 var chosen:Dictionary={}
 for x:Dictionary in b.district_plans.values():
  if x.faction=="spacex" and x.has("role_street") and x.profile.requires!="water":chosen=x;break
 if not chosen.is_empty():
  var key:String=chosen.id
  for cell:Vector2i in _region(b,key):
   # A separately asserted refusal, not a town baked with this test object.
   b.chunks[cell].buildings.append({"rect":Rect2(Vector2(cell)*800.,Vector2.ONE*800.)})
  var planner:=Planner.new()
  var actual:=planner.extend_atlas(b,{key:intents[key]},{},{})
  var reason:Dictionary=b.district_diagnostics.atlas_fit.rejected.get(key,{})
  check(not actual.has(key) and reason.get("reason","")=="no_safe_role_footprint","unfittable SpaceX parcel is rejected, not renamed or left on asphalt")
  print("NEGATIVE no free safe plot: ",key," ",reason)
 else:check(false,"seed 42 has a real SpaceX lot for rejection fixture")
 print("COMPOSITION checks=%d failed=%d"%[tests,failures])
 quit(1 if failures else 0)
