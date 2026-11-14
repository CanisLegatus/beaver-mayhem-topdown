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
 var car=danger[0]
 if not choices.has(id):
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
  if r.game.level.blocked(target,18):
   var alternative=pos-(target-pos).normalized()*shoulder*2
   if not r.game.level.blocked(alternative,18):target=alternative
   else:target=pos;blocked=true
  choices[id]={"target":target,"time":r.state.time,"clear":0.0,"since":r.state.time,"blocked":blocked}
 var choice=choices[id];choice.time=r.state.time;choice.clear=0.0
 if pos.distance_to(choice.target)<9:
  if choice.blocked and r.state.time-choice.since>1.2:return desired
  return Vector2.ZERO
 return (choice.target-pos).normalized()*maxf(85,desired.length())
func speed_scale(id,pos,direction,size,speed)->float:
 var result=1.0
 for p in nearby(walkers,pos):
  var delta=p.position-pos;var along=delta.dot(direction);var across=absf(delta.cross(direction))
  if along>-size.y*.45 and along<size.y*.5+speed*.9 and across<size.x*.5+24:
   result=minf(result,clampf((along-size.y*.5-30)/maxf(40,speed*.75),0,1))
 return result
