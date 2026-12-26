extends "res://tools/bake_inner_districts.gd"
## V5 follows the accepted map instead of moving its houses again.
const Preview=preload("res://scripts/world/inner_district_pack.gd")
const V5_OUT="res://assets/world30/inner-districts-v5.bmd"
const TARGETS=[Vector2i(0,3),Vector2i(3,6),Vector2i(4,3),Vector2i(6,6),Vector2i(0,5),Vector2i(5,5),Vector2i(1,6),Vector2i(5,4),Vector2i(3,3),Vector2i(2,6),Vector2i(4,6),Vector2i(6,5),Vector2i(4,5),Vector2i(3,4),Vector2i(6,3),Vector2i(1,4),Vector2i(0,4),Vector2i(2,3)]
var accepted:Dictionary={}
var base_neighborhoods:Dictionary={}
var touched_anchors:Dictionary={}
var corridor_mask:Dictionary={}
const NAV_STEP=125.

func eligible_house(id:String)->bool:return not accepted.lots.has(id) and not moved.has(id)

func path_fit(a:Vector2,b:Vector2,aim:Vector2,w:float,z:Vector2i)->PackedVector2Array:
 var p=Geometry2D.get_closest_point_to_segment(aim,a,b)
 if clear_road(a,b,w,a,b):return PackedVector2Array([a,b])
 # Two gradual deviations, never stray stubs.
 var along=a.direction_to(b);var side=along.orthogonal()
 var wanted=signf((aim-p).dot(side))
 if wanted==0.:wanted=1.
 var footprint:Rect2=m.topology.bounds(z).grow(-340.)
 for drift in [200.,-200.,370.,-370.,610.,-610.]:
  var pos1=a.lerp(b,.30)+side*drift*wanted
  var pos2=a.lerp(b,.70)+side*drift*wanted
  if not footprint.has_point(pos1) or not footprint.has_point(pos2):continue
  if a.direction_to(pos1).dot(along)<.80 or pos2.direction_to(b).dot(along)<.80:continue
  if clear_road(a,pos1,w,a) and clear_road(pos1,pos2,w) and clear_road(pos2,b,w,Vector2.INF,b):return PackedVector2Array([a,pos1,pos2,b])
 return PackedVector2Array()

func corridor_open(c:Vector2i,w:float)->bool:
 if corridor_mask.has(c):return corridor_mask[c]
 var at=Vector2(c)*NAV_STEP
 var margin=w*.5+22.
 var probe=Rect2(at-Vector2.ONE*margin,Vector2.ONE*margin*2.)
 var free=not m.flooded(probe)
 for owner in area(probe):
  for r in reservations.get(owner,[]):
   if r.intersects(probe):free=false;break
  if not free:break
  for e in roads.get(owner,[]):
   if at.distance_to(Geometry2D.get_closest_point_to_segment(at,e.a,e.b))<margin+e.w*.5:free=false;break
  if not free:break
 corridor_mask[c]=free
 return free

func access_nodes(grid:AStarGrid2D,join:Vector2,other:Vector2,w:float)->Array:
 var at=Vector2i((join/NAV_STEP).round())
 var nodes:Array=[]
 for y in range(at.y-4,at.y+5):
  for x in range(at.x-4,at.x+5):
   var c=Vector2i(x,y);var p=Vector2(c)*NAV_STEP
   var length=join.distance_to(p)
   if length<170. or length>550. or not grid.region.has_point(c) or grid.is_point_solid(c):continue
   var main=join.direction_to(other)
   var ray=join.direction_to(p)
   if main.dot(ray)<-.37:continue
   if clear_road(join,p,w,join):nodes.append({"id":c,"rank":length-main.dot(ray)*135.})
 nodes.sort_custom(func(a,b):return a.rank<b.rank)
 return nodes.slice(0,4)

