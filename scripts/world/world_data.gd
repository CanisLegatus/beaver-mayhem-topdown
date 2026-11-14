extends RefCounted
const Layouts=preload("res://scripts/world/layouts.gd")
const SIZE=12800
const CHUNK=800
const COUNT=16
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
var bases={}
var chunks={}
var spawn=Vector2.ZERO
var trump={}
var tavern={}
var river_points=PackedVector2Array()
func generate(value:int):
 world_seed=value;chunks.clear();river_points.clear()
 var rng=RandomNumberGenerator.new();rng.seed=world_seed
 spawn=Vector2(1600+rng.randi_range(0,2)*800+400,11620)
 for i in range(65):river_points.append(Vector2(i*200,12000+sin(i*.38+world_seed%40)*65))
 terrain_noise.seed=world_seed;terrain_noise.frequency=.00065
 regions=[Vector2(3000,3500),Vector2(9200,3000),Vector2(3500,7900),Vector2(9500,8200)]
 for i in range(regions.size()):regions[i]+=Vector2(rng.randf_range(-500,500),rng.randf_range(-500,500))
 for y in range(COUNT):
  for x in range(COUNT):
   var cell=Vector2i(x,y)
   chunks[cell]=generate_chunk(cell,region_at(Vector2(cell)*CHUNK+Vector2(400,400)))
 var tavern_cell=Vector2i(int(spawn.x/CHUNK),13)
 force_building(tavern_cell,"tavern")
 tavern={"cell":tavern_cell,"position":Vector2(tavern_cell)*CHUNK+Vector2(600,285),"outside":Vector2(tavern_cell)*CHUNK+Vector2(400,460)}
 var tc=Vector2i(rng.randi_range(4,11),rng.randi_range(3,10))
 var inside=rng.randf()<.55
 if inside:force_building(tc,"tavern" if rng.randf()<.4 else "house")
 trump={"cell":tc,"position":Vector2(tc)*CHUNK+(Vector2(600,285) if inside else Vector2(400,460)),"inside":inside,"outside":Vector2(tc)*CHUNK+Vector2(400,460),"biome":chunks[tc].biome}
 var start_cell=Vector2i(spawn/CHUNK)
 for offset in [Vector2(-190,180),Vector2(210,180),Vector2(-190,-170)]:
  chunks[start_cell].props.append({"position":spawn+offset,"type":"logs" if offset.y<0 else "tree","scale":1.1})
 investigation.generate(self)
 preload("res://scripts/strategy/geography.gd").reserve_bases(self)
 civilians.prepare(self)
func cell_seed(cell:Vector2i,epoch=0)->int:return absi(world_seed*48271+cell.x*73856093+cell.y*19349663+epoch*83492791)
func generate_chunk(cell:Vector2i,biome:String)->Dictionary:
 var rng=RandomNumberGenerator.new();rng.seed=cell_seed(cell)
 var data={"cell":cell,"biome":biome,"buildings":[],"props":[],"enemy_spawns":[]}
 var base=Vector2(cell)*CHUNK
 var amount=rng.randi_range(2,3) if biome in ["town","suburb"] else (1 if rng.randf()<.3 else 0)
 var corners=[Vector2(35,35),Vector2(500,35),Vector2(35,520),Vector2(500,520)]
 for i in range(amount):
  if cell.x%3==1 and cell.y%3==1 and i>=2:continue
  var type=(["house","workshop","barn"] if biome=="town" else ["house","shop","tavern"] if biome=="suburb" else ["cabin","barn"])[rng.randi_range(0,2) if biome in ["town","suburb"] else rng.randi_range(0,1)]
  var b=building(base+corners[i],type,rng.randi())
  b.rect.size.x=minf(b.rect.size.x,240);b.rect.size.y=minf(b.rect.size.y,280 if i<2 else 240);b.cells=Layouts.make(b.rect.size,b.form)
  data.buildings.append(b)
 if biome=="suburb" and rng.randf()<.25:
  var estate=building(base+Vector2(500,35),"mansion",rng.randi())
  estate.rect.size=Vector2(240,280);estate.form="wings";estate.cells=Layouts.make(estate.rect.size,estate.form)
  data.buildings=[estate]
 var density=150 if biome=="forest" else 65 if biome=="field" else 36
 for i in range(density):
  var p=base+Vector2(rng.randf_range(12,788),rng.randf_range(12,788))
  if absf(p.x-base.x-400)<100 or absf(p.y-base.y-440)<100:continue
  if cell.y>=14 and p.y>11810:continue
  if biome=="field":
   p=base+Vector2(round((p.x-base.x)/65)*65,round((p.y-base.y)/60)*60)
   if absf(p.x-base.x-400)<100 or absf(p.y-base.y-440)<100:continue
  var clear=true
  for b in data.buildings:
   var door=b.rect.position+Layouts.door(b)
   if b.rect.grow(60).has_point(p) or Rect2(door-Vector2(90,25),Vector2(180,225)).has_point(p):clear=false
  if not clear:continue
  var types=["tree_v3_"+str(rng.randi_range(0,7)),"tree_v3_"+str(rng.randi_range(0,7)),"tree_v3_"+str(rng.randi_range(0,7)),"tree_v3_"+str(rng.randi_range(0,7)),"bush","bush","stump","rock","timber","fallen_tree","roots","undergrowth"] if biome=="forest" else ["wheat","wheat","corn","hay","tractor","cart","fence","garden"] if biome=="field" else ["timber","cart","fence","well","flowers","bush","workbench","sawmill_machine"] if biome=="town" else ["fence","well","flowers","bush","garden","cart"]
  var type=types[rng.randi_range(0,types.size()-1)]
  data.props.append({"position":p,"type":type,"scale":rng.randf_range(.75,1.3),"angle":rng.randf_range(-.2,.2)})
 for i in range(12):
  var p=base+Vector2(400+sin(i*2.4)*48,75+i*55)
  data.enemy_spawns.append(p)
 return data
func region_at(pos:Vector2)->String:
 if pos.y>10400 or pos.x<1000 or pos.x>11800:return "forest"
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
 if pos.y>10000:result=result.lerp(colors[0],clampf((pos.y-10000)/900,0,1))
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
 var cell=Vector2i(clampi(int(pos.x/CHUNK),0,15),clampi(int(pos.y/CHUNK),0,15))
 return chunks[cell].biome
func signature()->String:
 var result=str(world_seed)+str(spawn)+str(trump)
 for cell in chunks:result+=str(chunks[cell])
 return result.sha256_text()
