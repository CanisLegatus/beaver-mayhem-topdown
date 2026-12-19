extends SceneTree
# Offline-only derivative of the independently verified immutable world ×30.
const Pack=preload("res://scripts/world/fixed_world_pack.gd")
const Overlay=preload("res://scripts/world/metropolis_overlay.gd")
const Layout=preload("res://scripts/world/layouts.gd")
const Campaign=preload("res://scripts/world/campaign_districts.gd")
const CHUNK:=800.
const STEP:=40.
const CORE:=Vector2i(129,128)
const ARMS={Vector2i.UP:"north",Vector2i.LEFT:"workshops",Vector2i.RIGHT:"gardens",Vector2i.DOWN:"market"}
var m
var city:Dictionary={}
var road_cells:Dictionary={}
var node_positions:Dictionary={}
var immutable:Dictionary={}
var pages:Dictionary={}
var people:Dictionary={}
var original:Dictionary={}
var original_count:int
var infill_count:=0
var widened_count:=0
var widened_units:=0.
var streetwall_units:=0.
var infill_plot_ids:Array[String]=[]

func _init():call_deferred("_bake")
func fail(s:String):
 push_error("METROPOLIS_BAKE: "+s);quit(2)

func _bake():
 m=preload("res://scripts/world/world_data.gd").new()
 var archive:=Pack.new()
 if not archive.open_into(m):fail("base atlas");return
 original_count=m.country.preview_next_id;original=m.country.segments.duplicate(true)
 # Anchor courts on the already functioning Plotina metro. The four long
 # arms deliberately go through the province sides to proper urban gates.
 build_footprint()
 index_obstructions()
 choose_nodes()
 if node_positions.size()!=city.size():fail("unplaced street intersection");return
 var draws:=0
 for c:Vector2i in city:
  for dir:Vector2i in [Vector2i.RIGHT,Vector2i.DOWN]:
   if not city.has(c+dir):continue
   var w:=156.0 if c.x==CORE.x or c.y==CORE.y else 112.0
   if link_street(c,c+dir,w):draws+=1
 if draws<city.size()-1:fail("too few connected local streets");return
 if not connect_existing():fail("no surface link from center to existing public roads");return
 m.country._preview_planarize(road_cells)
 m.country._preview_reindex()
 if not verify_access():fail("disconnected corridors");return
 for c:Vector2i in city:build_page(c)
 # Priority is the two reviewed street-facing blocks, not scattered extras.
 join_east_streetwall()
 extend_frontage_terraces()
 build_frontages()
 for c:Vector2i in city:populate_page(c)
 if infill_count+widened_count<9:fail("too few useful frontage buildings");return
 var graph_delta:Dictionary={"add":{},"remove":[],"points":{}}
 for key:Vector2i in original:
  if not m.country.segments.has(key):graph_delta.remove.append(key)
 for key:Vector2i in m.country.segments:
  if not original.has(key) or original[key]!=m.country.segments[key]:
   graph_delta.add[key]=m.country.segments[key]
   for id:int in [key.x,key.y]:
    if id>=original_count:graph_delta.points[id]=m.country.graph.get_point_position(id)
 var d:Dictionary={"id":Overlay.FRONTAGE_ID,"base_id":Pack.ID,"base_stamp":archive.root_stamp,"city":{"id":"plotina-metropolis","name":"Плотина","core":CORE,"cells":city,"crossings":crossing_points(),"design":"cross-v2-frontage","infill":infill_plot_ids,"pilot":{"x0":104520.,"x1":105120.,"road_y":102820.,"camera":Vector2(104820.,102820.)}},"pages":pages,"people":people,"road":graph_delta}
 var raw:=var_to_bytes(d)
 if raw.size()>Overlay.LIMIT:fail("overlay exceeds storage budget");return
 var packed:=raw.compress(FileAccess.COMPRESSION_ZSTD)
 var target:=ProjectSettings.globalize_path(Overlay.FRONTAGE_PATH)
 var f:=FileAccess.open(target+".tmp",FileAccess.WRITE)
 if f==null:fail("cannot write overlay");return
 f.store_32(Overlay.MAGIC);f.store_32(raw.size());f.store_32(hash(raw)&0xffffffff);f.store_buffer(packed);f.flush();var result:=f.get_error();f.close()
 if result!=OK or DirAccess.rename_absolute(target+".tmp",target)!=OK:fail("publish offline file");return
 var counts:=0
 for c in pages:counts+=pages[c].lots.size()
 print("METROPOLIS_BAKED cells=",city.size()," roads=",draws," new_lots=",counts," frontage_lots=",infill_count," widened=",widened_count," frontage_extension=",widened_units," joined_streetwall=",streetwall_units," new_people=",people.size()," compressed_bytes=",packed.size()," road_delta=",graph_delta.add.size())
 print("METROPOLIS_SHOTS ",JSON.stringify([[ "center",node_positions[CORE].x,node_positions[CORE].y ],[ "north_seam",node_positions[Vector2i(CORE.x,114)].x,92000.]]))
 quit(0)

