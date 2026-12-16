extends RefCounted
## Set dressing installed after street/transit/civic reservations, before
## ChunkGeometry prepares colliders. This module never places new buildings.
const Catalog=preload("res://scripts/world/building_theme_catalog.gd")
const Orientation=preload("res://scripts/world/lot_orientation.gd")
const Transit=preload("res://scripts/transit/network.gd")
const Obstacles=preload("res://scripts/world/obstacles.gd")
const District=preload("res://scripts/world/campaign_districts.gd")
const CELL:=800.
const TOWN_KINDS=["flowerbed","flowerbed","pavement"]
const DRESSING_ROLES={"town":TOWN_KINDS,"suburb":["suburb","garden","flowerbed"],
 "park":["park","garden"],"civic":["garden","pavement","flowerbed"],
 "exchange":["kiosk","pavement","flowerbed"],"workers":["suburb","garden"],
 "research":[],"industry":[],"works":[],"waterworks":["garden"],"food":["garden"]}
const THREAD_ASSETS={"beaver":"kiosk_reed","redneck":"kiosk_timber","spacex":"kiosk_alloy"}
# Paint palettes are precomputed literals; terrain remains the regional base.
const PALETTES={
 "beaver":{"edging":"6f6548","fill":"566c48","path":"ae9776","garden":"716046","crop":"87a065","paving":"92755d","stone":"aa9272","flower":"edbb7e"},
 "redneck":{"edging":"7c9062","fill":"638654","path":"ab9677","garden":"776445","crop":"527342","paving":"938d7e","stone":"aaa592","flower":"ea9f77"},
 "spacex":{"edging":"456572","fill":"466b64","path":"7f9ba0","garden":"324e4e","crop":"75a796","paving":"465c69","stone":"758d97","flower":"95d8cf"}
}

static func _segment_box(r:Rect2,a:Vector2,b:Vector2,pad:float)->bool:
 return District.collision_with_route(r,{"a":a,"b":b},pad)

static func _access_box(r:Rect2,points:PackedVector2Array,pad:float)->bool:
 for i in range(points.size()-1):
  if _segment_box(r,points[i],points[i+1],pad):return true
 return false

static func _plan_at(model,cell:Vector2i)->Dictionary:
 if not "district_plans" in model:return {}
 return model.district_plans.get(model.province(cell),{})

static func _parcels(model,cell:Vector2i)->Array:
 var raw=_plan_at(model,cell).get("parcels",[])
 return raw.values() if raw is Dictionary else raw

# Match the planner's native carts by position AND flag; unrelated carts
# and obstacles in the same footprint still participate in reservation checks.
static func _stall_index(site:Dictionary,prop:Dictionary)->int:
 if site.render_variant!="market_square" or prop.type!="cart" or not prop.get("district_market_stall",false):return -1
 var stalls:Array=site.get("stalls",[])
 for i in stalls.size():
  if Vector2(prop.position).is_equal_approx(stalls[i]):return i
 return -1

