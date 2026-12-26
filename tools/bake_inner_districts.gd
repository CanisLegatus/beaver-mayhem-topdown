extends SceneTree
## Offline: common world V3 remains authoritative and untouched. Compile new
## connected interior neighbourhoods and relocate only ordinary isolated lots.
const Loader=preload("res://scripts/world/experiment_loader.gd")
const Orientation=preload("res://scripts/world/lot_orientation.gd")
const ResidentialSites=preload("res://scripts/home/residence_atlas.gd")
const VERSION="world30-s60-g12-neighborhoods-v3"
const OUT="res://assets/world30/inner-districts.bmd"
const GRID=800.
const MAGIC=0x34444d42
const CLEARANCE=18.
var m
var roads:Dictionary={}
var reservations:Dictionary={}
var by_zone:Dictionary={}
var spare:Dictionary={}
var anchors:Dictionary={}
var moved:Dictionary={}
var edges:Array=[]
var neighborhoods:Array=[]
var paths:Dictionary={}
var protected:Dictionary={}
var visited:Dictionary={}
var failures:int=0

func _initialize():run.call_deferred()
func cell(p:Vector2)->Vector2i:return Vector2i((p/GRID).floor())
func box(a:Vector2,b:Vector2,grow:float=0.)->Rect2:return Rect2(a.min(b),a.max(b)-a.min(b)).grow(grow)
func area(r:Rect2)->Array[Vector2i]:
 var out:Array[Vector2i]=[]
 var first=cell(r.position);var last=cell(r.end)
 for y in range(first.y,last.y+1):
  for x in range(first.x,last.x+1):out.append(Vector2i(x,y))
 return out

func index_box(r:Rect2)->void:
 if not r.has_area():return
 for c in area(r):
  if not reservations.has(c):reservations[c]=[]
  reservations[c].append(r)

func index_road(e:Dictionary)->void:
 for c in area(box(e.a,e.b,e.w*.5+CLEARANCE)):
  if not roads.has(c):roads[c]=[]
  roads[c].append(e)

func reserve_path(points,width:float)->void:
 if not (points is Array or points is PackedVector2Array):return
 for i in range(1,points.size()):
  index_box(box(points[i-1],points[i],width))

func reserve_site(s:Dictionary)->void:
 for k in ["rect","parking","driveway","frontage","metropolis_mouth","footprint"]:
  var r=s.get(k,Rect2())
  if r is Rect2 and r.has_area():index_box(r.grow(12.))
 for k in ["foot_access","access","vehicle_access","metropolis_driveways"]:
  var p=s.get(k,[])
  if len(p)==0:continue
  if p[0] is Vector2:reserve_path(p,18. if k=="foot_access" else 38.)
  else:
   for row in p:
    if row is Rect2:index_box(row.grow(12.))
    else:reserve_path(row,38.)
 for k in ["position","door","entrance","approach"]:
  if s.get(k) is Vector2:index_box(Rect2(s[k]-Vector2.ONE*55.,Vector2.ONE*110.))

