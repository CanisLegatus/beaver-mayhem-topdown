extends RefCounted
const Layouts=preload("res://scripts/world/layouts.gd")
const Topology=preload("res://scripts/world/province_topology.gd")
const DistrictPlanner=preload("res://scripts/world/district_planner.gd")
const Atlas=preload("res://scripts/world/district_atlas.gd")
const SIZE=12800
const CHUNK=800
const COUNT=16
const WIDE_FRONTIER_GENERATION=6
const WIDE_FRONTIER_WIDTH=3
const LARGE_PROVINCE_COUNT=7
const BIOMES={
 "forest":{"color":Color("263d34"),"population":["lumberjack","lumberjack","engineer"],"count":6},
 "field":{"color":Color("525339"),"population":["lumberjack","engineer"],"count":7},
 "town":{"color":Color("444a43"),"population":["lumberjack","lumberjack","lumberjack","engineer"],"count":9},
 "suburb":{"color":Color("384e48"),"population":["engineer","engineer","engineer","engineer","lumberjack","lumberjack","lumberjack","lumberjack","lumberjack","musk"],"count":7},
 "junkyard":{"color":Color("51453b"),"population":["engineer","lumberjack"],"count":9},
 "camp":{"color":Color("3f5654"),"population":["engineer","engineer","lumberjack"],"count":9},
 "spacex":{"color":Color("374650"),"population":["engineer","musk"],"count":9}}
var civilians=preload("res://scripts/strategy/civilian_life.gd").new()
var investigation=preload("res://scripts/investigation/case_data.gd").new()
var terrain_noise=FastNoiseLite.new()
var regions=[]
var world_seed=1
var generation=1
var chunk_count=16
var province_count=5
var province_offset=0
var province_cells=3
var province_span=2400
var topology=Topology.new(1)
var owners={}
# Gen11 retains the original seed, ordering, positions, and density, but stores
# cold ambient props as columns rather than one allocated Dictionary per object.
static func chunk_props(data:Dictionary)->Array:
 if not data.has("ambient_points"):return data.get("props",[])
 var points:PackedVector2Array=data.ambient_points
 var transforms:PackedFloat64Array=data.ambient_transforms
 var ids:PackedByteArray=data.ambient_ids
 var types:PackedStringArray=data.ambient_types
 var slots:PackedInt32Array=data.ambient_slots
 var rows:Array=[]
 for slot in slots:
  if slot<0:rows.append(data.props[-slot-1])
  else:rows.append({"position":points[slot],"type":types[ids[slot]],"scale":transforms[2*slot],"angle":transforms[2*slot+1]})
 for i in range(data.ambient_extra_size,data.props.size()):rows.append(data.props[i])
 return rows

static func pack_props(data:Dictionary,source:Array)->void:
 if not data.has("ambient_points"):
  data.props=source
  return
 var points:=PackedVector2Array()
 var transforms:=PackedFloat64Array()
 var ids:=PackedByteArray()
 var types:=PackedStringArray()
 var slots:=PackedInt32Array()
 var extras:Array=[]
 for prop:Dictionary in source:
  if prop.size()!=4 or not prop.has("angle"):
   slots.append(-extras.size()-1);extras.append(prop)
   continue
  var id:=types.find(prop.type)
  if id<0:
   id=types.size();types.append(prop.type)
  slots.append(points.size())
  points.append(prop.position);transforms.append(prop.scale);transforms.append(prop.angle);ids.append(id)
 data.ambient_points=points;data.ambient_transforms=transforms
 data.ambient_ids=ids;data.ambient_types=types;data.ambient_slots=slots
 data.ambient_extra_size=extras.size();data.props=extras

static func any_prop_near(data:Dictionary,position:Vector2,radius:float)->bool:
 var threshold:=radius*radius
 for point:Vector2 in data.get("ambient_points",PackedVector2Array()):
  if point.distance_squared_to(position)<threshold:return true
 for prop:Dictionary in data.get("props",[]):
  if Vector2(prop.position).distance_squared_to(position)<threshold:return true
 return false

static func filter_props(data:Dictionary,predicate:Callable)->void:
 pack_props(data,chunk_props(data).filter(predicate))