static func fits(model,cell:Vector2i,site:Dictionary,stops:Array=[],used:Array=[],roads:Array=[])->bool:
 var area:Rect2=site.rect
 var bounds:=Rect2(Vector2(cell)*CELL+Vector2.ONE*20.,Vector2.ONE*(CELL-40.))
 if not bounds.encloses(area.grow(3.)) or model.flooded(area):return false
 var data:Dictionary=model.chunks[cell]
 if roads.is_empty():roads=model.country.nearby_segments(cell)
 for edge:Dictionary in roads:
  if District.collision_with_route(area,edge,float(edge.width)*.5+13.):return false
 for stop:Dictionary in stops:
  var p:Vector2=stop.position
  # A planned plaza can neighbor a bus stop without risking the route.
  # Keep the wider precaution for *new* lots; use the native structure sizes here.
  var clearance:=94.
  if site.render_variant=="market_square":
   var real:Rect2=stop.get("footprint",Rect2())
   if real.has_area():
    if area.intersects(real.grow(4.)):return false
    continue
   if stop.get("mode","")=="bus":clearance=Transit.STATION_RADIUS+4.
  if area.grow(clearance).has_point(p):return false
 for b:Dictionary in data.buildings:
  if area.grow(14.).intersects(b.rect):return false
  var doorstep:Vector2=Vector2(b.rect.position)+Orientation.local_door(b)
  var front:=Orientation.facing(b)
  if _segment_box(area,doorstep,doorstep+front*76.,31.):return false
  if b.has("civic_site"):
   var civic:Dictionary=b.civic_site
   if area.intersects(civic.frontage.grow(10.)) or (civic.parking.has_area() and area.intersects(civic.parking.grow(12.))):return false
 for walk:Dictionary in data.get("campaign_walks",[]):
  if _access_box(area,walk.path,33.):return false
 for parcel:Dictionary in _parcels(model,cell):
  if parcel.get("id","")!="" and parcel.id==site.get("parcel_id",""):continue
  var land:Rect2=parcel.get("footprint",Rect2())
  if land.has_area() and area.intersects(land.grow(12.)):return false
  var path:PackedVector2Array=parcel.get("path",PackedVector2Array())
  if _access_box(area,path,30.):return false
 for farm:Dictionary in used:
  if area.grow(11.).intersects(farm.rect):return false
 for prop:Dictionary in model.chunk_props(data):
  if _stall_index(site,prop)<0 and Obstacles.solid_prop(prop.type) and area.intersects(Obstacles.prop_bounds(prop).grow(8.)):return false
 var base:Dictionary=model.bases.get(model.province(cell),{})
 if not base.is_empty():
  for what in ["rect","parking","driveway"]:
   var test:Rect2=base.get(what,Rect2())
   if test.has_area() and area.intersects(test.grow(16.)):return false
  var walk:PackedVector2Array=base.get("foot_access",PackedVector2Array())
  if _access_box(area,walk,30.):return false
 # Keep actor, story witnesses and their existing access visible.
 for p:Vector2 in [model.spawn,model.tavern.position,model.trump.position]:
  if area.grow(70.).has_point(p):return false
 return true

static func _junctions(roads:Array)->Array:
 var degree={}
 var positions={}
 for edge:Dictionary in roads:
  for p:Vector2 in [edge.a,edge.b]:
   var k:=Vector2i((p/8.).round())
   degree[k]=degree.get(k,0)+1;positions[k]=p
 var result=[]
 for k:Vector2i in degree:
  if degree[k]>=3:result.append(positions[k])
 result.sort_custom(func(a,b):return a.y<b.y if not is_equal_approx(a.y,b.y) else a.x<b.x)
 return result

# SpaceX workplace boxes fit beside actual buildings, not in a clean but
# unrelated field. Rects are paint only; no property/road edits or colliders.
static func _work_boxes(model,cell:Vector2i,stops:Array,roads:Array,used:Array)->Array:
 var result=[]
 for b:Dictionary in model.chunks[cell].buildings:
  if b.type not in ["workshop","barn","sx_lab","sx_hangar","sawmill"]:continue
  var host:String=b.get("id","")
  if host.is_empty() or b.get("destroyed",false):continue
  var lot:Rect2=b.rect
  var normal:=Orientation.facing(b)
  var tangent:=normal.orthogonal()
  var size:=Vector2(17.,62.) if absf(tangent.x)>.5 else Vector2(62.,17.)
  var width_half:=absf(tangent.dot(lot.size))*.5
  var depth_half:=absf(normal.dot(lot.size))*.5
  for sign_:float in [-1.,1.]:
   var at:=lot.get_center()+tangent*sign_*(width_half+32.)-normal*(depth_half*.26)
   var row:={"rect":Rect2(at-size*.5,size),"render_variant":"work_box","faction":"spacex",
    "variant":result.size(),"host_id":host,"host_rect":lot}
   var occupied:Array=used+result
   if not fits(model,cell,row,stops,occupied,roads):continue
   result.append(row)
   if result.size()>=2:return result
 return result