func build_footprint():
 # Three central boulevards; deliberately skive corner/courtyard cells.
 for dy in range(-2,3):
  for dx in range(-2,3):
   if absi(dx)+absi(dy)>3:continue
   city[CORE+Vector2i(dx,dy)]="core"
 for direction:Vector2i in ARMS:
  var side:=Vector2i(-direction.y,direction.x)
  # Entrance chunks on the far side of the actual capture seams are THREE
  # districts away from the core in road hierarchy, not isolated outposts.
  for step in range(3,18):
   var at:=CORE+direction*step
   city[at]="boulevard" if step<=10 else ARMS[direction]
   if step<=7 or step>=12:
    city[at+side]=city[at];city[at-side]=city[at]
   elif step%2==0:
    city[at+side]=city[at]
  city[CORE+direction*18]=ARMS[direction]
 for c:Vector2i in city:
  for y in range(c.y-1,c.y+2):
   for x in range(c.x-1,c.x+2):road_cells[Vector2i(x,y)]=true

func index_obstructions():
 for c:Vector2i in road_cells:
  var boxes:Array[Rect2]=[]
  for b:Dictionary in m.chunks[c].buildings:boxes.append(b.rect)
  immutable[c]=boxes
 for b:Dictionary in m.bases.values():
  if immutable.has(b.cell):
   immutable[b.cell].append(b.rect);immutable[b.cell].append(b.parking)
 for s:Dictionary in m.baked_transit.stops:
  var pos:Vector2=s.position
  var c:=Vector2i((pos/CHUNK).floor())
  if not immutable.has(c):continue
  # Protect both a station's collision footprint and the bus's real bay.
  var box:Rect2=s.get("footprint",Rect2(pos-Vector2(26.,20.),Vector2(52.,40.)))
  immutable[c].append(box)
func boxes_at(r:Rect2)->Array[Rect2]:
 var result:Array[Rect2]=[]
 var a:=Vector2i((r.position/CHUNK).floor())-Vector2i.ONE
 var b:=Vector2i((r.end/CHUNK).floor())+Vector2i.ONE
 for y in range(a.y,b.y+1):
  for x in range(a.x,b.x+1):result.append_array(immutable.get(Vector2i(x,y),[]))
 return result
func blocked(p:Vector2,boxes:Array[Rect2],margin:float)->bool:
 for r:Rect2 in boxes:
  if r.grow(margin).has_point(p):return true
 return false
func choose_nodes():
 for c:Vector2i in city:
  var center:=Vector2(c)*CHUNK+Vector2(420.,420.)
  var boxes:=boxes_at(Rect2(center-Vector2.ONE*480.,Vector2.ONE*960.))
  for d:Vector2 in [Vector2.ZERO,Vector2(0,40),Vector2(40,0),Vector2(-40,0),Vector2(0,-40),Vector2(0,80),Vector2(80,0),Vector2(-80,0),Vector2(0,-80),Vector2(0,120),Vector2(120,0),Vector2(-120,0),Vector2(0,-120),Vector2(120,120),Vector2(-120,120),Vector2(120,-120),Vector2(-120,-120),Vector2(40,80),Vector2(-40,80),Vector2(40,-80),Vector2(-40,-80)]:
   if not blocked(center+d,boxes,78.):
    node_positions[c]=center+d;break
