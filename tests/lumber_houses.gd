extends SceneTree
# Headless contract for the two opt-in pilot houses.
const Layouts=preload("res://scripts/world/layouts.gd")
const BuildingGeometry=preload("res://scripts/world/building_geometry.gd")
const ChunkGeometry=preload("res://scripts/world/chunk_geometry.gd")
const Building=preload("res://scripts/world/building.gd")
const Game=preload("res://scripts/game.gd")
const CASES=[["cottage",Vector2(200,160)],["farmhouse",Vector2(240,200)]]
var failures=0

func _initialize():run.call_deferred()

func check(ok:bool,label:String):
 if not ok:
  failures+=1
  push_error("FAIL "+label)
 else:print("PASS ",label)

func info_for(role:String,size:Vector2,origin:Vector2)->Dictionary:
 return {"rect":Rect2(origin,size),"form":"rectangle","cells":Layouts.make(size,"rectangle"),"district_role":role,"type":"house","seed":13311,"roof":0}

func run():
 var sample_positions=[Vector2(160,160),Vector2(480,160),Vector2(160,280),Vector2(480,240)]
 for spec in CASES:
  for pos in sample_positions:
   var info=info_for(spec[0],spec[1],pos)
   var chunk=ChunkGeometry.prepare({"cell":Vector2i.ZERO,"buildings":[info],"props":[]},42)
   var geometry=chunk.buildings[0]
   var tag="%s @ %s"%[spec[0],str(pos)]
   check(geometry.furniture.size()==4 and geometry.dividers.size()==(3 if spec[0]=="farmhouse" else 1),tag+" retains all props and dividers through automatic raster repair")
   check(geometry.resident_positions.size()>=4 and geometry.door_position==Layouts.door(info),tag+" keeps authored doorway and valid resident points")
   check(geometry.district_plan.rooms.size()==3 and geometry.district_plan.rooms.map(func(r):return r.surface).has("gray_tile")== (spec[0]=="farmhouse"),tag+" retains material zones")
   var nav=chunk.nav
   var first=Vector2i((pos+geometry.door_position+Vector2(0,20))/40)
   for room in geometry.district_plan.rooms:
    var access=false
    for cell in info.cells:
     var local=Vector2(cell)*40+Vector2.ONE*20
     if not room.rect.has_point(local):continue
     var node=Vector2i((pos+local)/40)
     if not nav.is_point_solid(node) and not nav.get_id_path(first,node).is_empty():access=true;break
    check(access,tag+" reaches "+room.surface+" zone from the street under normal raster pathfinding")
 var game=Game.new()
 root.add_child(game)
 game.sound.muted=true
 var houses=[]
 for i in range(CASES.size()):
  var spec=CASES[i]
  var origin=game.player.position+Vector2(i*330+220,-420)
  var info=info_for(spec[0],spec[1],origin)
  var house=Building.new()
  house.setup(game,info)
  game.world.add_child(house)
  houses.append(house)
  game.player.position=origin+Vector2(spec[1].x*.5,-25)
  house._process(1.0)
  check(house.roof_alpha>=.99,spec[0]+" roof stays intact while player is outdoors")
  game.player.position=origin+spec[1]*.5
  house._process(1.0)
  check(house.roof_alpha<=.01,spec[0]+" switches to interior only when entered")
  await process_frame
  await process_frame
 game.queue_free()
 await process_frame
 await process_frame
 print("LUMBER_HOUSE_TEST failures=",failures)
 quit(0 if failures==0 else 1)