func route_on_grid(a:Vector2,b:Vector2,w:float,z:Vector2i)->PackedVector2Array:
 var raw=box(a,b,690.)
 var province:Rect2=m.topology.bounds(z).grow(-340.)
 var limits=raw.intersection(province)
 var low=Vector2i((limits.position/NAV_STEP).ceil());var hi=Vector2i((limits.end/NAV_STEP).floor())
 var grid=AStarGrid2D.new();grid.region=Rect2i(low,hi-low+Vector2i.ONE)
 if grid.region.size.x<3 or grid.region.size.y<3 or grid.region.size.x*grid.region.size.y>1800:return PackedVector2Array()
 grid.cell_size=Vector2.ONE*NAV_STEP;grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES;grid.update()
 for y in range(low.y,hi.y+1):
  for x in range(low.x,hi.x+1):
   var c:=Vector2i(x,y)
   if not corridor_open(c,w):grid.set_point_solid(c)
 var starts=access_nodes(grid,a,b,w);var goals=access_nodes(grid,b,a,w)
 for start in starts:
  for end in goals:
   var ids=grid.get_id_path(start.id,end.id)
   if ids.size()<2:continue
   var points=PackedVector2Array([a])
   for c in ids:points.append(Vector2(c)*NAV_STEP)
   points.append(b)
   var compact=PackedVector2Array([a]);var i:=0
   while i<points.size()-1:
    var j=points.size()-1
    while j>i:
     if points[i].distance_to(points[j])>=169. and clear_road(points[i],points[j],w,a if i==0 else Vector2.INF,b if j==points.size()-1 else Vector2.INF):break
     j-=1
    if j<=i:break
    compact.append(points[j]);i=j
   if compact[-1]!=b or compact.size()>9 or compact.size()<2:continue
   var length:=0.;var smooth=true
   for k in range(compact.size()-1):
    length+=compact[k].distance_to(compact[k+1])
    if k>0 and compact[k-1].direction_to(compact[k]).dot(compact[k].direction_to(compact[k+1]))<.31:smooth=false
   if smooth and length<a.distance_to(b)*1.61:return compact
 return PackedVector2Array()

func frontage(trace:PackedVector2Array,w:float,source_ids:Array,z:Vector2i,need:=6)->Dictionary:
 var draft:Array=[];var slots:Array=[];var center:Vector2=trace[0].lerp(trace[-1],.5)
 var near=INF
 for i in range(trace.size()-1):
  var a:=trace[i];var b:=trace[i+1];var d:=a.distance_to(b)
  var tangent:=a.direction_to(b);var side:=tangent.orthogonal()
  draft.append({"a":a,"b":b,"w":w})
  var divisions=maxi(1,ceili(d/480.))
  for j in range(divisions+1):
   var p:=a.lerp(b,float(j)/divisions)
   if p.distance_squared_to(trace[0].lerp(trace[-1],.5))<near:center=p;near=p.distance_squared_to(trace[0].lerp(trace[-1],.5))
  for along in range(210,int(d)-185,305):
   for sign_value in [-1,1]:slots.append([a+tangent*float(along),side*float(sign_value)])
 var lots:Array=[];var occupied:Array[Rect2]=[]
 var bounds:Rect2=m.topology.bounds(z).grow(-95.)
 var selected:Dictionary={};var actual=Rect2()
 for slot:Array in slots:
  for id in source_ids.slice(0,150):
   if selected.has(id) or not eligible_house(id):continue
   var h:Dictionary=m.civilians.buildings[id]
   var size:Vector2=h.get("district_source_size",h.rect.size)
   if size.x>345. or size.y>275. or size.x<95. or size.y<65.:continue
   var tf=Orientation.transform_of(size,int(h.get("district_turn",0))).affine_inverse()
   if tf.basis_xform(Orientation.facing(h)).y<.9:continue
   var axis:Vector2=-slot[1]
   var fac=Vector2(signf(axis.x),0) if absf(axis.x)>absf(axis.y) else Vector2(0,signf(axis.y))
   var turn=0 if fac==Vector2.DOWN else 1 if fac==Vector2.LEFT else 2 if fac==Vector2.UP else 3
   var offset=Orientation.transform_of(size,turn)*(tf*Orientation.local_door(h))
   var at:Vector2=(slot[0]+slot[1]*(w*.5+43.)-offset).round()
   var r=Rect2(at,Orientation.size_of(size,turn))
   if not bounds.encloses(r) or cell(at)!=cell(r.end-Vector2.ONE):continue
   if occupied.any(func(other):return other.grow(17.).intersects(r)) or not clear_lot(r,draft):continue
   var door=at+offset;var curb:Vector2=slot[0]+slot[1]*(w*.5+4.)
   if occupied.any(func(other):return other.intersects(box(door,curb,7.))):continue
   lots.append({"id":id,"pos":at,"door":offset,"turn":turn,"normal":fac,"source":size,"path":[door,curb]})
   selected[id]=true;occupied.append(r)
   actual=r if not actual.has_area() else actual.merge(r)
   break
  if lots.size()>=26:break
 if lots.size()<need:return {}
 return {"lots":lots,"edges":draft,"extent":actual,"zone":z,"seed_anchor":trace[0],"center":center,"style":m.owner_at(m.topology.center(z))}