func index_world()->void:
 for c in m.chunks:
  var row:Dictionary=m.chunks[c]
  for b in row.buildings:index_box(b.rect.grow(8.))
  if row.has("metropolis_role") or row.has("street_access_pilot"):index_box(Rect2(Vector2(c)*GRID,Vector2.ONE*GRID))
 for b in m.bases.values():
  reserve_site(b)
  var p:Vector2=b.fort_site
  index_box(Rect2(p-Vector2(112,68),Vector2(224,136)))
 for s in m.civic_sites.values():
  for b in s.values():reserve_site(b)
 for b in m.baked_transit.stops:reserve_site(b)
 for s in m.world_pack.guard_plots:
  if s.has("id"):protected[s.id]=true
  reserve_path(s.get("walk",[]),18.)
 for s in ResidentialSites.SITES.values():reserve_site(s)
 reserve_site(m.baked_home)
 reserve_site(m.tavern)
 reserve_site(m.trump)
 for p in [m.spawn,m.baked_home.get("door",Vector2.ZERO)]:
  index_box(Rect2(p-Vector2.ONE*140.,Vector2.ONE*280.))
 for p in m.investigation.people.values():
  if not str(p.id).begins_with("witness-"):continue
  for k in ["home_building","workplace"]:
   if p.has(k):protected[p[k]]=true
  index_box(Rect2(p.position-Vector2.ONE*58.,Vector2.ONE*116.))
 for id in m.country.segments:
  var s:Dictionary=m.country.segments[id]
  var e={"a":s.a,"b":s.b,"w":s.width}
  index_road(e)
 var graph:AStar2D=m.country.graph
 for id:int in graph.get_point_ids():
  var p:Vector2=graph.get_point_position(id)
  var z:Vector2i=m.topology.zone(cell(p))
  if z.x<0 or not m.topology.eligible(cell(p),2):continue
  if not anchors.has(z):anchors[z]=[]
  anchors[z].append(p)
 for id:String in m.civilians.buildings:
  var b:Dictionary=m.civilians.buildings[id]
  if b.type!="house" or not id.begins_with("building-") or protected.has(id) or b.has("civic_kind") or b.has("district_use") or b.has("metro_tower"):continue
  var c=cell(b.rect.position)
  var z:Vector2i=m.topology.zone(c)
  if z.x<0 or b.get("district_role","") in ["farm","lodge_farm","sawmill","sx_hangar"]:continue
  if b.get("district_role","")=="farmhouse" and m.chunks[c].buildings.any(func(other):return other.type=="barn"):continue
  var door:Vector2=b.rect.position+Orientation.local_door(b)
  if distance_to_road(door,225.)<=200.:
   # Only a small spare pool, used once in sparse provinces. Preserve already
   # successful inner streets and never take two near-road lots from one cell.
   var bnd:Rect2=m.topology.bounds(z)
   var inner_relative=(door-bnd.position)/bnd.size
   if minf(minf(inner_relative.x,inner_relative.y),minf(1.-inner_relative.x,1.-inner_relative.y))<.25:
    if not spare.has(z):spare[z]={}
    if not spare[z].has(c):spare[z][c]=id
   continue
  if not by_zone.has(z):by_zone[z]=[]
  by_zone[z].append(id)

func distance_to_road(p:Vector2,radius:float)->float:
 var best=INF
 for c in area(Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2.)):
  for e in roads.get(c,[]):
   var d=p.distance_to(Geometry2D.get_closest_point_to_segment(p,e.a,e.b))-e.w*.5
   best=minf(best,d)
 return best

func hits_rect(a:Vector2,b:Vector2,r:Rect2)->bool:
 if r.has_point(a) or r.has_point(b):return true
 if not box(a,b,.01).intersects(r,true):return false
 var tl=r.position;var br=r.end;var tr=Vector2(br.x,tl.y);var bl=Vector2(tl.x,br.y)
 return Geometry2D.segment_intersects_segment(a,b,tl,tr)!=null or Geometry2D.segment_intersects_segment(a,b,tr,br)!=null or Geometry2D.segment_intersects_segment(a,b,br,bl)!=null or Geometry2D.segment_intersects_segment(a,b,bl,tl)!=null

func road_gap(a:Vector2,b:Vector2,c:Vector2,d:Vector2)->float:
 if Geometry2D.segment_intersects_segment(a,b,c,d)!=null:return 0.
 return minf(minf(a.distance_to(Geometry2D.get_closest_point_to_segment(a,c,d)),b.distance_to(Geometry2D.get_closest_point_to_segment(b,c,d))),minf(c.distance_to(Geometry2D.get_closest_point_to_segment(c,a,b)),d.distance_to(Geometry2D.get_closest_point_to_segment(d,a,b))))

func clear_road(a:Vector2,b:Vector2,w:float,join:Vector2=Vector2.INF,finish:Vector2=Vector2.INF)->bool:
 # Check curved river envelope by short intervals, not a wide diagonal AABB.
 var count=maxi(1,ceili(a.distance_to(b)/140.))
 for i in count:
  if m.flooded(box(a.lerp(b,float(i)/count),a.lerp(b,float(i+1)/count),w*.5+14.)):return false
 for c in area(box(a,b,w*.5+180.)):
  for r in reservations.get(c,[]):
   if hits_rect(a,b,r.grow(w*.5+CLEARANCE)):return false
  for e in roads.get(c,[]):
   if e.a==join or e.b==join:
    var other:Vector2=e.b if e.a==join else e.a
    if (b-a).normalized().dot((other-join).normalized())>.56:return false
    continue
   if e.a==finish or e.b==finish:
    var other:Vector2=e.b if e.a==finish else e.a
    if (a-b).normalized().dot((other-finish).normalized())>.56:return false
    continue
   if road_gap(a,b,e.a,e.b)<(w+e.w)*.5+CLEARANCE:return false
 return true