static func mark(model,cell:Vector2i,role:String,stops:Array=[])->Array:
 if model.generation<9:return []
 var land_use:="town" if role=="centre" else role
 if not DRESSING_ROLES.has(land_use):return []
 var faction:String=model.owner_at(cell) if model.has_method("owner_at") else "redneck"
 if not PALETTES.has(faction):return []
 if land_use in ["research","industry","works"] and faction!="spacex":return []
 if land_use in ["waterworks","food"] and faction!="beaver":return []
 var kinds:Array=DRESSING_ROLES[land_use].duplicate()
 var roads:Array=model.country.nearby_segments(cell)
 var origin:=Vector2(cell)*CELL
 var rng:=RandomNumberGenerator.new()
 rng.seed=model.cell_seed(cell,48137)
 var accepted=[]
 var trash_reserved:=false
 for parcel:Dictionary in _parcels(model,cell):
  var use:String=parcel.get("use","")
  if use=="trash":
   if trash_reserved:continue
   trash_reserved=true
  if use not in ["plaza","trash","garden","flowerbed","pavement","park","kiosk"] or parcel.cell!=cell:continue
  var patch:Rect2=parcel.footprint
  if use=="plaza" and (land_use!="town" or patch.size.x<160. or patch.size.y<103.):continue
  var row={"rect":patch,"render_variant":"market_square" if use=="plaza" else use,
   "faction":faction,"variant":0,"parcel_id":parcel.id,"path":parcel.get("path",PackedVector2Array())}
  if use=="plaza":
   row["stalls"]=parcel.get("stalls",[])
   row["workpoint"]=parcel.get("workpoint",patch.get_center())
   row["normal"]=parcel.get("normal",Vector2.DOWN)
   row["approach"]=parcel.get("approach",patch.get_center())
   row["road_join"]=parcel.get("road_join",row.approach)
  var safe:=fits(model,cell,row,stops,accepted,roads)
  if use=="plaza":
   # This is an already-approved plaza, not a new obstacle request. Existing
   # cart paint and masonry may coexist with approaches. Only new solid
   # ornamentation must pass the conservative placement halo.
   row["solid_decoration"]=safe
   accepted.append(row)
  elif safe:
   if use=="trash" and accepted.any(func(a):return a.render_variant=="trash"):continue
   accepted.append(row)
   var at:=kinds.find(use)
   if at>=0:kinds.remove_at(at)
 if faction=="spacex" and land_use in ["research","industry","works","exchange"]:
  accepted.append_array(_work_boxes(model,cell,stops,roads,accepted))
 if land_use in ["research","industry","works"]:return accepted
 for use:String in kinds:
  var shape:=Catalog.footprint(faction,use)
  var size:Vector2=shape.size
  var best={}
  var best_cost:=INF
  var shoreline:=faction=="beaver" and land_use in ["waterworks","food"]
  for i in (72 if shoreline else 24):
   var p:=origin+Vector2(rng.randf_range(83.,717.),rng.randf_range(83.,717.)) if shoreline else origin+Vector2(rng.randf_range(98.,702.),rng.randf_range(98.,702.))
   var row:={"rect":Rect2(p-size*.5,size),"render_variant":use,"faction":faction,"variant":rng.randi_range(0,3)}
   if not fits(model,cell,row,stops,accepted,roads):continue
   var penalty:float=p.distance_squared_to(origin+Vector2.ONE*400.)
   if use=="suburb" or use=="garden":penalty=-penalty
   if faction=="beaver" and use in ["garden","flowerbed"]:
    var bed:Rect2=row.rect
    if model.flooded(bed.grow(8.)):continue
    # Favor dry soil within 80 units of the real bank. Existing water layout
    # decides whether reeds can grow; elsewhere use a restrained forest bed.
    var near_water:bool=model.flooded(bed.grow(80.))
    row["moist_margin"]=near_water
    if land_use=="waterworks" and not near_water:continue
    if near_water:penalty-=800000.
   if penalty<best_cost:best_cost=penalty;best=row
  if not best.is_empty():accepted.append(best)
 # A multi-cell quarter has one bin allowance, not one per loaded chunk.
 # Other parcel cells may be dressed, but only plan.cell can add a fallback.
 if land_use in ["waterworks","food"] or trash_reserved or _plan_at(model,cell).get("cell",cell)!=cell:return accepted
 for p:Vector2 in _junctions(roads):
  var found:=false
  for off:Vector2 in [Vector2(108,108),Vector2(-108,108),Vector2(108,-108),Vector2(-108,-108),
    Vector2(164,164),Vector2(-164,164),Vector2(164,-164),Vector2(-164,-164)]:
   var row:={"rect":Rect2(p+off-Vector2.ONE*18.5,Vector2.ONE*37.),
    "render_variant":"trash","faction":faction,"variant":0}
   if not fits(model,cell,row,stops,accepted,roads):continue
   accepted.append(row);found=true;break
  if found:break
 return accepted