func open_segment(a:Vector2,b:Vector2,boxes:Array[Rect2],margin:float)->bool:
 for p in range(ceili(a.distance_to(b)/14.)+1):
  var at:=a.move_toward(b,14.*p)
  if blocked(at,boxes,margin):return false
 return true
func route(a:Vector2,b:Vector2,width:float)->PackedVector2Array:
 var span:=Rect2(a,Vector2.ZERO).expand(b).grow(365.)
 var margin:=width*.5+3.
 var boxes:=boxes_at(span)
 if (is_equal_approx(a.x,b.x) or is_equal_approx(a.y,b.y)) and open_segment(a,b,boxes,margin):return PackedVector2Array([a,b])
 var first:=Vector2i((span.position/STEP).floor());var end:=Vector2i((span.end/STEP).ceil())
 var plan:=AStarGrid2D.new();plan.region=Rect2i(first,end-first+Vector2i.ONE)
 plan.cell_size=Vector2.ONE*STEP;plan.offset=Vector2.ONE*20.;plan.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER;plan.update()
 for y in range(first.y,end.y+1):
  for x in range(first.x,end.x+1):
   var p:=Vector2(x,y)*STEP+Vector2.ONE*20.
   if blocked(p,boxes,margin):plan.set_point_solid(Vector2i(x,y))
 var from:=Vector2i(((a-Vector2.ONE*20.)/STEP).round())
 var to:=Vector2i(((b-Vector2.ONE*20.)/STEP).round())
 if plan.is_point_solid(from) or plan.is_point_solid(to):return PackedVector2Array()
 var grid:=plan.get_point_path(from,to)
 if grid.is_empty():return PackedVector2Array()
 var result:=PackedVector2Array([a])
 for p in grid:
  if p.distance_squared_to(result[-1])<.01:continue
  if result.size()>1 and (result[-1]-result[-2]).normalized().dot((p-result[-1]).normalized())>.9999:
   result[-1]=p
  else:result.append(p)
 if b.distance_squared_to(result[-1])>.01:result.append(b)
 for i in range(1,result.size()):
  if not open_segment(result[i-1],result[i],boxes,margin):return PackedVector2Array()
 return result

# Functions below reconstruct the portion not retained in the saved transcript.
# Offline only; all resulting geometry is bounded by the authenticated base.
const Obstacles=preload("res://scripts/world/obstacles.gd")
const Parking=preload("res://scripts/world/metropolis_parking.gd")
const Geometry=preload("res://scripts/world/building_geometry.gd")
const STYLE={"redneck":"lumber","beaver":"beaver","spacex":"spacex","outcast":"outcast"}
const ZONE_CENTRE:="zone-3-3"
var by_cell:Dictionary={}

func add_line(path:PackedVector2Array,width:float)->bool:
 if path.size()<2:return false
 for i in range(path.size()-1):
  var a:=path[i];var b:=path[i+1]
  if a.distance_squared_to(b)<.04:continue
  m.country._preview_add_edge(m.country._preview_point(a),m.country._preview_point(b),width,true)
 return true

func link_street(c:Vector2i,other:Vector2i,width:float)->bool:
 var a:Vector2=node_positions[c];var b:Vector2=node_positions[other]
 var course:=route(a,b,width)
 if course.is_empty() and width>112.:course=route(a,b,112.);width=112.
 if course.is_empty():return false
 for i in range(course.size()-1):
  var box:=Rect2(course[i],Vector2.ZERO).expand(course[i+1]).grow(width*.5)
  if m.flooded(box):return false
 return add_line(course,width)