func nearby_settlement(p:Vector2,z:Vector2i)->int:
 var best=-1;var dist=1250.*1250.
 for i in base_neighborhoods.get(z,[]):
  var here:float=accepted.neighborhoods[i].center.distance_squared_to(p)
  if here<dist:dist=here;best=i
 return best

func candidate_pairs(z:Vector2i,aim:Vector2)->Array:
 var groups={0:[],1:[],2:[],3:[]}
 var province:Rect2=m.topology.bounds(z)
 for p:Vector2 in anchors.get(z,[]):
  if touched_anchors.has(p) or not province.grow(-400.).has_point(p):continue
  var d=p-aim
  if d.length_squared()<350.*350. or d.length_squared()>3550.*3550.:continue
  var group=0 if d.x>0 else 2
  if absf(d.y)>absf(d.x):group=1 if d.y>0 else 3
  groups[group].append(p)
 for i in 4:
  groups[i].sort_custom(func(a,b):return a.distance_squared_to(aim)<b.distance_squared_to(aim))
 var out=[]
 var around={}
 for i in 4:
  for a:Vector2 in groups[i].slice(0,16):around[a]=nearby_settlement(a,z)
 for pair in [[0,2],[1,3],[0,3],[1,2]]:
  for a:Vector2 in groups[pair[0]].slice(0,16):
   for b:Vector2 in groups[pair[1]].slice(0,16):
    var distance=a.distance_to(b)
    if distance<1050. or distance>4250.:continue
    var miss=aim.distance_to(Geometry2D.get_closest_point_to_segment(aim,a,b))
    if miss>920. or (a-aim).normalized().dot((b-aim).normalized())>.03:continue
    var n1:int=around[a];var n2:int=around[b]
    if n1==n2 and n1>=0:continue
    var existing=int(n1>=0)+int(n2>=0)
    var rank=miss*1.35+absf(distance-2150.)*.35-float(existing)*385.
    out.append({"a":a,"b":b,"rank":rank,"endpoint_count":existing})
 out.sort_custom(func(a,b):return a.rank<b.rank)
 return out

func focus_points(z:Vector2i,source_ids:Array)->Array:
 var buckets={}
 var b:Rect2=m.topology.bounds(z)
 for id:String in source_ids:
  var p:Vector2=m.civilians.buildings[id].rect.get_center()
  var c=Vector2i(((p-b.position)/2350.).floor())
  if not buckets.has(c):buckets[c]={"sum":Vector2.ZERO,"n":0}
  buckets[c].sum+=p;buckets[c].n+=1
 var ways=[]
 for v in buckets.values():
  var at:Vector2=v.sum/float(v.n)
  if not b.grow(-1100.).has_point(at):continue
  var score=float(v.n)*13.-at.distance_to(b.get_center())/1050.
  for n in base_neighborhoods.get(z,[]):
   if accepted.neighborhoods[n].center.distance_to(at)<1700.:score+=21.;break
  ways.append({"at":at,"score":score})
 ways.sort_custom(func(a,b):return a.score>b.score)
 return ways