func clear_lot(r:Rect2,draft:Array)->bool:
 if m.flooded(r):return false
 for c in area(r.grow(105.)):
  for other in reservations.get(c,[]):
   if r.intersects(other):return false
  for e in roads.get(c,[]):
   if hits_rect(e.a,e.b,r.grow(e.w*.5+13.)):return false
 for e in draft:
  if hits_rect(e.a,e.b,r.grow(e.w*.5+13.)):return false
 return true

func trial(zone:Vector2i,anchor:Vector2,axe:Vector2,distance:float,style:String,candidates:Array)->Dictionary:
 var side=axe.orthogonal()
 var origin=anchor+axe*distance
 var w=86. if style=="spacex" else 72. if style=="redneck" else 66.
 var collector=w+18.
 var width=820. if style=="spacex" else 770.
 var depth=660.
 var step=600. if style=="beaver" else 680.
 var lean=0. if style=="spacex" else (42. if posmod(int(anchor.x+anchor.y),2)==0 else -42.)
 var plots_bound=m.topology.bounds(zone).grow(-920.)
 var points:Array=[]
 for y in 3:
  var row=[]
  for x in range(-1,2):
   # Taper one side only; east/west variants share no artificial nodes.
   var shift=0. if y==0 else lean*float(y)
   var p=origin+axe*(0. if y==0 else depth if y==1 else depth+step)+side*(x*width+shift)
   if not plots_bound.grow(-265.).has_point(p):return {}
   row.append(p)
  points.append(row)
 if not clear_road(anchor,origin,collector,anchor):return {}
 var draft:Array=[]
 for y in 3:
  for x in 3:
   var p:Vector2=points[y][x]
   if x<2:draft.append({"a":p,"b":points[y][x+1],"w":w})
   if y<2:draft.append({"a":p,"b":points[y+1][x],"w":w})
 for e in draft:
  if not clear_road(e.a,e.b,e.w):return {}
 var connection={"a":anchor,"b":origin,"w":collector}
 draft.append(connection)
 var lots:Array=[]
 var chosen:Dictionary={}
 var occupied:Array[Rect2]=[]
 var extent=Rect2()
 # Stable spatial assignment avoids a random reshuffle of the entire province.
 for i in mini(candidates.size(),115):
  var id:String=candidates[i]
  var b:Dictionary=m.civilians.buildings[id]
  var size:Vector2=b.get("district_source_size",b.rect.size)
  if size.x>345. or size.y>275. or size.x<95. or size.y<65.:continue
  var prior=int(b.get("district_turn",0))
  var source=Orientation.transform_of(size,prior).affine_inverse()*Orientation.local_door(b)
  var old_normal=Orientation.transform_of(size,prior).affine_inverse().basis_xform(Orientation.facing(b))
  if absf(old_normal.y)<.9 or old_normal.y<0.:continue
  for j in range(draft.size()-1):
   var e:Dictionary=draft[j]
   var tangent:Vector2=(e.b-e.a).normalized()
   var road_normal:Vector2=tangent.orthogonal()
   for direction in [-1,1]:
    if int(chosen.get(Vector2i(j,direction),0))>=2:continue
    for part in [.29,.71,.50]:
     var join:Vector2=e.a.lerp(e.b,part)
     var away:Vector2=road_normal*float(direction)
     var door_normal:Vector2=-away
     var fac=Vector2(signf(door_normal.x),0) if absf(door_normal.x)>absf(door_normal.y) else Vector2(0,signf(door_normal.y))
     var turn=0 if fac==Vector2.DOWN else 1 if fac==Vector2.LEFT else 2 if fac==Vector2.UP else 3
     var door_local=Orientation.transform_of(size,turn)*source
     var at:Vector2=(join+away*(e.w*.5+42.)-door_local).round()
     var r=Rect2(at,Orientation.size_of(size,turn))
     if not plots_bound.encloses(r) or cell(at)!=cell(r.end-Vector2.ONE):continue
     if occupied.any(func(other):return other.grow(16.).intersects(r)):continue
     if not clear_lot(r,draft):continue
     var door=at+door_local
     var landing:Vector2=join+away*(e.w*.5+4.)
     lots.append({"id":id,"pos":at,"turn":turn,"source":size,"door":door_local,"normal":fac,"path":[door,landing]})
     occupied.append(r)
     extent=r if not extent.has_area() else extent.merge(r)
     chosen[Vector2i(j,direction)]=int(chosen.get(Vector2i(j,direction),0))+1
     break
    if lots.size()>0 and lots[-1].id==id:break
   if lots.size()>0 and lots[-1].id==id:break
  if lots.size()>=34:break
 if lots.size()<10:return {}
 return {"edges":draft,"lots":lots,"seed_anchor":anchor,"center":points[1][1],"zone":zone,"extent":extent,"style":style}

