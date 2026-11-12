extends RefCounted
const SIZE=12800
const CHUNK=800
const COUNT=16
const BIOMES={
 "forest":{"color":Color("263d34"),"population":["lumberjack","lumberjack","engineer"],"count":2},
 "field":{"color":Color("525339"),"population":["lumberjack","engineer"],"count":3},
 "town":{"color":Color("444a43"),"population":["lumberjack","lumberjack","lumberjack","engineer"],"count":4},
 "suburb":{"color":Color("384e48"),"population":["engineer","lumberjack","musk"],"count":3},
 "junkyard":{"color":Color("51453b"),"population":["engineer","lumberjack"],"count":4},
 "camp":{"color":Color("3f5654"),"population":["engineer","engineer","lumberjack"],"count":4},
 "spacex":{"color":Color("374650"),"population":["engineer","musk"],"count":4}}
var world_seed=1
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
 var noise=FastNoiseLite.new();noise.seed=world_seed;noise.frequency=.26
 for y in range(COUNT):
  for x in range(COUNT):
   var cell=Vector2i(x,y)
   var biome="forest"
   if x>=2 and x<14 and y>=2 and y<13:
    var n=noise.get_noise_2d(x,y)
    biome="field" if n<-.12 else "town" if n>.17 else "suburb" if n>.015 else "forest"
   chunks[cell]=generate_chunk(cell,biome)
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
func cell_seed(cell:Vector2i,epoch=0)->int:return absi(world_seed*48271+cell.x*73856093+cell.y*19349663+epoch*83492791)
func generate_chunk(cell:Vector2i,biome:String)->Dictionary:
 var rng=RandomNumberGenerator.new();rng.seed=cell_seed(cell)
 var data={"cell":cell,"biome":biome,"buildings":[],"props":[],"enemy_spawns":[]}
 var base=Vector2(cell)*CHUNK
 var amount=rng.randi_range(1,2) if biome in ["town","suburb"] else (1 if rng.randf()<.14 else 0)
 for i in range(amount):
  var type=["house","cabin","shop","barn","tavern"][rng.randi_range(0,4)]
  data.buildings.append(building(base+Vector2(80 if i==0 else 480,80),type,rng.randi()))
 var density=30 if biome=="forest" else 7 if biome=="field" else 11
 for i in range(density):
  var p=base+Vector2(rng.randf_range(40,760),rng.randf_range(35,755))
  if absf(p.x-base.x-400)<75 or absf(p.y-base.y-440)<85:continue
  if cell.y>=14 and p.y>11810:continue
  var clear=true
  for b in data.buildings:
   if b.rect.grow(55).has_point(p):clear=false
  if not clear:continue
  data.props.append({"position":p,"type":"tree" if rng.randf()<(.86 if biome=="forest" else .38) else "logs" if rng.randf()<.5 else "crate","scale":rng.randf_range(.8,1.2)})
 for i in range(6):data.enemy_spawns.append(base+Vector2([400,340,460][i%3],130+i*85))
 return data
func building(pos:Vector2,type:String,seed_value:int)->Dictionary:
 return {"rect":Rect2(pos,Vector2(240,290)),"type":type,"seed":seed_value}
func force_building(cell:Vector2i,type:String):
 var data=chunks[cell]
 var base=Vector2(cell)*CHUNK
 data.buildings=[building(base+Vector2(480,100),type,cell_seed(cell,99))]
 for i in range(data.props.size()-1,-1,-1):
  if data.buildings[0].rect.grow(75).has_point(data.props[i].position):data.props.remove_at(i)
func biome_at(pos:Vector2)->String:
 var cell=Vector2i(clampi(int(pos.x/CHUNK),0,15),clampi(int(pos.y/CHUNK),0,15))
 return chunks[cell].biome
func signature()->String:
 var result=str(world_seed)+str(spawn)+str(trump)
 for cell in chunks:result+=str(chunks[cell])
 return result.sha256_text()