static func streaming_chunk(data:Dictionary)->Dictionary:
 if not data.has("ambient_points"):return data
 var copy:=data.duplicate()
 copy.props=chunk_props(data)
 return copy

var bridge_segments:Array[int]=[]
var bases={}
var chunks={}
var spawn=Vector2.ZERO
var trump={}
var tavern={}
var river_points=PackedVector2Array()
var country=preload("res://scripts/world/country_roads.gd").new()
var hamlets=PackedVector2Array()
var district_preview={}
var campaign_districts={}
var civic_sites:Dictionary={}
var district_blueprints:Dictionary={}
var district_plans:Dictionary={}
var district_pilot:Dictionary={}
var district_diagnostics:Dictionary={}
var district_centre:Dictionary={}
var world_pack
var baked_transit:Dictionary={}
var baked_home:Dictionary={}
var generation_cancel:Callable
func generation_cancelled()->bool:
 return generation_cancel.is_valid() and generation_cancel.call()

func generate(value:int,version=1,pilot=false,cancel:Callable=Callable()):
 generation_cancel=cancel
 district_preview={};campaign_districts={};district_blueprints={};district_plans={};district_pilot={};district_diagnostics={};district_centre={}
 generation=version
 var wide=version>=WIDE_FRONTIER_GENERATION
 topology=Topology.new(version)
 province_count=topology.province_count;province_offset=topology.province_offset
 province_cells=topology.province_cells;province_span=topology.province_span
 chunk_count=topology.chunk_count
 world_seed=value;chunks.clear();river_points.clear();bridge_segments.clear();build_owners()
 var rng=RandomNumberGenerator.new();rng.seed=world_seed
 spawn=Vector2(1600+rng.randi_range(0,2)*800+400,11620)
 if generation==1:
  for i in range(65):river_points.append(Vector2(i*200,12000+sin(i*.38+world_seed%40)*65))
  bridge_segments.assign([10,30,50])
 else:
  spawn=Vector2(spawn.x+800,world_size()-1780)
  if posmod(world_seed,4)!=0:
   var river_y=(8+posmod(world_seed,7))*800.0 if generation==2 else (7+3*posmod(world_seed,3))*800.0
   if wide:river_y+=2*CHUNK
   if generation>=Topology.LARGE:river_y*=float(chunk_count)/27.0
   var large_bridge_columns:Array[int]=[]
   if generation>=Topology.LARGE:
    for column in range(1,chunk_count-1,province_cells):large_bridge_columns.append(column)
   for i in range(chunk_count*4+2):
    var bend=sin(i*.29+world_seed%40)*42 if generation==2 else sin(i*.068+world_seed%40)*545+sin(i*.18+world_seed%19)*95
    river_points.append(Vector2(i*200-100,river_y+bend))
    var bridge_columns=[2,5,8,11,14,17,20] if generation>=4 else [2,7,12,17,21]
    if wide:bridge_columns=[1,4,7,10,13,16,19,22,25]
    if generation>=Topology.LARGE:bridge_columns=large_bridge_columns
    if i%4==2 and i<chunk_count*4 and (generation==2 or i/4 in bridge_columns):bridge_segments.append(i)
 if generation>=3:spawn=Vector2(spawn.x,world_size()-360)
 if wide:spawn+=Vector2(province_offset*CHUNK,0)
 terrain_noise.seed=world_seed;terrain_noise.frequency=.00065
 regions=[Vector2(3000,3500),Vector2(9200,3000),Vector2(3500,7900),Vector2(9500,8200)]
 for i in range(regions.size()):regions[i]+=Vector2(rng.randf_range(-500,500),rng.randf_range(-500,500))
 if generation>=2:
  for i in range(regions.size()):regions[i]*=float(chunk_count)/COUNT
 hamlets.clear()
 if generation>=3:
  var places=RandomNumberGenerator.new();places.seed=world_seed*7121
  # Preserve sizeable quiet stretches; district roles do not require filling every new chunk.
  for i in range(28 if generation>=Topology.LARGE else 18):hamlets.append(Vector2(places.randf_range(1300,world_size()-1300),places.randf_range(1100,world_size()-1100)))
 # Gen10 plans roles and neighbors from bare terrain before construction.
 var planner=DistrictPlanner.new() if generation>=9 and not pilot else null
 var district_candidates:Array=[]
 if planner!=null and generation>=Topology.LARGE:
  district_blueprints=Atlas.assign(world_seed,owners,Atlas.wet_zones(self))
  district_candidates=planner.draft(self)
 for y in range(chunk_count):
  if generation_cancelled():return
  for x in range(chunk_count):
   var cell=Vector2i(x,y)
   chunks[cell]=generate_chunk(cell,region_at(Vector2(cell)*CHUNK+Vector2(400,400)))
 if generation_cancelled():return
 if generation==Topology.FIXED:print("WORLD30_BAKE terrain ready")
 var tavern_cell=Vector2i(int(spawn.x/CHUNK),int(spawn.y/CHUNK)-(0 if generation>=3 else 1))
 force_building(tavern_cell,"tavern")
 tavern={"cell":tavern_cell,"position":Vector2(tavern_cell)*CHUNK+Vector2(600,285),"outside":Vector2(tavern_cell)*CHUNK+Vector2(400,460)}
 var tc=Vector2i(rng.randi_range(4,11),rng.randi_range(3,10))
 if generation>=2:tc+=Vector2i(rng.randi_range(0,6),rng.randi_range(0,7))
 if generation>=Topology.LARGE:
  tc=topology.core.position+Vector2i((Vector2(tc)/27.0*float(topology.core.size.x)).floor())
  var rim:Rect2i=topology.core.grow(-2)
  for retry in range(32):
   if rim.has_point(tc) and dry_story_cell(tc):break
   tc=Vector2i(rng.randi_range(rim.position.x,rim.end.x-1),rng.randi_range(rim.position.y,rim.end.y-1))
  if not dry_story_cell(tc):tc=topology.core.end-Vector2i.ONE*2
 elif wide:
  tc+=Vector2i(2,2)
  while not dry_story_cell(tc):tc=Vector2i(rng.randi_range(6,19),rng.randi_range(5,20))
 elif generation>=3:
  tc=tc.clamp(Vector2i(4,3),Vector2i(chunk_count-2,chunk_count-2))
  while not dry_story_cell(tc):tc=Vector2i(rng.randi_range(4,mini(17,chunk_count-2)),rng.randi_range(3,mini(18,chunk_count-2)))
 var inside=rng.randf()<.55
 if inside:force_building(tc,"tavern" if rng.randf()<.4 else "house")
 trump={"cell":tc,"position":Vector2(tc)*CHUNK+(Vector2(600,285) if inside else Vector2(400,460)),"inside":inside,"outside":Vector2(tc)*CHUNK+Vector2(400,460),"biome":chunks[tc].biome}
 var start_cell=Vector2i(spawn/CHUNK)
 for offset in [Vector2(-190,180),Vector2(210,180),Vector2(-190,-170)]:
  chunks[start_cell].props.append({"position":spawn+offset,"type":"logs" if offset.y<0 else "tree","scale":1.1})
 investigation.generate(self)
 if generation_cancelled():return
 preload("res://scripts/strategy/geography.gd").reserve_bases(self)
 if pilot is String and pilot=="spacex":preload("res://scripts/world/district_spacex_preview.gd").apply(self)
 elif pilot is String and pilot in ["beaver","neutral","outcast"]:preload("res://scripts/world/district_frontier_preview.gd").apply(self,pilot)
 elif pilot is bool and pilot:preload("res://scripts/world/district_preview.gd").apply(self)
 if generation_cancelled():return
 civilians.prepare(self,generation<7)
 if planner!=null and generation<Topology.LARGE:
  # Preserve older generated coordinates and assignments.
  district_candidates=planner.draft(self)
  district_blueprints=Atlas.assign(world_seed,owners,Atlas.wet_zones(self))
 if generation_cancelled():return
 if generation>=3:
  if generation==Topology.FIXED:print("WORLD30_BAKE road survey")
  country.build(self)
  if generation_cancelled():return
  if generation>=7:
   preload("res://scripts/world/campaign_districts.gd").populate(self)
   if generation>=8:country.grow_neighborhood_network(self)
   country.sculpt_campaign_streets(self)
   if planner!=null:
    district_plans=planner.install(self,district_candidates)
    var role_streets:Dictionary=country.add_profile_streets(self,district_blueprints,district_plans)
    district_plans=planner.extend_atlas(self,district_blueprints,district_plans,role_streets)
   if generation==Topology.FIXED:print("WORLD30_BAKE district art")
   preload("res://scripts/world/province_art.gd").assign(self)
   if generation_cancelled():return
   if generation==Topology.FIXED:print("WORLD30_BAKE residents and case")
   civilians.setup(self);civilians.bootstrap()
  if generation_cancelled():return
  for cell in chunks:
   if generation_cancelled():return
   var roads=country.nearby_segments(cell)
   if roads.is_empty():continue
   filter_props(chunks[cell],func(p):return not country.blocks_prop(p.position,roads))
  filter_props(chunks[start_cell],func(p):return p.position.distance_to(spawn)>135.0)
  if generation>=4 and generation<7:preload("res://scripts/world/district_landscape.gd").place(self)
 preload("res://scripts/strategy/geography.gd").clear_base_access(self)
 civilians.clear_service_approaches(self)
 # Reserve existing transit structures first, then add safe, purely seeded
 # civic parcels without changing old building array indexes or scheduled homes.
 civic_sites={}
 if generation>=6:
  var transit_seed_network:=preload("res://scripts/transit/network.gd").new()
  if generation==Topology.FIXED:print("WORLD30_BAKE transit survey")
  transit_seed_network.setup(self)
  if generation_cancelled():return
  if generation==Topology.FIXED and transit_seed_network.has_method("dump_static"):
   baked_transit=transit_seed_network.call("dump_static")
  civic_sites=preload("res://scripts/world/civic_buildings.gd").new().populate(self,transit_seed_network)
  if generation_cancelled():return
  if generation>=9 and not pilot:district_centre=preload("res://scripts/world/district_centre.gd").apply(self,transit_seed_network)
  if generation>=9:
   var dressing=preload("res://scripts/world/quarter_dressing.gd")
   for plan:Dictionary in district_plans.values():
    var dressed_cells:Dictionary={plan.cell:true}
    for parcel:Dictionary in plan.get("parcels",[]):
     if parcel.get("cell") is Vector2i:dressed_cells[parcel.cell]=true
    for cell:Vector2i in dressed_cells:
     if chunks.has(cell):dressing.install(self,cell,plan.role,transit_seed_network.stops)
 generation_cancel=Callable()
