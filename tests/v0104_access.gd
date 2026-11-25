extends SceneTree

const Game=preload("res://scripts/game.gd")
const NPC=preload("res://scripts/systems/npc.gd")
const Data=preload("res://scripts/world/world_data.gd")
const Obstacles=preload("res://scripts/world/obstacles.gd")
const Geography=preload("res://scripts/strategy/geography.gd")
var game
var failures=0

func _initialize():run.call_deferred()

func check(ok:bool,label:String):
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1

func frames(count:int):
 for i in range(count):await physics_frame

func grass_clear(model,base)->bool:
 var areas=[]
 Geography.add_clearance(areas,base.foot_access,Geography.WALK_CLEARANCE)
 for access in base.vehicle_access:Geography.add_clearance(areas,access,Geography.YARD_CLEARANCE)
 for area in areas:
  if model.flooded(area):return false
  var first=Vector2i((area.position/800.0).floor())
  var last=Vector2i((area.end/800.0).floor())
  for y in range(first.y,last.y+1):
   for x in range(first.x,last.x+1):
    var data=model.chunks.get(Vector2i(x,y),{})
    for prop in data.get("props",[]):
     if Obstacles.solid_prop(prop.type) and area.intersects(Obstacles.prop_bounds(prop)):return false
 return true

func box_passes(route:PackedVector2Array,foot:bool)->bool:
 var query=PhysicsShapeQueryParameters2D.new()
 query.collision_mask=1
 var circle=CircleShape2D.new()
 circle.radius=18
 var truck=RectangleShape2D.new()
 truck.size=Vector2(68,176)
 query.shape=circle if foot else truck
 for index in range(1,route.size()):
  var start=route[index-1]
  var end=route[index]
  var steps=maxi(1,ceili(start.distance_to(end)/10.0))
  var heading=(end-start).angle()-PI*.5 if end!=start else 0.0
  for step in range(steps+1):
   query.transform=Transform2D(heading,start.lerp(end,float(step)/steps))
   var hit=game.get_world_2d().direct_space_state.intersect_shape(query,1)
   if not hit.is_empty():
    print("BLOCKED shape foot=",foot," at ",query.transform.origin," collider ",hit[0].collider.global_position)
    return false
 return true

func reverse_route(route:PackedVector2Array)->PackedVector2Array:
 var reverse=route.duplicate()
 reverse.reverse()
 return reverse

func run():
 var checked=0
 var valid=true
 for seed_value in [4,17,42,195]:
  var model=Data.new();model.generate(seed_value,6)
  for base in model.bases.values():
   checked+=1
   if not grass_clear(model,base):
    valid=false
    print("BLOCKED model seed=",seed_value," cell=",base.cell)
 check(valid and checked==196,"196 wide-world headquarters preserve walk and yard corridors")
 root.size=Vector2i(960,540);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.start_level(42,6);game.resume();game.sound.muted=true
 game.level.set_process(false);game.strategy.set_process(false);game.player.set_physics_process(false)
 var model=game.level.model
 for id in ["zone-0-0","zone-3-3","zone-6-6"]:
  var base=model.bases[id]
  game.player.position=base.entrance
  game.level.stream_at(base.entrance,true)
  game.strategy.update_structures()
  await frames(2)
  var bays=base.vehicle_access.all(func(route):return box_passes(route,false) and box_passes(reverse_route(route),false))
  check(box_passes(base.foot_access,true) and box_passes(reverse_route(base.foot_access),true) and bays,"real bidirectional collisions permit foot and largest truck routes at "+id)

 var vendors=[]
 var states=model.investigation.people
 for person in states.values():
  if person.get("service","")!="tavern":continue
  var tavern=model.civilians.buildings[person.workplace]
  if vendors.is_empty() or Vector2i(tavern.rect.position/800)==model.tavern.cell:vendors.append(person)
  if vendors.size()==2:break
 for person in vendors:await test_vendor(person)
 check(vendors.size()==2,"starter and provincial staff both exercised")
 game.queue_free()
 await process_frame
 quit(failures)

func test_vendor(person):
 var state=game.strategy.state
 var civ=game.level.model.civilians
 var tavern=civ.buildings[person.workplace]
 var outside:Vector2=civ.door(tavern)+Vector2(36,40)
 var work:Vector2=civ.work_point(person)
 game.player.position=outside+Vector2(10,55)
 game.level.stream_at(outside,true)
 await frames(2)
 var vendor=NPC.new();vendor.setup(game,"keeper",outside);game.world.add_child(vendor)
 vendor.configure_person(person);vendor.set_process(false)
 person.position=outside;person.cell=Vector2i(outside/800.0);person.physical=true
 state.time=100
 for index in range(380):
  vendor.street_routine(person,1.0/60)
  if vendor.position.distance_to(work)<12:break
  await physics_frame
 check(vendor.position.distance_to(work)<12,"staff physically enters and reaches service point "+person.id)
 state.time=400
 for index in range(420):
  vendor.street_routine(person,1.0/60)
  if vendor.position.y>=tavern.rect.end.y+18:break
  await physics_frame
 check(vendor.position.y>=tavern.rect.end.y+18,"staff physically exits through the door "+person.id+" y="+str(vendor.position.y))
 vendor.queue_free()
 await frames(2)
