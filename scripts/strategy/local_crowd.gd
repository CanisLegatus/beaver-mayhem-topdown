extends Node2D
## Disposable street extras. No case ID, route jobs, world snapshots or offline ticks.
const LIFE=preload("res://scripts/strategy/civilian_life.gd")
const Octants=preload("res://scripts/visual/octant_art.gd")
const Proportions=preload("res://scripts/visual/actor_proportions.gd")
const Profile=preload("res://scripts/strategy/civilian_crowd_profile.gd")
const LIMIT:=22
const RADIUS:=1430.0
const OUTSIDE:=1770.0
const TICK:=.45
const DUSK:=LIFE.CLOSE-12.0
const NIGHT:=LIFE.CLOSE+12.0
class Passer extends "res://scripts/systems/npc.gd":
 # Anonymous speakers never enter the persistent investigation roster.
 func dialogue()->String:
  if afraid:return "Слышь, поговорим, когда тут перестанут палить!"
  return ["У рынка сегодня скидка. На вчерашние ветки.","Я до остановки. Если автобус ушёл, пройдусь пешком.","У нас тут тихо, если не считать соседей.","Спросите в администрации. Мне там тоже ничего не сказали."][get_instance_id()%4]
 func _process(_dt:float)->void:
  pass
 func _draw()->void:
  draw_circle(Vector2(0,14),20,Color(0,0,0,.25))

var game
var state
var city
var rng:=RandomNumberGenerator.new()
var clock:=0.0
var people:Array[Dictionary]=[]
var spawns:=0
var owner_samples:Dictionary={}
var retires:=0

func setup(owner,strategy)->void:
 game=owner
 state=strategy
 city=game.level.model.civilians
 rng.seed=int(game.world_seed)*18541+9143

static func density(cell:Dictionary)->float:
 if cell.has("population_density"):
  return clampf(float(cell.population_density),0.0,2.0)
 if cell.get("buildings",[]).is_empty():return 0.0
 if cell.get("biome","") in ["town","suburb"]:return 1.0
 return .56

static func phase(time:float)->float:
 return fposmod(time+LIFE.OPEN,LIFE.DAY)

static func target_count(cell:Dictionary,time:float)->int:
 var slot:=phase(time)
 if slot<LIFE.OPEN or slot>=DUSK:return 0
 return mini(LIMIT,roundi(density(cell)*(6.0+7.0*Profile.intensity(time))))

static func patrol_window(id:String,time:float)->bool:
 var period:=floori(time/20.0)
 return posmod((id+":"+str(period)).hash(),9)==0

func _screen(center:Vector2)->Rect2:
 var half:Vector2=game.view_world_half()
 var screen:=Rect2(center-half,half*2.0)
 if is_instance_valid(game.camera):screen=screen.merge(Rect2(game.camera.get_screen_center_position()-half,half*2.0))
 return screen.grow(110)

