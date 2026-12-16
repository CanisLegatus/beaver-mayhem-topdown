extends RefCounted
## Pilot-core urban renewal. Never modifies an arterial or removes the only
## drive between surviving streets. Former lanes are explicit public paths.
const Planner=preload("res://scripts/world/district_planner.gd")
const Atlas=preload("res://scripts/world/district_atlas.gd")
const District=preload("res://scripts/world/campaign_districts.gd")
const Orientation=preload("res://scripts/world/lot_orientation.gd")
const Layouts=preload("res://scripts/world/layouts.gd")
const CHUNK=800.
const ARTERIAL=152.
const RELIEF=4.
const WALK_TARGET=8.
const BUILT_MARGIN=.30

static func _edge(a:int,b:int)->Vector2i:return Vector2i(mini(a,b),maxi(a,b))
static func _rect(a:Vector2,b:Vector2)->Rect2:return Rect2(a.min(b),a.max(b)-a.min(b))

static func _reachable(graph:AStar2D,start:int,removed:Dictionary)->Dictionary:
 var found={start:true}
 var queue:=[start]
 var i:=0
 while i<queue.size():
  var at:int=queue[i];i+=1
  for n:int in graph.get_point_connections(at):
   if found.has(n) or removed.has(_edge(at,n)):continue
   found[n]=true;queue.append(n)
 return found

static func _connected_after(graph:AStar2D,root:int,before:Dictionary,removed:Dictionary)->bool:
 var after:=_reachable(graph,root,removed)
 for id:int in before:
  if after.has(id):continue
  # Only intersections abandoned by the new car-free zone can disappear.
  for neighbor:int in graph.get_point_connections(id):
   if not removed.has(_edge(id,neighbor)):return false
 return true

static func _groups(edges:Dictionary)->Array:
 var groups=[]
 var todo:=edges.duplicate()
 while not todo.is_empty():
  var k:Vector2i=todo.keys()[0]
  var group={k:true};var nodes={k.x:true,k.y:true};todo.erase(k)
  var grew:=true
  while grew:
   grew=false
   for candidate:Vector2i in todo.keys():
    if not nodes.has(candidate.x) and not nodes.has(candidate.y):continue
    group[candidate]=true;nodes[candidate.x]=true;nodes[candidate.y]=true
    todo.erase(candidate);grew=true
  groups.append(group)
 return groups

static func fraction(roads:Array,cell:Vector2i)->float:
 # Use the same world-unit grid as the district composition acceptance test.
 var c:=Vector2(cell)*CHUNK
 var n:=0
 for y in 20:
  for x in 20:
   var p:=c+Vector2(x*40.+20.,y*40.+20.)
   for r:Dictionary in roads:
    if Geometry2D.get_closest_point_to_segment(p,r.a,r.b).distance_squared_to(p)<=pow(r.width*.5,2.):
     n+=1;break
 return float(n)/4.

static func _drive_reservations(model,transport,zone:String)->Array:
 var result=[]
 for site:Dictionary in (model.civic_sites.get(zone,{}) if transport!=null or model.generation<10 else {}).values():
  # Even non-police addresses may have a curb pull-in; preserve the road arc.
  if site.has("road_entry"):result.append(Rect2(Vector2(site.road_entry)-Vector2.ONE*32.,Vector2.ONE*64.))
  for k:String in ["parking","frontage"]:
   var r:Rect2=site.get(k,Rect2())
   if r.has_area():result.append(r.grow(6.))
 if transport!=null:
  for s:Dictionary in transport.stops:
   var at:Vector2=s.road_position
   result.append(Rect2(at-Vector2.ONE*55.,Vector2.ONE*110.))
 for hq:Dictionary in model.bases.values():
  if hq.driveway.has_area():result.append(hq.driveway.grow(12.))
 return result

static func _protected(road:Dictionary,boxes:Array)->bool:
 for r:Rect2 in boxes:
  if District.collision_with_route(r,road,float(road.width)*.5+3.):return true
 return false

