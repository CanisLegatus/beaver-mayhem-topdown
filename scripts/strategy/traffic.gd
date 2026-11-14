extends RefCounted
# Local spatial snapshots at 7Hz; decisions latch to one side until the lane clears.
const CELL=256.0
var runtime
var cars={}
var walkers={}
var choices={}
var clock=0.0
func setup(r):runtime=weakref(r)
func bucket(pos)->Vector2i:return Vector2i((pos/CELL).floor())
func insert(grid,pos,value):
 var cell=bucket(pos)
 if not grid.has(cell):grid[cell]=[]
 grid[cell].append(value)
func nearby(grid,pos)->Array:
 var result=[];var cell=bucket(pos)
 for y in range(-2,3):
  for x in range(-2,3):result.append_array(grid.get(cell+Vector2i(x,y),[]))
 return result
func rebuild():
 cars.clear();walkers.clear()
 var r=runtime.get_ref();var g=r.game
 for v in r.state.fleet.vehicles.values():
  if not v.physical and v.status!="Leased":continue
  if v.status not in ["Traveling","Returning","Leased"]:continue
  var node=r.vehicle_nodes.get(v.id);var forward=Vector2.UP.rotated(v.heading)
  var speed=r.state.fleet.model(v).speed
  if is_instance_valid(node):
   if node.velocity.length()>1:forward=node.velocity.normalized()
  insert(cars,v.position,{"id":v.id,"position":v.position,"direction":forward,"speed":speed,"size":r.state.fleet.model(v).size})
 if is_instance_valid(g.keeper):
  insert(walkers,g.keeper.position,{"position":g.keeper.position,"id":g.keeper.case_id,"velocity":g.keeper.walk_direction*50})
 for a in [g.player]+g.combatants:
  if is_instance_valid(a) and not a.dead:insert(walkers,a.position,{"position":a.position,"id":str(a.get_instance_id()),"velocity":a.velocity})
 for chunk in g.level.loaded.values():
  for npc in chunk.npcs:
   if is_instance_valid(npc) and not npc.is_queued_for_deletion():insert(walkers,npc.position,{"position":npc.position,"id":npc.case_id,"velocity":npc.walk_direction*50})
 for id in choices.keys():
  if r.state.time-choices[id].time>10:choices.erase(id)
func pedestrian(id,pos,desired,dt)->Vector2:
 var r=runtime.get_ref();var danger=[]
 for car in nearby(cars,pos):
  var delta=pos-car.position;var along=delta.dot(car.direction);var across=absf(delta.cross(car.direction))
  var future=pos+desired*minf(1.6,maxf(0,along/car.speed))
  var crossing=absf((future-car.position).cross(car.direction))<car.size.x*.5+30
  if along>-car.size.y*.6-25 and along<car.speed*1.6+car.size.y*.5 and (across<car.size.x*.5+40 or crossing):danger.append(car)
 if danger.is_empty():
  if choices.has(id):
   choices[id].clear+=dt
   if choices[id].clear<.6:return Vector2.ZERO
   choices.erase(id)
  return desired
 danger.sort_custom(func(a,b):return pos.distance_squared_to(a.position)/maxf(1,a.speed*a.speed)<pos.distance_squared_to(b.position)/maxf(1,b.speed*b.speed))
 var car=danger[0]
 if not choices.has(id) or (choices[id].get("blocked",false) and r.state.time-choices[id].since>.4):
  var side=car.direction.orthogonal();var target=pos;var blocked=false
  var shoulder=preload("res://scripts/strategy/war_balance.gd").ROAD_WIDTH*.5+30
  if absf(car.direction.x)>absf(car.direction.y):
   var center=floorf(car.position.y/800)*800+440
   if absf(car.position.y-center)>100:center=car.position.y
   target.y=center+(shoulder if pos.y>=center else -shoulder)
  else:
   var center=floorf(car.position.x/800)*800+400
   if absf(car.position.x-center)>100:center=car.position.x
   target.x=center+(shoulder if pos.x>=center else -shoulder)
  var candidates=[target]
  var normal=(target-pos).normalized()
  candidates.append(pos-normal*shoulder*2)
  for offset in [-100,100,-180,180]:candidates.append(target+car.direction*offset)
  var best=INF;var route=PackedVector2Array()
  for candidate in candidates:
   if r.game.level.blocked(candidate,18):continue
   var safe=true
   for approaching in danger:
    var delta=candidate-approaching.position
    if absf(delta.cross(approaching.direction))<approaching.size.x*.5+38 and delta.dot(approaching.direction)>-approaching.size.y*.5:safe=false;break
   if not safe:continue
   var points=PackedVector2Array([candidate]) if r.game.level.planner.clear_body(r.game.level,pos,candidate) else r.game.level.planner.path(r.game.level,pos,candidate)
   if points.is_empty():continue
   var length=0.0;var previous=pos
   for point in points:length+=previous.distance_to(point);previous=point
   if length<best:target=candidate;route=points;best=length
  blocked=route.is_empty()
  choices[id]={"target":target,"route":route,"index":0,"time":r.state.time,"clear":0.0,"since":r.state.time,"blocked":blocked}
 var choice=choices[id];choice.time=r.state.time;choice.clear=0.0
 if choice.blocked:return Vector2.ZERO
 while choice.index<choice.route.size() and pos.distance_to(choice.route[choice.index])<9:choice.index+=1
 if choice.index>=choice.route.size():return Vector2.ZERO
 var point=Vector2(choice.route[choice.index])
 var direction=(point-pos).normalized()
 if r.game.level.blocked(pos+direction*minf(25,pos.distance_to(point)),18):choice.blocked=true;return Vector2.ZERO
 return direction*minf(maxf(preload("res://scripts/strategy/war_balance.gd").CIVILIAN_ESCAPE_SPEED,desired.length()),pos.distance_to(point)/maxf(.001,dt))
func speed_scale(id,pos,direction,size,speed)->float:
 var result=1.0
 for p in nearby(walkers,pos):
  var delta=p.position-pos;var along=delta.dot(direction);var across=absf(delta.cross(direction))
  if along>-size.y*.45 and along<size.y*.5+speed*.9 and across<size.x*.5+24:
   result=minf(result,clampf((along-size.y*.5-30)/maxf(40,speed*.75),0,1))
 return result