static func prop_rows(site:Dictionary)->Array:
 var center:Vector2=site.rect.get_center()
 match site.render_variant:
  "market_square":
   if not site.get("solid_decoration",false):return []
   var path:PackedVector2Array=site.get("path",PackedVector2Array()).duplicate()
   var workpoint:Vector2=site.get("workpoint",center)
   var approach:Vector2=site.get("approach",workpoint)
   path.append(approach);path.append(workpoint)
   var normal:Vector2=site.get("normal",Vector2.DOWN)
   var tangent:=normal.orthogonal()
   for offset:Vector2 in [-normal*50.,-normal*33.,tangent*68.,-tangent*68.]:
    var landmark:=_prop(center+offset,"monument",42.,"well")
    var bounds:=Obstacles.prop_bounds(landmark)
    if not site.rect.encloses(bounds.grow(3.)) or bounds.grow(25.).has_point(workpoint) or _access_box(bounds,path,25.):continue
    var collides:=false
    for at:Vector2 in site.get("stalls",[]):
     if bounds.grow(8.).intersects(Obstacles.prop_bounds({"position":at,"type":"cart"})):
      collides=true;break
    if not collides:return [landmark]
  "kiosk":
   var key:String=THREAD_ASSETS.get(site.faction,"kiosk_timber")
   var p:=_prop(center-Vector2(0,12),key,60.,"cart")
   var box:=Obstacles.prop_bounds(p)
   if site.rect.encloses(box) and not _access_box(box,site.get("path",PackedVector2Array()),25.):return [p]
  "trash":
   var p:=_prop(center,"bin",32.,"crate")
   if not _access_box(Obstacles.prop_bounds(p),site.get("path",PackedVector2Array()),22.):return [p]
 return []

static func _prop(p:Vector2,key:String,extent:float,shape:String)->Dictionary:
 return {"position":p,"type":shape,"scale":1.,"angle":0.,
  "regional_art":Catalog.ART+key,"regional_extent":extent,"outcast_grading":true}

static func install(model,cell:Vector2i,role:String,stops:Array=[])->Array:
 if model.generation<9:return []
 var data:Dictionary=model.chunks[cell]
 if data.get("quarter_art_installed",false):return data.get("quarter_art_sites",[])
 var sites:=mark(model,cell,role,stops)
 # Physically backed props go through the existing solid prop, collision
 # and pathfinding pipelines. The clearing aligns with accepted dry lots.
 var existing:Array=data.get("district_sites",[])
 for row:Dictionary in sites:
  if row.render_variant!="market_square":
   model.filter_props(data,func(p):
    return Obstacles.solid_prop(p.type) or not row.rect.has_point(p.position))
  for existing_prop:Dictionary in data.props:
   var stall_index:=_stall_index(row,existing_prop)
   if stall_index<0:continue
   existing_prop["regional_art"]=Catalog.ART+("stall_red" if stall_index%2==0 else "stall_green")
   existing_prop["regional_extent"]=59.
   existing_prop["outcast_grading"]=true
  data.props.append_array(prop_rows(row))
  existing.append(row)
 data["district_sites"]=existing
 data["quarter_art_installed"]=true
 data["quarter_art_sites"]=sites
 return sites