static func _best_conversion(model,zone:String,cell:Vector2i,transport)->Dictionary:
 var country=model.country
 var graph:AStar2D=country.graph
 var all:Array=country.nearby_segments(cell)
 var before:=fraction(all,cell)
 var faint:Dictionary={}
 var available:Dictionary={}
 var focus:=Rect2(Vector2(cell)*CHUNK,Vector2.ONE*CHUNK)
 var reserved:=_drive_reservations(model,transport,zone)
 var arterial_root:=-1
 for k:Vector2i in country.segments:
  var edge:Dictionary=country.segments[k]
  if not District.collision_with_route(focus,edge,edge.width*.5):continue
  if edge.width>=ARTERIAL:
   arterial_root=k.x;continue
  if not focus.grow(15.).has_point(edge.a) or not focus.grow(15.).has_point(edge.b):continue
  faint[k]=edge
  if not _protected(edge,reserved):available[k]=edge
 if arterial_root<0 or available.is_empty():
  return {"reason":"no_unreserved_local_roads","before":before,"eligible":available.size()}
 var connected:=_reachable(graph,arterial_root,{})
 var groups:=_groups(available)
 # Whole local branches, plus the longest clean individual paths; no single
 # junction is split simply to reach a paint quota.
 var trials:=groups.duplicate()
 var union={}
 for g:Dictionary in groups:union.merge(g)
 if groups.size()>1:trials.append(union)
 for key:Vector2i in available:trials.append({key:true})
 var best:Dictionary={}
 var maximum:float=0.
 for g:Dictionary in trials:
  if g.is_empty() or not _connected_after(graph,arterial_root,connected,g):continue
  var kept:=all.filter(func(r):
   for key:Vector2i in g:
    if is_same(available[key],r):return false
   return true)
  var after:=fraction(kept,cell)
  var relief:=before-after
  maximum=maxf(maximum,relief)
  if relief<RELIEF or (not best.is_empty() and after<best.after):continue
  best={"remove":g,"available":available,"before":before,"after":after,"root":arterial_root}
 if best.is_empty():return {"reason":"cannot_remove_four_points_without_cutting_a_real_drive","before":before,
   "safe_maximum":maximum,"eligible":available.size(),"local":faint.size()}
 return best

static func _core_cells(model,zone:String)->Array:
 var root:Vector2i=model.bases[zone].cell
 var cells:Array=[]
 for y in range(-1,2):
  for x in range(-1,2):cells.append(root+Vector2i(x,y))
 return cells

static func draft_options(model,zone:String)->Array:
 # Gen10 plaza selection uses existing streets before any pilot lot is committed.
 # Final reservations (civic services/stops) are rechecked transactionally in apply.
 var options:Array=[]
 for cell:Vector2i in _core_cells(model,zone):
  var cut:=_best_conversion(model,zone,cell,null)
  if not cut.has("remove") or _groups(cut.remove).size()!=1:continue
  var paths:Array=[]
  for key:Vector2i in cut.remove:paths.append(cut.available[key])
  options.append({"cell":cell,"roads":paths,"removed":cut.remove,"relief":cut.before-cut.after})
 options.sort_custom(func(a,b):
  if a.relief!=b.relief:return a.relief>b.relief
  return a.cell.y<b.cell.y if a.cell.y!=b.cell.y else a.cell.x<b.cell.x)
 return options

static func draft_square(model,lot:Dictionary,option:Dictionary)->bool:
 return not lot.is_empty() and _walk_share(model,lot,option.roads,option.removed)>=WALK_TARGET

static func _parcel_areas(model,zone:String)->float:
 var root:Vector2i=model.bases[zone].cell
 var area:float=model.bases[zone].rect.get_area()
 for dy in range(-1,2):
  for dx in range(-1,2):
   for b:Dictionary in model.chunks[root+Vector2i(dx,dy)].buildings:area+=b.rect.get_area()
 return area