func _process(dt:float)->void:
 if not is_instance_valid(game) or not game.simulating():return
 var p:Vector2=game.player.position
 var step:=clampf(dt,0.0,.10)
 clock-=step
 if clock<=0.0:
  clock=TICK
  maintain(p,_screen(p))
 var evening:=phase(state.time)>=DUSK or phase(state.time)<LIFE.OPEN
 # The only global budget is one new route per frame, even when everyone
 # hears the same shot. Legs are consumed locally with no A* in daytime.
 var plans:=1
 for extra:Dictionary in people:
  var actor=extra.actor
  if not is_instance_valid(actor) or extra.done:continue
  # Passer overrides NPC _process, so its rendering must use real manager movement.
  if actor.talking:
   _animate_passenger(actor,Vector2.ZERO,step,true);continue
  # Only nearby actors require animation. Throttle edge-of-stream decisions
  # in staggered groups, without delaying a panic cue.
  var far:bool=not evening and actor.position.distance_squared_to(p)>850.*850. and not extra.returning and extra.fear<=0.
  var slice:=step
  if far:
   extra.debt+=step
   if extra.debt<.075:continue
   slice=minf(.1,extra.debt);extra.debt=0.
  var previous:Vector2=actor.position
  extra.fear=maxf(0.0,extra.fear-step)
  extra.wait=maxf(0.0,extra.wait-slice)
  if actor.afraid and extra.fear<=0:
   extra.plan=true;extra.intent={};extra.via.clear()
  actor.afraid=extra.fear>0.0
  if evening and not actor.afraid and not extra.returning and city.is_residence(extra.home):
   extra.returning=true
   extra.target=city.door(city.buildings[extra.home])
  elif extra.returning and (not evening or actor.afraid):extra.returning=false;extra.plan=true
  if not extra.returning and (extra.plan or previous.distance_squared_to(extra.target)<9.0*9.0):
   if extra.wait>0.:_animate_passenger(actor,Vector2.ZERO,slice);continue
   if not extra.plan and not extra.via.is_empty():
    extra.target=extra.via.pop_front()
   else:
    if plans<=0:_animate_passenger(actor,Vector2.ZERO,slice);continue
    plans-=1
    if actor.afraid:_choose_leg(extra)
    else:_commute(extra,previous)
  if extra.plan and not extra.returning:_animate_passenger(actor,Vector2.ZERO,slice);continue
  var go:Vector2=previous.direction_to(extra.target)
  if extra.returning:go=actor.navigation.direction(game,previous,extra.target,step)
  var next:Vector2=previous+go*float(extra.speed)*slice*(2.75 if actor.afraid else 1.0)
  # Probe a short sweep rather than a new navigation request each frame.
  if next.distance_squared_to(extra.checked)>5.*5.:
   if not game.level.blocked(next,17.0):
    extra.checked=next
   elif game.level.blocked(next,12.0):
    if not extra.returning:extra.plan=true;extra.wait=rng.randf_range(.07,.22);extra.via.clear();extra.blocked+=1
    _animate_passenger(actor,Vector2.ZERO,slice)
    continue
  actor.position=next
  if far:continue
  actor.age+=slice
  actor.walking=actor.position.distance_squared_to(previous)>.001
  _animate_passenger(actor,actor.position-previous,slice)

func _animate_passenger(actor,delta_position:Vector2,dt:float,talk:=false)->void:
 if Octants.animated(actor.identity):
  actor.octants.advance(delta_position,dt,game.player.position-actor.position,talk,Octants.stride_for(actor.identity,Proportions.CIVILIAN))
  actor.octants.render_sprite(actor.visual,actor.identity,Proportions.CIVILIAN)
  actor.visual.position=Vector2.ZERO
 elif actor.visual:
  actor.visual.rotation=sin(actor.age*12)*.045 if actor.walking else 0.0
  actor.visual.position.y=sin(actor.age*12)*1.6 if actor.walking else 0.0

# Per-cell purpose points and per-junction transitions are shared by all
# walkers. Cached entries only reference immutable map data, never actors.
# Cheap look-ahead on the existing local navigation raster. Stale cells are
# only hints: actual motion always checks physical geometry before moving.
func _possible(p:Vector2)->bool:
 var planner=game.level.planner
 var grid:AStarGrid2D=planner.grid
 if grid==null:return true
 var cell:Vector2i=planner.cell_at(p)
 return grid.is_in_boundsv(cell) and not grid.is_point_solid(cell)

var places:Dictionary={}
var lanes:Dictionary={}
func _places(cell:Vector2i)->Array:
 if places.has(cell):return places[cell]
 var options:Array=[]
 for portal in game.building_portals.in_door_cell(cell):
  var kind:="shop" if portal.kind in ["shop","tavern","workshop"] else "visit"
  options.append({"at":portal.approach,"kind":kind,"key":portal.id})
  options.append({"at":portal.approach+portal.normal*62.,"kind":"yard","key":portal.id})
 for stop in game.transit_network._buckets.get(cell,[]):
  options.append({"at":stop.position,"kind":"stop","key":stop.id})
 var streets:Array=game.level.model.country.cells.get(cell,[])
 if not streets.is_empty():
  for i in range(0,streets.size(),maxi(1,streets.size()/4)):
   var edge=streets[i]
   var curb:Vector2=edge.a.direction_to(edge.b).orthogonal()*(edge.width*.5+19.)
   options.append({"at":(edge.a+edge.b)*.5+curb,"kind":"through","key":str(cell,i)})
 if places.size()>=48:places.erase(places.keys()[0])
 places[cell]=options
 return options

