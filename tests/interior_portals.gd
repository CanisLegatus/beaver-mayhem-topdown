extends SceneTree
const World=preload("res://scripts/world/world_data.gd")
const Portals=preload("res://scripts/interiors/portals.gd")
const Geometry=preload("res://scripts/world/building_geometry.gd")
var checks:=0
var failures:=0

class LevelStub extends RefCounted:
 var game:Node
 var barriers:Array[Rect2]=[]
 func blocked(point:Vector2,padding:=18.0)->bool:
  return barriers.any(func(r:Rect2):return r.grow(padding).has_point(point))

func _initialize()->void:
 call_deferred("_run")

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  if failures<12:printerr("FAIL portal: ",label)

func _run()->void:
 var seed_signatures:Dictionary={}
 for settings:Array in [[11,8],[42,8],[11,8],[42,7],[42,1]]:
  var model:=World.new()
  model.generate(settings[0],settings[1])
  var portals:=Portals.new()
  portals.setup(model)
  var signature:Dictionary={}
  var factions:Dictionary={}
  var kinds:Dictionary={}
  var normal_axes:Dictionary={}
  var unique_positions:Dictionary={}
  var count:int=model.bases.size()
  for cell:Vector2i in model.chunks:
   count+=model.chunks[cell].buildings.size()
  check(count==portals.by_id.size(),"all building records and HQs indexed once")
  for id:String in portals.by_id:
   var entry:=portals.at(id)
   if entry.is_empty():continue
   var key:=Vector2(entry.door)
   check(not unique_positions.has(key),"unique door threshold %s"%id)
   unique_positions[key]=id
   signature[id]=[entry.seed,key,entry.normal]
   factions[entry.faction]=true
   kinds[entry.kind]=true
   normal_axes[entry.normal]=true
   var level:=LevelStub.new()
   var physical:bool=entry.role!="hq"
   var expected_door:Vector2=entry.door
   if physical:
    var geometry:=Geometry.new()
    geometry.setup(entry.building)
    expected_door=geometry.position+geometry.door_position
    check(expected_door.is_equal_approx(entry.door),"actual rendered doorway = portal door %s"%id)
    for wall:Rect2 in geometry.walls:level.barriers.append(Rect2(wall.position+geometry.position,wall.size))
    for f:Dictionary in geometry.furniture:level.barriers.append(Rect2(f.rect.position+geometry.position,f.rect.size))
   else:
    check(entry.door.y==entry.rect.end.y and entry.approach==entry.building.entrance,"HQ opens at canonical exterior apron")
   check(portals.nearby(level,entry.approach).get("id","")==id,"standing at the apron targets that exact door")
   check(portals.nearby(level,expected_door-Vector2(entry.normal)*25).get("id","")!=id,"looking from inside does not create an exterior prompt")
  check(["beaver","neutral","redneck","spacex"].all(func(f):return factions.has(f)),"all campaign factions represented")
  check(["hq","shop","house","workshop","tavern"].all(func(k):return kinds.has(k)),"HQ and room/shop/service kinds represented")
  if settings[1]>=8:check(normal_axes.size()==4,"generated roofs' four entrance orientations")
  var name:="%d:%d"%settings
  if seed_signatures.has(name):
   check(seed_signatures[name]==signature,"same seed, generation and lot index retain IDs and doors")
  else:seed_signatures[name]=signature
  print("Portal buildings ",name,": ",portals.by_id.size()," · fac ",factions.keys()," · kinds ",kinds.keys())
 check(seed_signatures["11:8"]!=seed_signatures["42:8"],"different seeds produce different lots")
 var outcast:=World.new()
 outcast.generate(42,6,"outcast")
 var portals:=Portals.new()
 portals.setup(outcast)
 var sample:Dictionary={}
 for row:Dictionary in portals.by_id.values():
  if row.building.has("outcast_role"):sample=row;break
 check(not sample.is_empty() and sample.faction=="outcast","outcast pilot structures included")
 if not sample.is_empty():
  var level:=LevelStub.new()
  var apron:Vector2=sample.approach
  level.barriers=[Rect2(apron-Vector2.ONE*5.0,Vector2.ONE*10.0)]
  var moved:=portals.resolve(level,sample.id)
  check(not moved.is_empty() and not level.blocked(moved.approach,Portals.ACTOR_CLEARANCE) and moved.door==sample.door,"blocked apron chooses an offset without changing door ID or geometry")
  level.barriers=[Rect2(sample.door-Vector2.ONE*90,Vector2.ONE*180)]
  check(portals.resolve(level,sample.id).is_empty(),"fully obstructed entrance doesn't strand player")
 print("interior_portals %d checks, %d failures"%[checks,failures])
 quit(1 if failures>0 else 0)