static func _pedestrian_lot(planner,model,zone:String,lot_id:String,size:Vector2,paths:Array,held:Array,veils:Array)->Dictionary:
 # The new frontage can open onto the new public walk rather than requiring
 # another driveway. Endpoint access may join a public lane but walls may not.
 for lane:Dictionary in paths:
  var axis:Vector2=Vector2(lane.a).direction_to(lane.b)
  for t:float in [.5,.18,.82]:
   var join:Vector2=Vector2(lane.a).lerp(lane.b,t)
   for side:float in [1.,-1.]:
    var out:=axis.orthogonal()*side
    var normal:=Vector2(-signf(out.x),0.) if absf(out.x)>absf(out.y) else Vector2(0.,-signf(out.y))
    var turn:=posmod(roundi((normal.angle()-PI*.5)/(PI*.5)),4)
    var shape:=Orientation.size_of(size,turn)
    var depth:=shape.x if normal.x!=0. else shape.y
    for apron:float in [48.,76.,114.]:
     var at:Vector2=join+out*(lane.width*.5+depth*.5+apron)
     var rect:=Rect2(at-shape*.5,shape)
     var cell:=Vector2i((at/CHUNK).floor())
     if not model.chunks.has(cell) or model.province(cell)!=zone:continue
     if model.generation>=10 and cell not in _core_cells(model,zone):continue
     if not Rect2(Vector2(cell)*CHUNK+Vector2.ONE*16.,Vector2.ONE*(CHUNK-32.)).encloses(rect.grow(10.)):continue
     if model.flooded(rect.grow(14.)) or planner._overlaps(rect.grow(14.),held+veils):continue
     var crosses:=false
     for edge:Dictionary in model.country.nearby_segments(cell):
      if paths.any(func(old):return old.a==edge.a and old.b==edge.b):continue
      if District.collision_with_route(rect,edge,edge.width*.5+12.):crosses=true;break
     if crosses:continue
     var shell:Dictionary={"rect":rect,"cells":Layouts.make(shape,"rectangle")}
     Orientation.configure(shell,size,turn,false)
     var door:Vector2=rect.position+shell.entrance_local
     var approach:=door+normal*34.
     if not planner._walk_clear(approach,join,held):continue
     return {"id":"district:"+zone+":"+lot_id,"zone":zone,"use":lot_id,"cell":cell,"footprint":rect,
      "position":at,"building_kind":"house","service_door":door,"approach":approach,"normal":normal,"road_join":join,
      "road_id":-1,"road_width":lane.width,"source_size":size,"turn":turn,"path":PackedVector2Array([approach,join]),"pedestrian_frontage":true}
 return {}

static func _frontage(model,zone:String,solids:Array,transport)->Array:
 var planner:=Planner.new()
 planner.world=model
 planner._index()
 var selected=[]
 var additional=[]
 var walks=[]
 for protect:Dictionary in model.district_plans.get(zone,{}).parcels:planner._reserve(protect,additional)
 for route:Dictionary in solids:
  walks.append(_rect(route.a,route.b).grow(route.width*.5+8.))
 for stop:Dictionary in transport.stops:
  additional.append(Rect2(Vector2(stop.position)-Vector2.ONE*96.,Vector2.ONE*192.))
 var plaza:Dictionary=model.district_pilot.plaza
 var house:Dictionary=model.district_pilot.home
 var suburb:String=house.zone
 var need:=_parcel_areas(model,suburb)+CHUNK*CHUNK*9.*BUILT_MARGIN/100.
 var built:=_parcel_areas(model,zone)
 var uses:=["centre_row_west","centre_row_north","centre_row_east","centre_row_annex","centre_row_tail"]
 if model.generation>=10:uses.append_array(["centre_row_yard","centre_row_corner","centre_row_closer"])
 for i in uses.size():
  if built>=need:break
  var site:Dictionary={}
  for source:Vector2 in [Vector2(200.,160.),Vector2(160.,160.),Vector2(160.,120.),Vector2(120.,120.)]:
   site=_pedestrian_lot(planner,model,zone,uses[i],source,solids,additional,walks)
   if not site.is_empty():break
   var core_cells:Array=_core_cells(model,zone) if model.generation>=10 else []
   site=planner._placement(zone,uses[i],source,additional+walks,plaza.position,2100. if model.generation>=10 else 860.,"house",false,plaza.cell,core_cells)
   if not site.is_empty():break
  if site.is_empty():continue
  site["render_variant"]="lumber_perimeter"
  selected.append(site)
  planner._reserve(site,additional)
  built+=site.footprint.get_area()
 return selected