func cell_seed(cell:Vector2i,epoch=0)->int:return absi(world_seed*48271+cell.x*73856093+cell.y*19349663+epoch*83492791)
func generate_chunk(cell:Vector2i,biome:String)->Dictionary:
 var rng=RandomNumberGenerator.new();rng.seed=cell_seed(cell)
 var data={"cell":cell,"biome":biome,"buildings":[],"props":[],"enemy_spawns":[]}
 var base=Vector2(cell)*CHUNK
 var amount=rng.randi_range(2,3) if biome in ["town","suburb"] else (1 if rng.randf()<(0.13 if generation>=3 else .3) else 0)
 var corners=[Vector2(35,35),Vector2(500,35),Vector2(35,520),Vector2(500,520)]
 var faction=owner_at(cell) if generation>=4 else "neutral"
 var park=faction=="redneck" and posmod(cell_seed(cell,6),5)==0
 if faction=="redneck" and not park:
  amount=maxi(amount,2 if biome in ["town","suburb"] or posmod(cell_seed(cell,61),3)==0 else 1)
 if park:amount=0
 if faction=="spacex" and biome in ["town","suburb"]:amount=maxi(2,amount)
 if faction=="beaver" and biome=="forest":amount=mini(amount,1)
 var reserve_hq:bool=topology.is_hq(cell) if generation>=Topology.LARGE else posmod(cell.x-province_offset,3)==1 and posmod(cell.y-province_offset,3)==1
 for i in range(amount):
  if reserve_hq and i>=2:continue
  var type=(["house","workshop","barn"] if biome=="town" else ["house","shop","tavern"] if biome=="suburb" else ["cabin","barn"])[rng.randi_range(0,2) if biome in ["town","suburb"] else rng.randi_range(0,1)]
  if faction=="redneck" and type in ["barn","cabin"]:type="house"
  var b=building(base+corners[i],type,rng.randi())
  if faction in ["redneck","spacex"]:b.form="rectangle"
  b.rect.size.x=minf(b.rect.size.x,240);b.rect.size.y=minf(b.rect.size.y,280 if i<2 else 240);b.cells=Layouts.make(b.rect.size,b.form)
  if generation<3 or not flooded(b.rect):data.buildings.append(b)
 if biome=="suburb" and rng.randf()<.25:
  var estate=building(base+Vector2(500,35),"mansion",rng.randi())
  estate.rect.size=Vector2(240,280);estate.form="wings";estate.cells=Layouts.make(estate.rect.size,estate.form)
  if generation<3 or not flooded(estate.rect):data.buildings=[estate]
 var roads=road_spurs(cell) if generation==2 else []
 var density=150 if biome=="forest" else 65 if biome=="field" else 36
 if faction=="beaver":density=maxi(density,72)
 elif faction=="redneck":density=mini(density,46)
 elif faction=="spacex":density=mini(density,34)
 for i in range(density):
  var p=base+Vector2(rng.randf_range(12,788),rng.randf_range(12,788))
  if generation<3 and (absf(p.x-base.x-400)<100 or absf(p.y-base.y-440)<100):continue
  if generation==2 and near_road(p,roads):continue
  if generation==1 and cell.y>=14 and p.y>11810:continue
  if biome=="field":
   p=base+Vector2(round((p.x-base.x)/65)*65,round((p.y-base.y)/60)*60)
   if generation<3 and (absf(p.x-base.x-400)<100 or absf(p.y-base.y-440)<100):continue
  if generation==2 and near_road(p,roads):continue
  if generation>=3 and flooded(Rect2(p-Vector2.ONE*21,Vector2.ONE*42)):continue
  var clear=true
  for b in data.buildings:
   var door=b.rect.position+Layouts.door(b)
   if b.rect.grow(60).has_point(p) or Rect2(door-Vector2(90,25),Vector2(180,225)).has_point(p):clear=false
  if not clear:continue
  var types=["tree_v3_"+str(rng.randi_range(0,7)),"tree_v3_"+str(rng.randi_range(0,7)),"tree_v3_"+str(rng.randi_range(0,7)),"tree_v3_"+str(rng.randi_range(0,7)),"bush","bush","stump","rock","timber","fallen_tree","roots","undergrowth"] if biome=="forest" else ["wheat","wheat","corn","hay","tractor","cart","fence","garden"] if biome=="field" else ["timber","cart","fence","well","flowers","bush","workbench","sawmill_machine"] if biome=="town" else ["fence","well","flowers","bush","garden","cart"]
  if faction=="redneck":types=["flowers","bush","garden","tree_v3_2","tree_v3_3","fence"]
  elif faction=="spacex":types=["workbench","rock","garden","well","timber","flowers"]
  elif faction=="beaver" and biome!="forest":types=["undergrowth","undergrowth","bush","tree_v3_0","tree_v3_5","roots","fallen_tree","rock"]
  var type=types[rng.randi_range(0,types.size()-1)]
  data.props.append({"position":p,"type":type,"scale":rng.randf_range(.75,1.3),"angle":rng.randf_range(-.2,.2)})
 if generation>=Topology.EXPERIMENT:
  data["ambient_points"]=PackedVector2Array()
  pack_props(data,data.props)
 for i in range(12):
  var p=base+Vector2(400+sin(i*2.4)*48,75+i*55)
  data.enemy_spawns.append(p)
 return data