func commit(plan:Dictionary,remaining:Array)->void:
 # Index true subdivision nodes, making future road attachment geometrically
 # real rather than a painted T junction in the middle of an old edge.
 for lot in plan.lots:
  moved[lot.id]=lot;remaining.erase(lot.id)
  index_box(Rect2(lot.pos,Orientation.size_of(lot.source,lot.turn)).grow(8.))
  reserve_path(lot.path,7.)
  for c in area(box(lot.path[0],lot.path[1],8.)):
   if not paths.has(c):paths[c]=[]
   paths[c].append({"a":lot.path[0],"b":lot.path[1],"width":11.})
 for e in plan.edges:
  var n=maxi(1,ceili(e.a.distance_to(e.b)/480.))
  var prior:Vector2=e.a
  for i in range(1,n+1):
   var p:Vector2=e.a.lerp(e.b,float(i)/n)
   var edge={"a":prior,"b":p,"w":e.w,"local":true}
   index_road(edge);edges.append(edge);prior=p
 neighborhoods.append({"zone":plan.zone,"center":plan.center,"bounds":plan.extent,"lots":plan.lots.size(),"anchor":plan.seed_anchor,"style":plan.style})

func widen_into_blocks(route:PackedVector2Array,z:Vector2i,source_ids:Array,w:float)->int:
 var count:=0
 # Blocks flank the new collector, entering and leaving it through two
 # different real graph vertices, rather than via dead-end access stubs.
 for stretch in range(route.size()-1):
  var a:=route[stretch];var b:=route[stretch+1]
  var n=maxi(1,ceili(a.distance_to(b)/480.))
  if n<2:continue
  for i in range(0,n-1,2):
   if source_ids.size()<8 or count>=3:return count
   var first:=a.lerp(b,float(i)/n);var last:=a.lerp(b,float(i+2)/n)
   var axis=first.direction_to(last)
   var half=w*.81
   for direction in [-1,1]:
    if count>=3:break
    var side:=axis.orthogonal()*float(direction)
    for depth in [430.,570.,680.]:
     var c=first+side*depth
     var d=last+side*(depth+35.)
     var bound:Rect2=m.topology.bounds(z).grow(-340.)
     if not bound.has_point(c) or not bound.has_point(d):continue
     if not clear_road(first,c,half,first) or not clear_road(c,d,half) or not clear_road(d,last,half,Vector2.INF,last):continue
     var reference=c.lerp(d,.5)
     var remaining=source_ids.duplicate()
     remaining.sort_custom(func(x,y):return m.civilians.buildings[x].rect.get_center().distance_squared_to(reference)<m.civilians.buildings[y].rect.get_center().distance_squared_to(reference))
     var block=frontage(PackedVector2Array([first,c,d,last]),half,remaining,z,4)
     if block.is_empty():continue
     commit(block,source_ids)
     var r:Dictionary=neighborhoods[-1]
     r["through"]=true;r["attached_block"]=true;r["connections"]=1;r["endpoints"]=[first,last];r["second_access"]=[last,r.center]
     count+=1
     break
 return count