static func _walk_share(model,plaza:Dictionary,paths:Array,removed:Dictionary)->float:
 var core:Vector2i=plaza.cell
 var origin:=Vector2(core)*CHUNK
 var asphalt:Array=model.country.nearby_segments(core).filter(func(road):
  for path:Dictionary in paths:
   if road.a==path.a and road.b==path.b:return false
  return true)
 var start:=false
 for path:Dictionary in paths:
  if Vector2(plaza.road_join).distance_squared_to(Geometry2D.get_closest_point_to_segment(plaza.road_join,path.a,path.b))<pow(path.width*.5,2.):
   start=true
   break
 if not start or _groups(removed).size()!=1:return 0.
 var count:=0
 for y in 20:
  for x in 20:
   var sample:=origin+Vector2(x*40.+20.,y*40.+20.)
   var paved:=false
   for road:Dictionary in asphalt:
    if sample.distance_squared_to(Geometry2D.get_closest_point_to_segment(sample,road.a,road.b))<=pow(road.width*.5,2.):
     paved=true;break
   if paved:continue
   var public_way:bool=Rect2(plaza.footprint).has_point(sample) or sample.distance_squared_to(Geometry2D.get_closest_point_to_segment(sample,plaza.position,plaza.road_join))<16.*16.
   if not public_way:
    for lane:Dictionary in paths:
     if sample.distance_squared_to(Geometry2D.get_closest_point_to_segment(sample,lane.a,lane.b))<=pow(lane.width*.5,2.):
      public_way=true;break
   count+=int(public_way)
 return float(count)/4.
static func apply(model,transport)->Dictionary:
 if model.generation<9 or model.district_pilot.is_empty() or transport==null:return {}
 var plaza:Dictionary=model.district_pilot.plaza
 var zone:String=plaza.zone
 var cell:Vector2i=plaza.cell
 var change:=_best_conversion(model,zone,cell,transport)
 if not change.has("remove"):return change
 var paths=[]
 for k:Vector2i in change.remove:
  var r:Dictionary=change.available[k]
  var path:=r.duplicate()
  path["width"]=r.width
  path["pedestrian_only"]=true;path["usage"]="walk"
  paths.append(path)
 var public_walk:=_walk_share(model,plaza,paths,change.remove)
 if public_walk<WALK_TARGET:return {"before":change.before,"proposed_after":change.after,"reason":"new_footways_do_not_form_a_connected_square","walk_pct":public_walk}
 var frontage:=_frontage(model,zone,paths,transport)
 var centre_before:=_parcel_areas(model,zone)
 var suburb:String=model.district_pilot.home.zone
 var suburb_built:=_parcel_areas(model,suburb)
 var added:=0.
 for p:Dictionary in frontage:added+=p.footprint.get_area()
 var uplift:=(centre_before+added-suburb_built)/(CHUNK*CHUNK*9.)*100.
 if uplift<BUILT_MARGIN:return {"before":change.before,"proposed_after":change.after,
  "reason":"safe_compact_perimeter_area_below_margin","built_margin":uplift,"safe_frontage_count":frontage.size()}
 var road=model.country
 for k:Vector2i in change.remove:
  road.graph.disconnect_points(k.x,k.y)
  road.segments.erase(k)
 for k:Vector2i in change.remove:
  for id:int in [k.x,k.y]:
   if road.graph.has_point(id) and road.graph.get_point_connections(id).is_empty():
    road.preview_point_ids.erase(road._preview_key(road.graph.get_point_position(id)))
    road.graph.remove_point(id)
 road._preview_reindex()
 var data:Dictionary=model.chunks[cell]
 data["pedestrian_streets"]=paths
 # Bronze street-clock medallion on the quiet far edge; no extra collider.
 # A separate 3D monument may reuse this slot, not the walking centerline.
 var depth:float=plaza.footprint.size.x if plaza.normal.x!=0. else plaza.footprint.size.y
 var emblem:Vector2=plaza.position-plaza.normal*(depth*.5-23.)
 plaza["market_landmark"]={"kind":"lumber_clock_medallion","position":emblem,
   "footprint":Rect2(emblem-Vector2(17.,14.),Vector2(34.,28.)),"collision":false}
 var planner:=Planner.new()
 planner.world=model
 for site:Dictionary in frontage:
  planner._commit(site)
  # These shells are genuinely addressable, but no extra crowd pool spawns.
  var lot:Dictionary=model.chunks[site.cell].buildings[-1]
  lot["regional_style"]="redneck"
  lot["regional_variant"]=posmod(int(lot.seed),12)
  model.civilians.buildings[site.portal_id]=lot
  model.district_plans[zone].parcels.append(site)
 return {"zone":zone,"cell":cell,"pedestrian_only":paths,"frontage":frontage,"before":change.before,
  "after":change.after,"walk_pct":public_walk,"built_margin":uplift,"arterial_protected":true}
