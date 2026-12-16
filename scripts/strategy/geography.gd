extends RefCounted
const Obstacles=preload("res://scripts/world/obstacles.gd")
const WALK_CLEARANCE=28.0
const YARD_CLEARANCE=92.0
const Topology=preload("res://scripts/world/province_topology.gd")
# WorldData owns the profile. Older generators may not have one.
static func topology(model):
 var existing=model.get("topology")
 return existing if existing!=null else Topology.new(model.generation)
# Compatibility for older scalar callers; new models call topology.province().
static func province(cell:Vector2i,offset=0,count=5,side:int=3)->String:
 cell-=Vector2i.ONE*offset
 if cell.x<0 or cell.y<0 or cell.x>=count*side or cell.y>=count*side:return "frontier"
 return "zone-%d-%d"%[cell.x/side,cell.y/side]
static func reserve_bases(model):
 model.bases.clear()
 var profile=topology(model)
 for y in range(model.province_count):
  for x in range(model.province_count):
   var cell:Vector2i=profile.center(Vector2i(x,y));var data=model.chunks[cell];var base=Vector2(cell)*800
   # Generation reserves the lower half of every HQ chunk before investigation homes.
   var chosen=Rect2(base+Vector2(105,530),Vector2(180,90))
   var parking=Rect2(base+Vector2(490,515),Vector2(290,270))
   var driveway=Rect2(base+Vector2(590,440),Vector2(160,345))
   var fort_site=base+Vector2(180,730)
   var slots=[]
   for column in range(3):slots.append(base+Vector2(535+column*88,690))
   data.props=data.props.filter(func(p):return not chosen.grow(35).has_point(p.position) and not parking.grow(30).has_point(p.position) and not driveway.has_point(p.position) and not Rect2(fort_site-Vector2(110,65),Vector2(220,130)).has_point(p.position))
   var id=model.province(cell)
   model.bases[id]={"id":id,"cell":cell,"rect":chosen,"terminal":chosen.get_center()+Vector2(0,-15),"entrance":chosen.get_center()+Vector2(0,70),"fort_site":fort_site,"parking":parking,"slots":slots,"driveway":driveway,"road_entry":base+Vector2(650,440)}
# The existing HQ and bay positions are stable across old saves. Remove solid props
# along their physical approaches after streets and neighboring parcels are finalized.
static func clear_base_access(model):
 for base in model.bases.values():
  var road:Vector2=base.road_entry
  var nearest=INF
  for segment in model.country.nearby_segments(base.cell):
   var junction=Geometry2D.get_closest_point_to_segment(base.road_entry,segment.a,segment.b)
   var distance=base.road_entry.distance_squared_to(junction)
   if distance<nearest:
    nearest=distance;road=junction
  var turn=Vector2(base.rect.end.x+105,base.entrance.y)
  var walk=PackedVector2Array([base.terminal+Vector2(0,24),base.entrance,turn,Vector2(turn.x,base.road_entry.y),base.road_entry,road])
  var yard=[]
  for bay in base.slots:
   yard.append(PackedVector2Array([bay,Vector2(bay.x,base.road_entry.y),base.road_entry,road]))
  base["foot_access"]=walk
  base["vehicle_access"]=yard
  var reserved=[]
  add_clearance(reserved,walk,WALK_CLEARANCE)
  for route in yard:add_clearance(reserved,route,YARD_CLEARANCE)
  var touched={}
  for corridor in reserved:
   var first=Vector2i((corridor.position/800).floor())
   var last=Vector2i((corridor.end/800).floor())
   for y in range(first.y,last.y+1):
    for x in range(first.x,last.x+1):touched[Vector2i(x,y)]=true
  for cell in touched:
   if not model.chunks.has(cell):continue
   var data=model.chunks[cell]
   data.props=data.props.filter(func(prop):
    if not Obstacles.solid_prop(prop.type):return true
    var footprint=Obstacles.prop_bounds(prop)
    return not reserved.any(func(corridor):return corridor.intersects(footprint))
   )

static func add_clearance(rects:Array,route:PackedVector2Array,padding:float):
 for i in range(1,route.size()):
  rects.append(Rect2(route[i-1],Vector2.ZERO).expand(route[i]).grow(padding))

static func territories(model)->Dictionary:
 var result={}
 var profile=topology(model)
 for y in range(model.province_count):
  for x in range(model.province_count):
   var id="zone-%d-%d"%[x,y];var b=model.bases[id];var owner=model.owners[id]
   var cells:Array=profile.cells(Vector2i(x,y))
   result[id]={"id":id,"cell":b.cell,"cells":cells,"district":model.investigation.district(b.cell),"zone":Vector2i(x,y),"bounds":profile.bounds(Vector2i(x,y)),"base":b.duplicate(true),"base_hp":400.0,"owner":owner,"status":"Secure","garrison":9,"militia":[],"buildings":{},"queue":[],"history":[],"resources":3+posmod(model.cell_seed(b.cell),4),"supplied":true,"capture":0.0,"claimant":"","control":b.entrance,"site":b.fort_site,"buildable":b.fort_site.is_finite(),"stock":40.0,"sabotaged_until":0.0}
 result.frontier={"id":"frontier","cell":Vector2i.ONE*(model.chunk_count-1),"cells":[],"district":"Border wilderness","zone":Vector2i(-1,-1),"bounds":Rect2(),"base":{},"base_hp":0.0,"owner":"neutral","status":"Frontier","garrison":0,"militia":[],"buildings":{},"queue":[],"history":[],"resources":0,"supplied":false,"capture":0.0,"claimant":"","control":Vector2.ONE*(model.world_size()-400),"site":Vector2.ONE*(model.world_size()-400),"buildable":false,"stock":0.0,"sabotaged_until":0.0}
 return result