# Production fixed worlds resolve cold geometry from the indexed archive.
const NorthCoast=preload("res://scripts/world/north_coast.gd")
var north_coast_enabled:=false
var north_coast_links:Dictionary={}
func north_row()->int:return NorthCoast.MIN_ROW if north_coast_enabled else 0
func world_cells()->Rect2i:
 return Rect2i(0,north_row(),chunk_count,chunk_count-north_row())

func chunk_at(cell:Vector2i)->Dictionary:
 if not world_cells().has_point(cell):return {}
 if cell.y<0:return NorthCoast.page(cell)
 if world_pack!=null:
  var parcel:Dictionary=world_pack.page(self,cell)
  if north_coast_enabled and cell.y<20 and parcel.has("props"):
   var choices:Array=country.nearby_segments(cell).filter(func(e):return e.get("north_access",false))
   if not choices.is_empty():
    parcel=parcel.duplicate()
    parcel.props=parcel.props.filter(func(p):return not country.blocks_prop(p.position,choices))
  return parcel
 return streaming_chunk(chunks[cell])

func region_at(pos:Vector2)->String:
 if generation>=3:
  var near=INF
  for place in hamlets:near=minf(near,place.distance_squared_to(pos))
  if near<680.0*680.0:return "town"
  if near<1200.0*1200.0:return "suburb"
  return "field" if terrain_noise.get_noise_2d(pos.x*.65,pos.y*.65)>.01 else "forest"
 if pos.y>world_size()-2400 or pos.x<1000 or pos.x>world_size()-1000:return "forest"
 var warped=pos+Vector2(terrain_noise.get_noise_2d(pos.x,pos.y),terrain_noise.get_noise_2d(pos.x+30000,pos.y))*850
 var best=INF;var index=0
 for i in range(regions.size()):
  var dist=warped.distance_squared_to(regions[i])
  if dist<best:best=dist;index=i
 return ["forest","field","town","suburb"][index]