func commit(plan:Dictionary,remaining:Array)->void:
 for lot in plan.lots:
  moved[lot.id]=lot
  remaining.erase(lot.id)
  var r:=Rect2(lot.pos,Orientation.size_of(lot.source,lot.turn))
  index_box(r.grow(8.))
  reserve_path(lot.path,7.)
  for c in area(box(lot.path[0],lot.path[1],8.)):
   if not paths.has(c):paths[c]=[]
   paths[c].append({"a":lot.path[0],"b":lot.path[1],"width":11.})
 for e in plan.edges:
  index_road(e)
  var divisions=maxi(1,ceili(e.a.distance_to(e.b)/480.))
  var prior:Vector2=e.a
  for i in range(1,divisions+1):
   var p:Vector2=e.a.lerp(e.b,float(i)/divisions)
   edges.append({"a":prior,"b":p,"w":e.w,"local":e.w==plan.edges[0].w})
   prior=p
 neighborhoods.append({"zone":plan.zone,"center":plan.center,"bounds":plan.extent,"lots":plan.lots.size(),"anchor":plan.seed_anchor,"style":plan.style})
 if not visited.has(plan.zone):visited[plan.zone]=[]
 visited[plan.zone].append(plan.center)

func plan_zone(z:Vector2i)->void:
 var target:Array=by_zone.get(z,[]).duplicate()
 var isolated:Dictionary={}
 for id in target:isolated[id]=true
 var sparse=target.size()<16
 if sparse:
  for id in spare.get(z,{}).values():target.append(id)
 var sources:Array=anchors.get(z,[])
 print("INNER_ZONE ",z," eligible=",target.size()," points=",sources.size())
 if target.size()<10 or sources.is_empty():return
 var bounds:Rect2=m.topology.bounds(z)
 var style:String=m.owner_at(m.topology.center(z))
 var aims=[Vector2(.5,.5),Vector2(.27,.29),Vector2(.72,.27),Vector2(.72,.73),Vector2(.27,.72),Vector2(.48,.27),Vector2(.74,.49),Vector2(.27,.49),Vector2(.51,.73)]
 for uv in aims:
  if target.size()<10 or (sparse and not visited.get(z,[]).is_empty()):break
  var aim:Vector2=bounds.position+bounds.size*uv
  var ranked_sources=sources.filter(func(p):return p.distance_squared_to(aim)<6300.*6300.)
  ranked_sources.sort_custom(func(a,b):return a.distance_squared_to(aim)<b.distance_squared_to(aim))
  var chosen={}
  for anchor in ranked_sources.slice(0,34):
   var directions=[Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]
   directions.sort_custom(func(a,b):return (anchor+a*2300.).distance_squared_to(aim)<(anchor+b*2300.).distance_squared_to(aim))
   for dir in directions:
    for dist in [640.,980.,1420.,1960.]:
     var guess:Vector2=anchor+dir*(dist+660.)
     if guess.distance_squared_to(aim)>5300.*5300. or visited.get(z,[]).any(func(p):return p.distance_squared_to(guess)<2650.*2650.):continue
     var sorted=target.duplicate()
     sorted.sort_custom(func(a,b):
      if isolated.has(a)!=isolated.has(b):return isolated.has(a)
      return m.civilians.buildings[a].rect.get_center().distance_squared_to(guess)<m.civilians.buildings[b].rect.get_center().distance_squared_to(guess))
     var result=trial(z,anchor,dir,dist,style,sorted)
     if not result.is_empty():chosen=result;break
    if not chosen.is_empty():break
   if not chosen.is_empty():break
  if chosen.is_empty():failures+=1
  else:commit(chosen,target)