func compile_target(z:Vector2i)->void:
 var source_ids:Array=by_zone.get(z,[]).filter(eligible_house)
 if source_ids.size()<14:return
 var center:Vector2=m.topology.bounds(z).get_center()
 var sites:Array=[]
 var style:String=m.owner_at(m.topology.center(z))
 var width=96. if style=="spacex" else 82. if style=="redneck" else 74.
 corridor_mask.clear()
 for row in focus_points(z,source_ids).slice(0,22):
  var aim:Vector2=row.at
  if sites.any(func(a):return a.distance_squared_to(aim)<1450.*1450.):continue
  if source_ids.size()<14 or sites.size()>=5:break
  var prior:Array=source_ids.duplicate()
  prior.sort_custom(func(a,b):return m.civilians.buildings[a].rect.get_center().distance_squared_to(aim)<m.civilians.buildings[b].rect.get_center().distance_squared_to(aim))
  var choices=candidate_pairs(z,aim)
  var seen:Dictionary={}
  for k in mini(choices.size(),115):
   var pick:Dictionary=choices[k]
   var key=Vector4i(floori(pick.a.x/450.),floori(pick.a.y/450.),floori(pick.b.x/450.),floori(pick.b.y/450.))
   if seen.has(key):continue
   seen[key]=true
   var route=path_fit(pick.a,pick.b,aim,width,z)
   if route.is_empty() and seen.size()<=18:route=route_on_grid(pick.a,pick.b,width,z)
   if route.is_empty():continue
   var plan=frontage(route,width,prior,z)
   if plan.is_empty():continue
   commit(plan,source_ids)
   corridor_mask.clear()
   var district:Dictionary=neighborhoods[-1]
   district.through=true
   district["second_access"]=[pick.b,district.center]
   district["connections"]=pick.endpoint_count
   district["endpoints"]=[pick.a,pick.b]
   district["interior_offset"]=center.distance_to(district.center)
   var wings=widen_into_blocks(route,z,source_ids,width)
   if wings>0:print("THROUGH_BLOCKS ",z," wing_count=",wings)
   corridor_mask.clear()
   sites.append(aim);touched_anchors[pick.a]=true;touched_anchors[pick.b]=true
   break
 print("THROUGH_ZONE ",z," routes=",sites.size()," cumulative_lots=",moved.size()," remaining_eligible=",source_ids.size())

func add_baseline_connections()->void:
 # Connect existing V4 blocks across viable interior land. These links serve
 # existing homes even when there are no available building pads along them.
 var connected_pairs:Dictionary={}
 var added:=0
 var accepted_direct:=0
 for z:Vector2i in TARGETS:
  var zone_count=0
  var sources:Array=by_zone.get(z,[]).filter(eligible_house)
  var group:Array=base_neighborhoods.get(z,[])
  if group.is_empty():continue
  var style:String=m.owner_at(m.topology.center(z))
  var width=80. if style=="spacex" else 74.
  corridor_mask.clear()
  var candidates_by_block:Dictionary={}
  for i in group:
   var n:Dictionary=accepted.neighborhoods[i]
   var list=[]
   for p:Vector2 in anchors.get(z,[]):
    if n.bounds.grow(110.).has_point(p) and p.distance_squared_to(n.center)<1250.*1250.:list.append(p)
   candidates_by_block[i]=list
  for i in group:
   if zone_count>=3 or added>=36:break
   var n:Dictionary=accepted.neighborhoods[i]
   var same:Array=candidates_by_block[i]
   if same.is_empty():continue
   var routes=[]
   for j in group:
    if j<=i or connected_pairs.has(Vector2i(i,j)):continue
    for a:Vector2 in same:
     for b:Vector2 in candidates_by_block[j]:
      var d=a.distance_to(b)
      if d>=350. and d<=3350.:routes.append({"a":a,"b":b,"rank":d*.92-350.,"dest":j})
   if not n.has("second_access"):
    for a:Vector2 in same:
     for b:Vector2 in anchors.get(z,[]):
      var d=a.distance_to(b)
      if d<650. or d>1800. or b.distance_squared_to(n.anchor)<1050.*1050. or nearby_settlement(b,z)>=0:continue
      routes.append({"a":a,"b":b,"rank":d+300.,"dest":-1})
   routes.sort_custom(func(a,b):return a.rank<b.rank)
   var used:=0
   var tried:Dictionary={}
   for pick:Dictionary in routes:
    if used>=25:break
    var key=Vector4i(floori(pick.a.x/280.),floori(pick.a.y/280.),floori(pick.b.x/280.),floori(pick.b.y/280.))
    if tried.has(key):continue
    tried[key]=true;used+=1
    var aim:Vector2=pick.a.lerp(pick.b,.5)
    var trace=path_fit(pick.a,pick.b,aim,width,z)
    if trace.is_empty() and used<=12:trace=route_on_grid(pick.a,pick.b,width,z)
    if trace.is_empty():continue
    var sorted=sources.duplicate()
    sorted.sort_custom(func(x,y):return m.civilians.buildings[x].rect.get_center().distance_squared_to(aim)<m.civilians.buildings[y].rect.get_center().distance_squared_to(aim))
    # No fabricated homes: an existing neighborhood gets a second feeder
    # regardless of whether a handful of previously detached lots fit.
    var plan=frontage(trace,width,sorted,z,0)
    commit(plan,sources)
    var proof:Dictionary=neighborhoods[-1]
    proof["through"]=true;proof["v4_connection"]=true
    proof["endpoints"]=[pick.a,pick.b]
    proof["second_access"]=[pick.b,proof.center]
    proof["connections"]=2 if pick.dest>=0 else 1
    proof["existing_source"]=i
    if pick.dest>=0:
     proof["existing_destination"]=pick.dest
     connected_pairs[Vector2i(i,pick.dest)]=true
     accepted_direct+=1
    zone_count+=1;added+=1;corridor_mask.clear()
    break
 print("THROUGH_BASELINE connections=",added," links_between_existing=",accepted_direct)