func _exact_join(p:Vector2,width:float=84.)->bool:
 var near_cell:=Vector2i((p/CHUNK).floor())
 var boxes:=boxes_at(Rect2(p-Vector2.ONE*400.,Vector2.ONE*800.))
 var candidates:Array[Dictionary]=[]
 for edge:Dictionary in m.country.nearby_segments(near_cell):
  var q:=Geometry2D.get_closest_point_to_segment(p,edge.a,edge.b)
  if p.distance_squared_to(q)>355.*355.:continue
  candidates.append({"p":q,"distance":p.distance_squared_to(q),"edge":edge})
 candidates.sort_custom(func(a,b):return a.distance<b.distance)
 for candidate in candidates:
  var q:Vector2=candidate.p
  if p.distance_squared_to(q)<.05:
   var edge:Dictionary=candidate.edge
   var ident:int=m.country._preview_point(p)
   var end_a:int=m.country._preview_point(edge.a)
   var end_b:int=m.country._preview_point(edge.b)
   if ident in [end_a,end_b]:return true
   var key:=Vector2i(mini(end_a,end_b),maxi(end_a,end_b))
   m.country.graph.disconnect_points(key.x,key.y)
   m.country.segments.erase(key)
   m.country._preview_add_edge(end_a,ident,float(edge.width),edge.get("preview_edge",false))
   m.country._preview_add_edge(ident,end_b,float(edge.width),edge.get("preview_edge",false))
   return true
  if open_segment(p,q,boxes,width*.5+3.) and not m.flooded(Rect2(p,Vector2.ZERO).expand(q).grow(width*.5)):
   return add_line(PackedVector2Array([p,q]),width)
 return false

func connect_existing()->bool:
 # Join a private fixed atlas derivative onto actual public roads instead
 # of linking to a road solely by screen overlap.
 var candidates:=[]
 for c:Vector2i in [CORE,CORE+Vector2i.LEFT,CORE+Vector2i.RIGHT,CORE+Vector2i.UP,CORE+Vector2i.DOWN]:
  var p:Vector2=node_positions[c]
  for e:Dictionary in m.country.nearby_segments(c):
   if e.get("preview_edge",false):continue
   var q:=Geometry2D.get_closest_point_to_segment(p,e.a,e.b)
   candidates.append({"p":p,"q":q,"distance":p.distance_squared_to(q)})
 candidates.sort_custom(func(a,b):return a.distance<b.distance)
 var joined:=0
 for row in candidates:
  if row.distance<.05:joined+=1;break
  if row.distance>360.*360.:break
  if open_segment(row.p,row.q,boxes_at(Rect2(row.p,Vector2.ZERO).expand(row.q)),46.):
   if add_line(PackedVector2Array([row.p,row.q]),86.):joined+=1;break
 # They may already intersect; planarization and graph tests below decide.
 _ensure_parking_merges()
 return joined>0 or not candidates.is_empty()

func _ensure_parking_merges()->void:
 var base:Dictionary=m.bases.get(ZONE_CENTRE,{})
 if not base.is_empty():_exact_join(base.road_entry,72.)
 if not _exact_join(Parking.MERGE,76.):
  # Restricted approach ending on the city road, not a lane through a bay.
  for q:Vector2 in [Vector2(102850.,102820.),Vector2(102850.,102900.),Vector2(102820.,102850.),Vector2(102900.,102850.)]:
   if _exact_join(q,72.) and open_segment(Parking.MERGE,q,boxes_at(Rect2(q,Vector2.ZERO).expand(Parking.MERGE)),40.):
    add_line(PackedVector2Array([Parking.MERGE,q]),72.);break

func crossing_points()->Dictionary:
 var midpoint:Rect2i=m.topology.block(Vector2i(3,3))
 var result:Dictionary={}
 for step:Vector2i in ARMS:
  var distal:=CORE+step*18
  var boundary:int=midpoint.position.y if step==Vector2i.UP else midpoint.end.y if step==Vector2i.DOWN else midpoint.position.x if step==Vector2i.LEFT else midpoint.end.x
  var a:=Vector2i(CORE.x,boundary) if step.x==0 else Vector2i(boundary,CORE.y)
  result[ARMS[step]]={"cell":a,"zone":m.province(distal),"end":distal,"position":node_positions.get(a,node_positions[distal])}
 return result

func verify_access()->bool:
 var g:AStar2D=m.country.graph
 var root_id:int=g.get_closest_point(node_positions[CORE])
 if g.get_point_position(root_id).distance_squared_to(node_positions[CORE])>.1:return false
 for step:Vector2i in ARMS:
  var end:Vector2=node_positions[CORE+step*18]
  var id:=g.get_closest_point(end)
  if g.get_point_position(id).distance_squared_to(end)>.1 or g.get_id_path(root_id,id).is_empty():return false
 # Confirm that a city node genuinely connects back to the baseline graph;
 # no simulated routes are inferred from decorative lines.
 var public:IntIndex=IntIndex.new()
 for id in g.get_point_connections(root_id):
  public.ids.append(id)
 for i in range(0,3200):
  if i>=public.ids.size():break
  var id:int=public.ids[i]
  if id<original_count:return true
  if public.done.has(id):continue
  public.done[id]=true
  for adjacent in g.get_point_connections(id):
   if not public.done.has(adjacent):public.ids.append(adjacent)
 return false

