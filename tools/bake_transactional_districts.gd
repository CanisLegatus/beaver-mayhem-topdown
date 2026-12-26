extends "res://tools/bake_inner_districts.gd"
const Preview=preload("res://scripts/world/inner_district_pack.gd")
const V6_OUT="res://assets/world30/inner-districts-v6.bmd"
const TARGETS=[Vector2i(0,3),Vector2i(3,3),Vector2i(6,3),Vector2i(3,6),Vector2i(0,4),Vector2i(5,5),Vector2i(2,3),Vector2i(6,6),Vector2i(0,5),Vector2i(3,4),Vector2i(2,6)]
var prior:Dictionary={}
var accepted_ids:Dictionary={}
var retired:Dictionary={}
var transactions:Array=[]
var rejects:Dictionary={}
var replan_points:Dictionary={}
func eligible(id:String)->bool:return not prior.lots.has(id) and not moved.has(id)
func reject(k:String)->Dictionary:
 rejects[k]=int(rejects.get(k,0))+1
 return {}
func release_selected(ids:Array)->Dictionary:
 var saved:Dictionary={}
 for id in ids:
  var r:Rect2=m.civilians.buildings[id].rect.grow(8.)
  for c in area(r):
   if not reservations.has(c):continue
   if not saved.has(c):saved[c]=reservations[c].duplicate()
   reservations[c].erase(r)
 return saved
func restore_selected(saved:Dictionary)->void:
 for c in saved:reservations[c]=saved[c]

func geometry(anchor:Vector2,axe:Vector2,distance:float,style:String)->Dictionary:
 var side=axe.orthogonal()
 var origin=anchor+axe*distance
 var w=86. if style=="spacex" else 72. if style=="redneck" else 66.
 var width=820. if style=="spacex" else 770.
 var depth=660.
 var step=600. if style=="beaver" else 680.
 var lean=0. if style=="spacex" else (42. if posmod(int(anchor.x+anchor.y),2)==0 else -42.)
 var points=[]
 for y in 3:
  var row=[]
  for x in range(-1,2):
   var shift=0. if y==0 else lean*float(y)
   row.append(origin+axe*(0. if y==0 else depth if y==1 else depth+step)+side*(x*width+shift))
  points.append(row)
 var draft=[]
 for y in 3:
  for x in 3:
   var p:Vector2=points[y][x]
   if x<2:draft.append({"a":p,"b":points[y][x+1],"w":w})
   if y<2:draft.append({"a":p,"b":points[y+1][x],"w":w})
 draft.append({"a":anchor,"b":origin,"w":w+18.})
 return {"edges":draft,"points":points,"center":points[1][1]}

func secondary(z:Vector2i,g:Dictionary,anchor:Vector2,plan:Dictionary)->Dictionary:
 var points:Array=[]
 for y in 3:
  for x in 3:
   if x==1 and y==1:continue
   points.append(g.points[y][x])
 var candidates:Array=[]
 var w=80.
 for q:Vector2 in points:
  for p:Vector2 in anchors.get(z,[]):
   var ds=q.distance_squared_to(p)
   if ds<350.*350. or ds>2200.*2200. or p.distance_squared_to(anchor)<900.*900.:continue
   candidates.append([ds,q,p])
 candidates.sort_custom(func(a,b):return a[0]<b[0])
 for row in candidates.slice(0,85):
  var q:Vector2=row[1];var p:Vector2=row[2]
  if not clear_road(p,q,w,p):continue
  var okay=true
  for e in g.edges:
   if e.a==q or e.b==q:
    var other:Vector2=e.b if e.a==q else e.a
    if q.direction_to(p).dot(q.direction_to(other))>.56:okay=false;break
   elif road_gap(p,q,e.a,e.b)<(w+e.w)*.5+CLEARANCE:okay=false;break
  if not okay:continue
  for lot in plan.lots:
   var r=Rect2(lot.pos,Orientation.size_of(lot.source,lot.turn))
   if hits_rect(p,q,r.grow(w*.5+22.)):okay=false;break
  if okay:return {"a":p,"b":q,"w":w}
 return {}