func ground_color(pos:Vector2)->Color:
 var colors=[Color("35503e"),Color("77744c"),Color("56574a"),Color("476354")]
 var weights=[];var total=0.0
 for point in regions:
  var w=1.0/pow(maxf(300,pos.distance_to(point)),5)
  weights.append(w);total+=w
 var result=Color(0,0,0,1)
 for i in range(4):result+=colors[i]*(weights[i]/total)
 if pos.y>world_size()-2800:result=result.lerp(colors[0],clampf((pos.y-world_size()+2800)/900,0,1))
 var n=terrain_noise.get_noise_2d(pos.x*3,pos.y*3)*.12
 result=result.lightened(n) if n>0 else result.darkened(-n)
 result.a=1
 return result
func building(pos:Vector2,type:String,seed_value:int)->Dictionary:
 var rng=RandomNumberGenerator.new();rng.seed=seed_value
 var size=Vector2(rng.randi_range(6,8)*40,rng.randi_range(6,8)*40)
 var form=["rectangle","L","T","U","wings"][rng.randi_range(0,4)]
 return {"rect":Rect2(pos,size),"type":type,"seed":seed_value,"form":form,"cells":Layouts.make(size,form),"roof":rng.randi_range(0,3)}
func force_building(cell:Vector2i,type:String):
 var data=chunks[cell]
 var base=Vector2(cell)*CHUNK
 var b=building(base+Vector2(480,100),type,cell_seed(cell,99))
 b.rect.size=Vector2(240,290);b.form="rectangle";b.cells=[]
 # Legacy quest interiors keep their proven exact doorway and boarding offsets.
 data.buildings=[b]
 for i in range(data.props.size()-1,-1,-1):
  if data.buildings[0].rect.grow(75).has_point(data.props[i].position):data.props.remove_at(i)