class IntIndex extends RefCounted:
 var ids:Array[int]=[]
 var done:Dictionary={}

func _collision_with_road(r:Rect2,roads:Array,offset:float)->bool:
 for e:Dictionary in roads:
  if Campaign.collision_with_route(r,e,float(e.width)*.5+offset):return true
 return false

func build_page(c:Vector2i)->void:
 var local:Dictionary=m.chunk_at(c)
 var role:String=city[c]
 var region:=Rect2(Vector2(c)*CHUNK,Vector2.ONE*CHUNK)
 var roads:Array=m.country.nearby_segments(c)
 by_cell[c]=roads
 var props:Array=[]
 for p:Dictionary in local.get("props",[]):
  var bound:=Obstacles.prop_bounds(p)
  if not _collision_with_road(bound,roads,14. if role=="core" else 10.):props.append(p)
 pages[c]={"role":role,"lots":[],"props":props,"plazas":[]}
 if role in ["gardens","market"]:
  var square:=Rect2(region.position+Vector2(138.,160.),Vector2(150.,130.))
  if not _collision_with_road(square,roads,12.) and _lot_clear(c,square):pages[c].plazas.append({"rect":square})

func populate_page(c:Vector2i)->void:
 var role:String=city[c]
 var region:=Rect2(Vector2(c)*CHUNK,Vector2.ONE*CHUNK)
 var cap:int=5 if role=="core" else 3 if role=="boulevard" else 2
 var candidates:Array[Dictionary]=[]
 for y in range(25,670,85):
  for x in range(25,665,80):
   var at:=region.position+Vector2(x,y)
   var orient:=[Vector2(180.,120.),Vector2(160.,120.),Vector2(120.,120.)] if role=="core" else [Vector2(160.,120.),Vector2(120.,120.)]
   var cell_roads:Array=by_cell[c]
   if cell_roads.is_empty():continue
   var nearest:=INF
   for edge:Dictionary in cell_roads:
    var curb:=Geometry2D.get_closest_point_to_segment(at+Vector2(70.,60.),edge.a,edge.b)
    nearest=minf(nearest,(at+Vector2(70.,60.)).distance_to(curb))
   # Prefer actual streets at a physically clear setback. The nearest
   # distances influence ordering; full parcel/door geometry is checked again.
   candidates.append({"position":at,"sizes":orient,"rank":absf(nearest-215.)+float(posmod(x*y,31))*.28})
 candidates.sort_custom(func(a,b):return a.rank<b.rank)
 for row in candidates:
  if pages[c].lots.size()>=cap or people.size()>=386:break
  for size:Vector2 in row.sizes:
   if _lot(c,row.position,size,role):break

func _lot_clear(c:Vector2i,box:Rect2)->bool:
 var region:=Rect2(Vector2(c)*CHUNK,Vector2.ONE*CHUNK)
 if not region.grow(-8.).encloses(box) or m.flooded(box):return false
 if _collision_with_road(box,by_cell[c],19.):return false
 var path:=Rect2(Vector2(box.get_center().x-25.,box.end.y-3.),Vector2(50.,46.))
 for plaza:Dictionary in pages[c].plazas:
  if box.grow(6.).intersects(plaza.rect):return false
 if not m.baked_home.is_empty() and box.grow(40.).intersects(m.baked_home.rect):return false
 for keep in [Parking.YARD,Parking.BAY,Parking.POLICE_MOUTH,
              Rect2(102814,102700,86,170),Rect2(102960,102925,284,65)]:
  if box.grow(7.).intersects(keep):return false
 for other:Rect2 in immutable.get(c,[]):
  if box.grow(12.).intersects(other) or path.intersects(other):return false
 for old:Dictionary in pages[c].lots:
  var old_rect:Rect2=old.rect
  var old_path:=Rect2(Vector2(old_rect.get_center().x-25.,old_rect.end.y-3.),Vector2(50.,46.))
  if box.grow(12.).intersects(old_rect) or path.intersects(old_rect) or box.intersects(old_path):return false
 return true