func _destination(row:Dictionary,p:Vector2)->Dictionary:
 var cell:=Vector2i(p/800.)
 var winner:Dictionary={}
 var best:=-INF
 for offset in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
  if not game.level.loaded.has(cell+offset):continue
  var pool:=_places(cell+offset)
  for candidate in pool:
   var target:Vector2=candidate.at
   var dist:=p.distance_squared_to(target)
   if dist<220.*220. or dist>1080.*1080. or candidate.key in row.recent:continue
   var alignment:float=row.axis.dot(p.direction_to(target))
   if alignment<-.75 and not winner.is_empty():continue
   var score:=rng.randf()+alignment*.74-absf(sqrt(dist)-555.)*.0006
   if candidate.kind=="stop":score+=.4
   if score>best and _possible(target):
    winner=candidate;best=score
 return winner

func _exits(id:int)->Array:
 if lanes.has(id):return lanes[id]
 var roads=game.level.model.country
 var graph:AStar2D=roads.graph
 var out:Array=[]
 if not graph.has_point(id):return out
 var start:=graph.get_point_position(id)
 for i in graph.get_point_connections(id):
  var end:=graph.get_point_position(i)
  var edge:Dictionary=roads.segments.get(Vector2i(mini(id,i),maxi(id,i)),{})
  out.append({"id":i,"p":end,"side":start.direction_to(end).orthogonal()*(edge.get("width",88.)*.5+19.)})
 if lanes.size()>=360:lanes.erase(lanes.keys()[0])
 lanes[id]=out
 return out

func _clear_step(p:Vector2,to:Vector2)->bool:
 if not game.level.loaded.has(Vector2i(to/800.)):return false
 var n:=maxi(1,ceili(p.distance_to(to)/23.))
 for i in range(1,n+1):
  if not _possible(p.lerp(to,float(i)/n)):return false
 return true

func _commute(row:Dictionary,p:Vector2)->void:
 var goal:Dictionary=row.intent
 if not goal.is_empty() and (p.distance_to(goal.at)<27. or row.blocked>=3 or row.legs>=7):
  row.recent.push_back(goal.key)
  if row.recent.size()>4:row.recent.pop_front()
  row.intent={};row.legs=0;row.via.clear();row.blocked=0
  if p.distance_to(goal.at)<27.:
   row.arrivals+=1
   if goal.kind=="visit" and rng.randf()<.56:
    row.done=true;row.plan=true;return
   if goal.kind!="through":
    row.wait=rng.randf_range(1.05,4.2);row.actor.walking=false;row.actor.visual.rotation=0.;row.plan=true;return
  goal={}
 if goal.is_empty():
  goal=_destination(row,p)
  if goal.is_empty():
   _choose_leg(row);return
  row.intent=goal
 var at:Vector2=goal.at
 var from:=p
 var heading:Vector2=row.axis
 row.legs+=1
 if p.distance_to(at)<=240. and _clear_step(p,at):
  row.via.append(at)
 else:
  # Stick to the original side of a street for up to three connected
  # edges. At junctions prefer continuing toward our errand over doubling back.
  for i in 3:
   var best:=-INF
   var next:Dictionary={}
   var point:=from
   var wanted:=from.direction_to(at)
   for leave in _exits(row.junction):
    if leave.id in row.history:continue
    var sidewalk:Vector2=leave.p+leave.side*row.side
    var facing:=from.direction_to(sidewalk)
    var alignment:=heading.dot(facing)
    if alignment<-.69 or from.distance_to(sidewalk)>280.:continue
    var score:=facing.dot(wanted)+alignment*.4
    if score>best and score>-.27 and _clear_step(from,sidewalk):
     best=score;point=sidewalk;next=leave
   if next.is_empty():break
   row.history.append(row.junction)
   if row.history.size()>4:row.history.pop_front()
   row.junction=next.id
   if from.distance_to(point)>10.:
    heading=from.direction_to(point);row.via.append(point);from=point
   if from.distance_to(at)<235.:break
 if row.via.is_empty():
  # A blocked shopfront or a dead end: try a short local detour, never a
  # full-map search. Abandon the errand after repeated obstruction.
  row.blocked+=1
  var axis:Vector2=p.direction_to(at)
  row.axis=axis if axis.dot(row.axis)>-.63 else row.axis.lerp(axis,.38).normalized()
  _choose_leg(row)
  return
 row.axis=heading if from!=p else p.direction_to(at)
 row.target=row.via.pop_front();row.plan=false