func infill_zone(z:Vector2i)->int:
 var residual:Array=by_zone.get(z,[]).filter(eligible_house)
 if residual.size()<20:return 0
 var province:Rect2=m.topology.bounds(z)
 var center=province.get_center()
 var area_for_infill:=province.grow(-2250.)
 var seen:Dictionary={}
 for row in m.country.segments.values():
  var mid:Vector2=row.a.lerp(row.b,.5)
  if row.width>=149. or row.a.distance_to(row.b)<160. or not area_for_infill.has_point(mid):continue
  var c=cell(mid)
  var interesting=nearby_settlement(mid,z)>=0 or mid.distance_to(center)<7400.
  var neighbors=0
  if not interesting:
   for j in area(Rect2(mid-Vector2.ONE*395.,Vector2.ONE*790.)):
    neighbors+=m.chunks[j].buildings.size()
   interesting=neighbors>=5 and mid.distance_to(center)<10500.
  if not interesting:continue
  var value:float=mid.distance_to(center)*.65
  if nearby_settlement(mid,z)>=0:value-=3200.
  var e={"a":row.a,"b":row.b,"w":row.width,"rank":value}
  if not seen.has(c):seen[c]=[]
  seen[c].append(e)
 var choices:Array=[]
 for rows in seen.values():
  rows.sort_custom(func(a,b):return a.rank<b.rank)
  choices.append_array(rows.slice(0,4))
 choices.sort_custom(func(a,b):return a.rank<b.rank)
 var placed:=0;var per_cell:Dictionary={}
 for e:Dictionary in choices.slice(0,220):
  if placed>=73 or residual.is_empty():break
  var middle:Vector2=e.a.lerp(e.b,.5)
  var candidates=residual.duplicate()
  candidates.sort_custom(func(a,b):return m.civilians.buildings[a].rect.get_center().distance_squared_to(middle)<m.civilians.buildings[b].rect.get_center().distance_squared_to(middle))
  var tangent:Vector2=e.a.direction_to(e.b)
  for direction in [-1,1]:
   var away=tangent.orthogonal()*float(direction)
   var axis:Vector2=-away
   var fac=Vector2(signf(axis.x),0) if absf(axis.x)>absf(axis.y) else Vector2(0,signf(axis.y))
   var turn=0 if fac==Vector2.DOWN else 1 if fac==Vector2.LEFT else 2 if fac==Vector2.UP else 3
   var done:=false
   for part in [.48,.30,.68]:
    var road_at:Vector2=e.a.lerp(e.b,part)
    for id:String in candidates.slice(0,25):
     if moved.has(id):continue
     var h:Dictionary=m.civilians.buildings[id]
     var src:Vector2=h.get("district_source_size",h.rect.size)
     if src.x>345. or src.y>275. or src.y<65. or src.x<95.:continue
     var tf=Orientation.transform_of(src,int(h.get("district_turn",0))).affine_inverse()
     if tf.basis_xform(Orientation.facing(h)).y<.9:continue
     var entrance=Orientation.transform_of(src,turn)*(tf*Orientation.local_door(h))
     var p:Vector2=(road_at+away*(e.w*.5+43.)-entrance).round()
     var r=Rect2(p,Orientation.size_of(src,turn))
     var ck=cell(p)
     if not province.grow(-300.).encloses(r) or ck!=cell(r.end-Vector2.ONE):continue
     if int(per_cell.get(ck,0))>=4 or not clear_lot(r,[e]):continue
     var door=p+entrance;var curb:Vector2=road_at+away*(e.w*.5+3.)
     moved[id]={"id":id,"pos":p,"door":entrance,"turn":turn,"normal":fac,"source":src,"path":[door,curb],"infill":true}
     residual.erase(id);index_box(r.grow(8.));reserve_path([door,curb],8.)
     for walk_cell in area(box(door,curb,9.)):
      if not paths.has(walk_cell):paths[walk_cell]=[]
      paths[walk_cell].append({"a":door,"b":curb,"width":11.})
     per_cell[ck]=int(per_cell.get(ck,0))+1;placed+=1;done=true;break
    if done:break
 print("THROUGH_INNER_INFILL ",z," houses=",placed)
 return placed