func biome_at(pos:Vector2)->String:
 var cell=Vector2i(clampi(int(pos.x/CHUNK),0,chunk_count-1),clampi(int(pos.y/CHUNK),0,chunk_count-1))
 return chunks[cell].biome
func signature()->String:
 var result=str(world_seed)+str(spawn)+str(trump)
 for cell in chunks:result+=str(chunks[cell])
 return result.sha256_text()

func world_size()->int:
 return chunk_count*CHUNK

func frontier_sites()->Array[Vector2]:
 var sites:Array[Vector2]=[]
 var near=province_offset if province_offset>0 else province_count*province_cells
 var far=province_offset+province_count*province_cells
 var bottom=(far+chunk_count)*.5*CHUNK
 var depth=near*.5*CHUNK
 for column in range(province_count):
  var center=(province_offset+column*province_cells+province_cells*.5)*CHUNK
  if province_offset>0:
   sites.append(Vector2(center,depth))
   sites.append(Vector2(depth,center))
  sites.append(Vector2(center,bottom))
  sites.append(Vector2(bottom,center))
 return sites

func province(cell:Vector2i)->String:
 return topology.province(cell)

func build_owners():
 owners.clear()
 var rng=RandomNumberGenerator.new()
 rng.seed=world_seed*8179
 var factions=["redneck","spacex","beaver"]
 if generation>=2:
  for i in range(2,0,-1):
   var j=rng.randi_range(0,i)
   var swap=factions[i];factions[i]=factions[j];factions[j]=swap
 var rotation=rng.randi_range(0,3) if generation>=2 else 0
 var cut_x=rng.randi_range(2,4) if generation>=2 else 2
 var cut_y=rng.randi_range(3,mini(5,province_count-1)) if generation>=2 else 3
 for y in range(province_count):
  for x in range(province_count):
   var q=Vector2i(x,y)
   for turn in range(rotation):q=Vector2i(province_count-1-q.y,q.x)
   var owner=2 if q.y>=cut_y else 0 if q.x<cut_x else 1
   owners["zone-%d-%d"%[x,y]]=factions[owner]