func _choose_leg(row:Dictionary)->void:
 var p:Vector2=row.actor.position
 var dir:Vector2=row.axis
 if row.fear>0:dir=row.threat.direction_to(p)
 if dir.is_zero_approx():dir=row.axis
 var best:=0.0
 var goal:=p
 var side:=1.0 if rng.randf()<.5 else -1.0
 if row.fear>0:
  # First react immediately; don't trace multiple 400-unit rays per actor.
  # Short steering probes and ordinary movement collision recheck the route.
  for turn:float in [.0,.71*side,-.71*side,1.41*side,-1.41*side]:
   var away:=dir.rotated(turn)
   if _possible(p+away*26.) and _possible(p+away*70.):
    row.axis=away;row.target=p+away*265.;row.plan=false;return
  row.wait=.12;row.plan=true;return
 for angle:float in [0.0,.38*side,-.38*side,.94*side,-.94*side,1.52*side,-1.52*side,2.4*side]:
  var direction:=dir.rotated(angle)
  var length:=rng.randf_range(250.0,455.0)
  var distance:=0.0
  for i in range(1,11):
   var at:=p+direction*float(i)*length/10.0
   if not game.level.loaded.has(Vector2i(at/800)) or not _possible(at):break
   distance=float(i)*length/10.0
  var score:=distance*(1.0-absf(angle)*.23)
  if distance>50 and score>best:
   goal=p+direction*distance;best=score
  if best>180:break
 if goal==p:
  row.plan=true;row.wait=.3;row.axis=dir.orthogonal()*side
  return
 row.axis=p.direction_to(goal)
 row.target=goal
 row.plan=false

func hear_shot(origin:Vector2)->void:
 for row:Dictionary in people:
  if not is_instance_valid(row.actor) or row.actor.position.distance_squared_to(origin)>580.0*580.0:continue
  if row.fear<=0 or row.threat.distance_squared_to(origin)>140.0*140.0:
   row.plan=true;row.threat=origin;row.wait=0.0
  row.via.clear()
  row.fear=rng.randf_range(3.2,5.0)
  row.actor.afraid=true
  row.returning=false

func maintain(center:Vector2,screen:Rect2)->void:
 var slot:=phase(state.time)
 var day_end:=slot>=DUSK or slot<LIFE.OPEN
 var retirement:=maxf(OUTSIDE,screen.size.length()*.5+280.0)
 for i in range(people.size()-1,-1,-1):
  var row:Dictionary=people[i]
  var actor:Node2D=row.actor
  if not is_instance_valid(actor):people.remove_at(i);continue
  var near_doors:bool=row.returning and actor.position.distance_squared_to(row.target)<19.0*19.0
  if row.done or near_doors or not screen.has_point(actor.position) and (actor.position.distance_squared_to(center)>retirement*retirement or (day_end and slot>=NIGHT)):
   actor.queue_free();people.remove_at(i);retires+=1
 if day_end:return
 var center_cell:=Vector2i((center/800.0).floor())
 var sector:Dictionary=state.territories.get(state.key(center_cell),{})
 var cell:Dictionary=game.level.model.chunks.get(center_cell,{})
 var cap:=target_count(cell,state.time) if not sector.has("population_density") else target_count({"population_density":sector.population_density},state.time)
 if people.size()>=cap:return
 _spawn(center,screen,center_cell)