func run()->void:
 var result=Loader.new().prepare_fixed(true,Preview.ID)
 if not result.has("model"):printerr(result);quit(2);return
 m=result.model
 accepted=Preview.read_pack()
 for i in accepted.neighborhoods.size():
  var n:Dictionary=accepted.neighborhoods[i]
  if not base_neighborhoods.has(n.zone):base_neighborhoods[n.zone]=[]
  base_neighborhoods[n.zone].append(i)
 index_world()
 for walks in accepted.paths.values():
  for w in walks:reserve_path([w.a,w.b],8.)
 for z in TARGETS:compile_target(z)
 add_baseline_connections()
 var infill_count:=0
 for z in TARGETS:infill_count+=infill_zone(z)
 if neighborhoods.size()<10 or moved.size()<100:printerr("Not enough through-street improvement");quit(2);return
 var all_paths:Dictionary=accepted.paths.duplicate()
 for c in paths:
  if not all_paths.has(c):all_paths[c]=[]
  all_paths[c].append_array(paths[c])
 var all_lots:Dictionary=accepted.lots.duplicate();all_lots.merge(moved)
 var record={"base":Preview.BASE,"stamp":m.world_pack.root_stamp,"seed":m.world_seed,"neighborhoods":accepted.neighborhoods+neighborhoods,"edges":accepted.edges+edges,"lots":all_lots,"paths":all_paths}
 var bytes=var_to_bytes(record)
 var f=FileAccess.open(V5_OUT+".tmp",FileAccess.WRITE)
 f.store_32(MAGIC);f.store_32(bytes.size());f.store_32(hash(bytes)&0xffffffff);f.store_buffer(bytes.compress(FileAccess.COMPRESSION_ZSTD))
 f.flush()
 if f.get_error()!=OK:quit(2);return
 f.close()
 var error=DirAccess.rename_absolute(ProjectSettings.globalize_path(V5_OUT+".tmp"),ProjectSettings.globalize_path(V5_OUT))
 var combined=neighborhoods.filter(func(n):return n.connections==2)
 var blocks=neighborhoods.filter(func(n):return n.has("attached_block"))
 var partial=neighborhoods.filter(func(n):return n.connections==1)
 print("THROUGH_BAKE routes=",neighborhoods.size()," blocks=",blocks.size()," connected_infill=",infill_count," new_residences=",moved.size()," segments=",edges.size()," between_neighborhoods=",combined.size()," one_accepted_neighborhood=",partial.size()," sizes=",FileAccess.get_file_as_bytes(V5_OUT).size())
 quit(0 if error==OK else 2)