static func draw_ground(canvas,site:Dictionary)->void:
 var r:Rect2=site.rect
 var center:=r.get_center()
 var shades:Dictionary=PALETTES.get(site.faction,PALETTES.redneck)
 var path_ink:=Color(shades.path)
 match site.render_variant:
  "market_square":
   var border:=Color("baa589") if site.faction=="redneck" else Color(shades.path)
   var stone:=Color("a4a084") if site.faction=="redneck" else Color(shades.stone)
   var approach:Vector2=site.get("approach",center)
   var join:Vector2=site.get("road_join",approach)
   var work:Vector2=site.get("workpoint",center)
   var normal:Vector2=site.get("normal",Vector2.DOWN)
   # This is a marking of the exact native walking approach. End before
   # asphalt (roads paint above), never pretend to supply a new crossing.
   canvas.draw_line(approach,approach.lerp(join,.40),border,28.,true)
   canvas.draw_line(work,approach,border,28.,true)
   canvas.draw_rect(r,border)
   canvas.draw_rect(r.grow(-3),stone.darkened(.16))
   canvas.draw_rect(r.grow(-9),stone)

   for i in range(1,9):
    var x:=r.position.x+float(i)*r.size.x/9.
    canvas.draw_line(Vector2(x,r.position.y+9.),Vector2(x,r.end.y-9.),Color("817e71"),.85)
   for i in range(1,6):
    var y:=r.position.y+float(i)*r.size.y/6.
    canvas.draw_line(Vector2(r.position.x+9.,y),Vector2(r.end.x-9.,y),Color("817e71"),.85)
   canvas.draw_line(work,approach,border.lightened(.15),24.,true)
   canvas.draw_circle(work,10.,border.lightened(.2),true,-1.,true)
   for side:float in [-1.,1.]:
    var at:=center+normal*35.+normal.orthogonal()*side*62.
    var size:=Vector2(40.,20.) if absf(normal.y)>.5 else Vector2(20.,40.)
    var bed:=Rect2(at-size*.5,size)
    if r.grow(-9.).encloses(bed) and not _segment_box(bed,work,approach,15.):
     if site.faction=="beaver":_beaver_green(canvas,bed,site.variant,false,false)
     else:_bed(canvas,bed,site.variant,shades)
  "suburb","park":
   canvas.draw_rect(r,Color(shades.edging))
   canvas.draw_rect(r.grow(-5),Color(shades.fill))
   # Quiet suburb uses a different, loose long/short pedestrian layout.
   if site.render_variant=="suburb":
    canvas.draw_line(r.position+Vector2(13.,r.size.y*.72),Vector2(r.end.x-13.,r.position.y+r.size.y*.72),path_ink,13.,true)
    canvas.draw_line(center+Vector2(-21.,22.),center+Vector2(-21.,-35.),path_ink,11.,true)
   else:
    for side:float in [-1.,1.]:canvas.draw_arc(center+Vector2(side*37.,0.),26.,0.,TAU,24,path_ink,7.,true)
  "garden":
   if site.faction=="beaver":
    _beaver_green(canvas,r,site.variant,site.get("moist_margin",false),true)
    return
   canvas.draw_rect(r,Color(shades.garden))
   # Distinct planters and crop shapes are inset, not new obstacles.
   for i in 4:
    var y:=r.position.y+(i+1.)*r.size.y/5.
    canvas.draw_line(Vector2(r.position.x+8.,y),Vector2(r.end.x-8.,y),Color(shades.crop),4.,true)
    for j in 6:
     var at:=Vector2(r.position.x+(j+1.)*r.size.x/7.,y)
     canvas.draw_line(at+Vector2(-2.,-2.),at+Vector2(2.,2.),Color(shades.crop).lightened(.20),1.8,true)
  "flowerbed":
   if site.faction=="beaver":_beaver_green(canvas,r,site.variant,site.get("moist_margin",false),false)
   else:_bed(canvas,r,site.variant,shades)
  "work_box":_work_box_ground(canvas,r,site.variant)
  "pavement":
   canvas.draw_rect(r,Color(shades.paving))
   canvas.draw_rect(r.grow(-3.),Color(shades.stone))
   for i in range(1,5):
    var x:=r.position.x+i*r.size.x/5.
    canvas.draw_line(Vector2(x,r.position.y+3.),Vector2(x,r.end.y-3.),Color(shades.paving),1.)
  "kiosk":
   canvas.draw_rect(r,Color(shades.paving))
   canvas.draw_rect(r.grow(-3.),Color(shades.stone))
   canvas.draw_rect(Rect2(r.position.x+8.,r.end.y-30.,r.size.x-16.,21.),path_ink)
   for i in 3:
    var x:=center.x+(i-1.)*18.
    canvas.draw_line(Vector2(x,r.end.y-27.),Vector2(x,r.end.y-13.),Color(shades.paving),1.)
  "trash":canvas.draw_rect(r,Color(shades.paving))