func append_connection(a:Vector2,b:Vector2,w:float)->void:
 var divisions=maxi(1,ceili(a.distance_to(b)/480.))
 var prior:=a
 for i in range(1,divisions+1):
  var p:=a.lerp(b,float(i)/divisions)
  var e={"a":prior,"b":p,"w":w,"local":false}
  index_road(e);edges.append(e);prior=p

func new_access_points()->void:
 # Real redundant links only, never painted dead stubs; attach a local
 # junction to a distinct existing network node with sound angles.
 var local:Dictionary={}
 for e in edges:
  if not e.local:continue
  for p:Vector2 in [e.a,e.b]:
   local[p]=int(local.get(p,0))+1
 var added:=0
 for n in neighborhoods:
  var bounds:Rect2=m.topology.bounds(n.zone).grow(-920.)
  var entries:Array=[]
  for p:Vector2 in local:
   if local[p]<2 or p.distance_squared_to(n.center)>1200.*1200. or not bounds.has_point(p):continue
   entries.append(p)
  var candidates:Array=[]
  for p:Vector2 in anchors.get(n.zone,[]):
   if p.distance_squared_to(n.anchor)<840.*840. or p.distance_squared_to(n.center)>2900.*2900. or not bounds.has_point(p):continue
   for q:Vector2 in entries:
    var dist=p.distance_squared_to(q)
    if dist>=330.*330. and dist<=1950.*1950.:candidates.append([dist,p,q])
  candidates.sort_custom(func(a,b):return a[0]<b[0])
  for pair in candidates.slice(0,32):
   var a:Vector2=pair[1];var b:Vector2=pair[2]
   var w:=82. if n.style=="spacex" else 74.
   if not clear_road(a,b,w,a,b):continue
   append_connection(a,b,w)
   n["second_access"]=[a,b];added+=1;break
 print("INNER_REDUNDANT connections=",added,"/",neighborhoods.size())

func reindex_delta(d:Dictionary)->void:
 edges=d.edges;moved=d.lots;paths=d.paths;neighborhoods=d.neighborhoods
 for e in edges:index_road(e)
 for lot in moved.values():
  index_box(Rect2(lot.pos,Orientation.size_of(lot.source,lot.turn)).grow(8.))
  reserve_path(lot.path,7.)

func run()->void:
 var result=Loader.new().prepare_fixed(true,VERSION)
 if not result.has("model"):printerr(result);quit(2);return
 m=result.model
 index_world()
 print("INNER_SOURCE potential=",by_zone.values().reduce(func(sum,rows):return sum+rows.size(),0)," zones=",anchors.size())
 if "--second-access-only" in OS.get_cmdline_user_args():
  var prior=preload("res://scripts/world/inner_district_pack.gd").read_pack()
  if prior.get("stamp")!=m.world_pack.root_stamp or prior.get("base")!=VERSION or prior.get("lots",{}).is_empty():quit(2);return
  reindex_delta(prior)
  for n in neighborhoods:visited[n.zone]=true
 else:
  for y in 7:
   for x in 7:
    var z:=Vector2i(x,y)
    plan_zone(z)
   print("INNER_PROGRESS row=",y," neighborhoods=",neighborhoods.size()," lots=",moved.size())
 new_access_points()
 if neighborhoods.size()<49 or moved.size()<900:printerr("Insufficient preview coverage");quit(2);return
 var record={"base":VERSION,"stamp":m.world_pack.root_stamp,"seed":m.world_seed,"neighborhoods":neighborhoods,"edges":edges,"lots":moved,"paths":paths}
 var bytes=var_to_bytes(record)
 var f=FileAccess.open(OUT+".tmp",FileAccess.WRITE)
 f.store_32(MAGIC);f.store_32(bytes.size());f.store_32(hash(bytes)&0xffffffff);f.store_buffer(bytes.compress(FileAccess.COMPRESSION_ZSTD))
 f.flush()
 if f.get_error()!=OK:quit(2);return
 f.close()
 var error=DirAccess.rename_absolute(ProjectSettings.globalize_path(OUT+".tmp"),ProjectSettings.globalize_path(OUT))
 print("INNER_BAKE complete regions=",visited.size()," neighborhoods=",neighborhoods.size()," moved=",moved.size()," edges=",edges.size()," bytes=",FileAccess.get_file_as_bytes(OUT).size()," rejected=",failures)
 quit(0 if error==OK else 2)