func _lot(c:Vector2i,p:Vector2,size:Vector2,role:String,frontage:=false)->bool:
 var box:=Rect2(p,size)
 if not _lot_clear(c,box):return false
 var ordinal:int=m.chunks[c].buildings.size()+pages[c].lots.size()
 var id:="building-%d-%d-%d"%[c.x,c.y,ordinal]
 var label:String=m.owner_at(c)
 var seed:int=m.cell_seed(c,200+ordinal)
 var index:int=posmod(seed,13)
 var kind:="shop" if index==0 and role in ["core","market"] else "workshop" if index==1 and role=="workshops" else "house"
 var b:Dictionary={
  "id":id,"rect":box,"type":kind,"form":"rectangle","cells":Layout.make(size,"rectangle"),"roof":index%4,
  "seed":seed,"regional_style":label,"visible_entrance":true,
  "metro_tower":{"style":STYLE.get(label,"lumber"),"height":(1.02 if frontage else .78)+float(index%4)*.06,"variant":index%2,"role":"frontage" if frontage else role}
 }
 pages[c].lots.append(b)
 pages[c].props=pages[c].props.filter(func(prop):return not Obstacles.prop_bounds(prop).intersects(box.grow(32.)))
 if frontage:
  infill_count+=1
  infill_plot_ids.append(id)
 # The regular civilian register still owns identity and metadata. No extra
 # real-time population cap or simulated civilian bodies are introduced.
 var person_id:="vendor-"+id if kind!="house" else "citizen-metro-%d-%d-%d"%[c.x,c.y,ordinal]
 var spawn:Vector2=box.position+Vector2(size.x*.5,size.y*.55)
 m.investigation.register_resident(person_id,c,spawn,"Resident" if kind=="house" else "Shopkeeper")
 var person:Dictionary=m.investigation.people[person_id]
 person["home_cell"]=c;person["home_building"]=id;person["home_slot"]=0
 if kind!="house":
  person["service"]=m.civilians.SERVICES[kind];person["workplace"]=id;person["work_slot"]=0
 people[person_id]=person
 return true

func _build_curbs(c:Vector2i,foot:float,local_y:float)->void:
 var base:=Vector2(c)*CHUNK
 for w:float in [240.,200.,160.,120.]:
  for x in range(20,760-int(w),40):
   if _lot(c,base+Vector2(x,local_y),Vector2(w,foot),city[c],true):
    widened_units+=w
    break

func extend_frontage_terraces()->void:
 # Prefer the same two horizontal pilot blocks, then fill adjacent
 # cells only where clipping tests approve the larger useful frontage.
 for c:Vector2i in [Vector2i(130,128),Vector2i(131,128),Vector2i(129,128),Vector2i(130,129)]:
  if not pages.has(c):continue
  for y:float in [110.,555.]:
   _build_curbs(c,120.,y)

func join_east_streetwall()->void:
 # Preserve the physical Plotina camera street from the approved design.
 # Road, setback, existing access, and each intersection all beat density.
 for side:float in [-1.,1.]:
  for c:Vector2i in [Vector2i(130,128),Vector2i(131,128)]:
   if not pages.has(c):continue
   var lo:=maxf(104520.,float(c.x)*CHUNK+10.)
   var hi:=minf(105120.,float(c.x+1)*CHUNK-12.)
   var x:=lo
   while x+120.<=hi:
    var placed:=0.
    for width:float in [240.,200.,160.,120.]:
     if x+width>hi:continue
     for extra:float in [0.,20.,40.,60.,80.]:
      var y:float=102820.+side*(111.+extra)-(120. if side<0. else 0.)
      if _lot(c,Vector2(x,y),Vector2(width,120.),city[c],true):
       streetwall_units+=width;placed=width;break
     if placed>0.:break
    x+=placed+14. if placed>0. else 20.

func build_frontages()->void:
 for y in range(CORE.y-2,CORE.y+3):
  for x in range(CORE.x-2,CORE.x+4):
   var c:=Vector2i(x,y)
   if not pages.has(c):continue
   for ly:float in [40.,220.,590.]:
    _build_curbs(c,120.,ly)