static func _beaver_green(canvas,r:Rect2,seed:int,wet:bool,food:bool)->void:
 var p:=r.get_center()
 var soft:=PackedVector2Array()
 for i in 12:
  var bend:=.80+.155*sin(i*2.23+seed)
  soft.append(p+Vector2.from_angle(i*TAU/12.)*r.size*.5*bend)
 canvas.draw_colored_polygon(soft,Color("45583f") if wet else Color("645a42"))
 for i in (5 if food else 3):
  var shift:=Vector2(((i%3)-1)*r.size.x*.25,(-.22 if i%2 else .18)*r.size.y)
  canvas.draw_circle(p+shift,minf(r.size.x,r.size.y)*.15,Color("637543") if wet else Color("6a794a"),true,-1.,true)
 if food:
  for n in 3:
   var y:=p.y+(n-1.)*r.size.y*.22
   canvas.draw_line(Vector2(p.x-r.size.x*.34,y),Vector2(p.x+r.size.x*.34,y),Color("674e2f"),3.5,true)
   for j in 7:
    var at:=Vector2(p.x+(j-3.)*r.size.x*.091,y)
    canvas.draw_line(at+Vector2(-2.,-2.),at+Vector2(2.,1.),Color("94aa58"),1.9,true)
 for i in (4 if wet else 2):
  var at:=p+Vector2((i-1.5)*r.size.x*.146,-r.size.y*.25)
  var height:=minf(9.,r.size.y*.26)
  var stalk:=Color("a4ae63") if wet else Color("7a9151")
  var hit:=Vector2(.7*(-1. if i%2 else 1.),-1.)
  canvas.draw_line(at,at+hit*height,stalk,1.,true)
  for j in 3:
   var joint:=at+hit*height*(j+1.)*.23
   canvas.draw_line(joint,joint+Vector2(-3.+j*.5,-2.),stalk,1.1,true)
   canvas.draw_line(joint,joint+Vector2(3.-j*.5,-1.5),stalk,1.1,true)

static func _work_box_ground(canvas,r:Rect2,variant:int)->void:
 # Recessed shallow planters, no shadow/volume that implies a hard stop.
 canvas.draw_rect(r,Color("506678"))
 canvas.draw_rect(r.grow(-2.),Color("243f43"))
 var spine:=Vector2.DOWN if r.size.y>r.size.x else Vector2.RIGHT
 var run:=maxf(r.size.x,r.size.y)*.5
 var p:=r.get_center()
 for i in 6:
  var at:=p+spine*(i-2.5)*run*.29
  var width:=4. if (i+variant)%2==0 else 2.8
  canvas.draw_circle(at,width,Color("6b9b82"),true,-1.,true)
  canvas.draw_circle(at+Vector2(-1.,-1.),width*.46,Color("9bc2ad"),true,-1.,true)

static func _bed(canvas,r:Rect2,seed:int,shades:Dictionary=PALETTES.redneck)->void:
 canvas.draw_rect(r,Color(shades.garden))
 canvas.draw_rect(r.grow(-2.),Color(shades.fill))
 for i in 6:
  var x:float=r.position.x+(i+1.)*r.size.x/7.
  var y:float=r.position.y+r.size.y*(.35+.19*float((i+seed)%3))
  canvas.draw_circle(Vector2(x,y),2.3,Color(shades.flower if (i+seed)%2 else "ece1a4"),true,-1.,true)