func owner_at(cell:Vector2i)->String:
 return owners.get(province(cell),"neutral")

func road_curve(a:Vector2i,b:Vector2i)->PackedVector2Array:
 var start=Vector2(a)*CHUNK+Vector2(400,440)
 var finish=Vector2(b)*CHUNK+Vector2(400,440)
 if generation==1:return PackedVector2Array([start,finish])
 var middle=(start+finish)*.5
 if a.x==b.x:middle.y=floorf(middle.y/CHUNK)*CHUNK
 var first=a if a.x<b.x or a.y<b.y else b
 var variation=14.0+posmod(cell_seed(first,1 if a.x==b.x else 2)/193,31)
 var bend=(finish-start).normalized().orthogonal()*variation
 return PackedVector2Array([start,start.lerp(middle,.55)+bend,middle,middle.lerp(finish,.45)-bend,finish])

func road_spurs(cell:Vector2i)->Array:
 var result=[]
 for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
  var path=road_curve(cell,cell+offset)
  result.append(PackedVector2Array([path[0],path[1],path[2]]))
 return result

func near_road(pos:Vector2,roads:Array)->bool:
 for path in roads:
  for i in range(path.size()-1):
   if Geometry2D.get_closest_point_to_segment(pos,path[i],path[i+1]).distance_squared_to(pos)<110.0*110.0:return true
 return false

func land_tint(pos:Vector2)->Color:
 var timber=Color("749078");var pasture=Color("b4ae74")
 var boundary=smoothstep(-.14,.14,terrain_noise.get_noise_2d(pos.x*.65,pos.y*.65))
 var color=timber.lerp(pasture,boundary)
 var distance=INF
 for place in hamlets:distance=minf(distance,place.distance_squared_to(pos))
 return color.lerp(Color("b3a390"),1.0-smoothstep(360.0*360.0,1050.0*1050.0,distance))

func flooded(rect:Rect2)->bool:
 if river_points.size()<2:return false
 var bounds=rect.grow(18.0)
 var first=clampi(floori((bounds.position.x+100.0)/200.0),0,river_points.size()-2)
 var last=clampi(floori((bounds.end.x+100.0)/200.0),0,river_points.size()-2)
 for i in range(first,last+1):
  var a=river_points[i];var b=river_points[i+1]
  if bounds.position.y<maxf(a.y,b.y)+95 and bounds.end.y>minf(a.y,b.y)-95:return true
 return false

func dry_story_cell(cell:Vector2i)->bool:
 return not flooded(Rect2(Vector2(cell)*800+Vector2(360,80),Vector2(390,420)))