func _spawn(center:Vector2,screen:Rect2,center_cell:Vector2i)->bool:
 var pool:Array[Vector2i]=[]
 var model=game.level.model
 for cell:Vector2i in game.level.loaded:
  if absi(cell.x-center_cell.x)>2 or absi(cell.y-center_cell.y)>2:continue
  var data:Dictionary=model.chunks.get(cell,{})
  if density(data)>0.0 and not data.get("buildings",[]).is_empty():pool.append(cell)
 if pool.is_empty():return false
 pool.sort()
 for i in range(18):
  var cell:Vector2i=pool[rng.randi_range(0,pool.size()-1)]
  var roads:Array=model.country.cells.get(cell,[])
  if roads.is_empty():continue
  var edge:Dictionary=roads[rng.randi_range(0,roads.size()-1)]
  var axis:Vector2=Vector2(edge.a).direction_to(edge.b)
  if axis.is_zero_approx():continue
  var side:=axis.orthogonal()*(1.0 if rng.randf()<.5 else -1.0)
  var candidate:Vector2=Vector2(edge.a).lerp(edge.b,rng.randf_range(.27,.73))+side*(float(edge.width)*.5+19.0)
  if candidate.distance_squared_to(center)>RADIUS*RADIUS or screen.has_point(candidate):continue
  if not game.level.loaded.has(Vector2i((candidate/800.0).floor())) or game.level.blocked(candidate,16.0):continue
  if not city.building_at(candidate).is_empty():continue
  if people.any(func(row):return Vector2(row.actor.position).distance_squared_to(candidate)<58.0*58.0):continue
  var home:=_home(cell,candidate)
  if home.is_empty():continue
  var person:=Passer.new()
  person.setup(game,"keeper",candidate)
  person.configure_person({"id":"citizen-extra-"+str(spawns),"home_cell":cell,"cell":cell,"faction":str(model.owners.get(model.province(cell),"beaver"))})
  var territory_key:String=state.key(cell)
  var local_owner:String=str(state.territories.get(territory_key,{}).get("owner",model.owners.get(model.province(cell),"neutral")))
  var sample:int=owner_samples.get(local_owner,0)
  owner_samples[local_owner]=sample+1
  var visitor:=Profile.origin(local_owner,sample,local_owner)
  person.set_art(Profile.art(visitor,spawns))
  person.visual.modulate=Color.WHITE
  person.set_meta("civilian_origin",visitor)
  person.set_meta("ambient_dialogue_id","ambient-street-%s-%s-%s-%s"%[game.world_seed,cell.x,cell.y,spawns])
  person.role="passerby"
  person.enable_passer_hits()
  add_child(person)
  if spawns%2:axis=-axis
  var endpoint:Vector2=edge.b if axis.dot(Vector2(edge.a).direction_to(edge.b))>0 else edge.a
  var junction:int=model.country.preview_point_ids.get(model.country._preview_key(endpoint),-1)
  var target:=candidate+axis*305.0
  people.append({"actor":person,"home":home,"debt":spawns%5*.014,"history":[],"recent":[],"via":[],"intent":{},"legs":0,"arrivals":0,"done":false,"blocked":0,
   "junction":junction,"side":signf(side.dot(axis.orthogonal())),"checked":candidate,"source_cell":cell,"fear":0.0,"threat":candidate,"plan":true,"wait":0.0,"axis":axis,"target":target,"speed":rng.randf_range(42.0,63.0),"returning":false})
  spawns+=1
  return true
 return false

func _home(cell:Vector2i,p:Vector2)->String:
 var best:=460.0*460.0
 var result:=""
 for x in range(cell.x-1,cell.x+2):
  for y in range(cell.y-1,cell.y+2):
   for b:Dictionary in game.level.model.chunks.get(Vector2i(x,y),{}).get("buildings",[]):
    if not city.is_residence(str(b.id)):continue
    var d:float=city.door(b).distance_squared_to(p)
    if d<best:best=d;result=b.id
 return result