func transaction(z:Vector2i,anchor:Vector2,dir:Vector2,distance:float,style:String,source:Array)->Dictionary:
 var geom=geometry(anchor,dir,distance,style)
 var must:Array=[]
 var local:Array=[]
 var center:Vector2=geom.center
 for id:String in source:
  if not eligible(id):continue
  var old:Rect2=m.civilians.buildings[id].rect
  if center.distance_squared_to(old.get_center())<2500.*2500.:local.append(id)
  for e in geom.edges:
   if hits_rect(e.a,e.b,old.grow(e.w*.5+CLEARANCE+8.)):
    must.append(id);break
 if must.size()>27:return reject("too_many_displaced")
 # Free only selected scattered residential sites. All of them must be
 # reallocated, even if a particular old footprint would not block a road.
 local.sort_custom(func(a,b):return m.civilians.buildings[a].rect.get_center().distance_squared_to(center)<m.civilians.buildings[b].rect.get_center().distance_squared_to(center))
 for id in local:
  if must.size()>=mini(15,local.size()):break
  if not must.has(id):must.append(id)
 if must.is_empty():return reject("empty_transaction")
 var saved=release_selected(must)
 var shortlist=must.duplicate()
 for id in source:
  if eligible(id) and not shortlist.has(id):shortlist.append(id)
 var plan=trial(z,anchor,dir,distance,style,shortlist)
 if plan.is_empty():restore_selected(saved);return reject("unsafe_geometry")
 var picked={}
 for l in plan.lots:picked[l.id]=true
 for id in must:
  if not picked.has(id):restore_selected(saved);return reject("unplaced_released")
 var extra=secondary(z,geom,anchor,plan)
 if extra.is_empty():restore_selected(saved);return reject("no_second_collector")
 plan.edges.append(extra)
 plan["collector2"]=[extra.a,extra.b]
 plan["released"]=must
 return plan

func run_zone(z:Vector2i)->void:
 var source:Array=by_zone.get(z,[]).filter(eligible)
 if source.size()<18:return
 var b:Rect2=m.topology.bounds(z)
 var style:String=m.owner_at(m.topology.center(z))
 var aims=[Vector2(.5,.5),Vector2(.32,.33),Vector2(.68,.35),Vector2(.65,.68),Vector2(.34,.69),Vector2(.5,.24),Vector2(.24,.5),Vector2(.75,.5),Vector2(.5,.76)]
 var done:=0
 for uv in aims:
  if source.size()<18 or done>=5:break
  var aim:Vector2=b.position+b.size*uv
  var ss=anchors.get(z,[]).filter(func(p):return p.distance_squared_to(aim)<5750.*5750.)
  ss.sort_custom(func(a,b):return a.distance_squared_to(aim)<b.distance_squared_to(aim))
  var winner={}
  for anchor in ss.slice(0,48):
   var dirs=[Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]
   dirs.sort_custom(func(a,b):return (anchor+a*2250.).distance_squared_to(aim)<(anchor+b*2250.).distance_squared_to(aim))
   for dir in dirs:
    for dist in [640.,980.,1420.,1960.]:
     var c:Vector2=anchor+dir*(dist+660.)
     if c.distance_squared_to(aim)>4500.*4500. or replan_points.get(z,[]).any(func(p):return p.distance_squared_to(c)<2500.*2500.):continue
     winner=transaction(z,anchor,dir,dist,style,source)
     if not winner.is_empty():break
    if not winner.is_empty():break
   if not winner.is_empty():break
  if winner.is_empty():continue
  commit(winner,source)
  var n:Dictionary=neighborhoods[-1]
  n["transaction"]=true;n["released"]=winner.released;n["second_access"]=winner.collector2;n["endpoints"]=[winner.seed_anchor,winner.collector2[0]]
  if not replan_points.has(z):replan_points[z]=[]
  replan_points[z].append(n.center)
  transactions.append(n);done+=1
 print("REPLAN_ZONE ",z," neighborhoods=",done," moved_total=",moved.size()," rejects=",rejects)

func run()->void:
 var result=Loader.new().prepare_fixed(true,Preview.V5_ID)
 if not result.has("model"):printerr(result);quit(2);return
 m=result.model;prior=Preview.read_pack(Preview.V5_PATH)
 index_world()
 for rows in prior.paths.values():
  for w in rows:reserve_path([w.a,w.b],8.)
 for z in TARGETS:run_zone(z)
 if neighborhoods.is_empty():printerr("No valid transaction");quit(2);return
 var all_paths:Dictionary=prior.paths.duplicate()
 for c in paths:
  if not all_paths.has(c):all_paths[c]=[]
  all_paths[c].append_array(paths[c])
 var all_lots:Dictionary=prior.lots.duplicate();all_lots.merge(moved)
 var data={"base":Preview.BASE,"stamp":m.world_pack.root_stamp,"seed":m.world_seed,"neighborhoods":prior.neighborhoods+neighborhoods,"edges":prior.edges+edges,"lots":all_lots,"paths":all_paths}
 var bytes=var_to_bytes(data)
 var f=FileAccess.open(V6_OUT+".tmp",FileAccess.WRITE)
 f.store_32(MAGIC);f.store_32(bytes.size());f.store_32(hash(bytes)&0xffffffff);f.store_buffer(bytes.compress(FileAccess.COMPRESSION_ZSTD))
 f.flush()
 if f.get_error()!=OK:quit(2);return
 f.close()
 var error=DirAccess.rename_absolute(ProjectSettings.globalize_path(V6_OUT+".tmp"),ProjectSettings.globalize_path(V6_OUT))
 print("REPLAN_BAKE regions=",replan_points.size()," transactions=",transactions.size()," lots=",moved.size()," edges=",edges.size()," bytes=",FileAccess.get_file_as_bytes(V6_OUT).size())
 quit(0 if error==OK else 2)
