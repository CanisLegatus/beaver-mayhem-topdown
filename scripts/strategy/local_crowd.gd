extends Node2D
## Disposable street extras. No case ID, route jobs, world snapshots or offline ticks.
const LIFE=preload("res://scripts/strategy/civilian_life.gd")
const LIMIT:=22
const RADIUS:=1430.0
const OUTSIDE:=1770.0
const TICK:=.45
const DUSK:=LIFE.CLOSE-12.0
const NIGHT:=LIFE.CLOSE+12.0
class Passer extends "res://scripts/systems/npc.gd":
 # The local manager is the only tick owner. Anonymous scenery never offers
 # a case prompt or enters the persistent civilian/room simulation.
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
 return mini(LIMIT,roundi(density(cell)*9.0))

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
 var evening:=phase(state.time)>=DUSK
 for extra:Dictionary in people:
  var actor:Node2D=extra.actor
  if not is_instance_valid(actor):continue
  if evening and city.is_residence(extra.home):
   if not extra.returning:
    extra.returning=true
    extra.target=city.door(city.buildings[extra.home])
  var go:Vector2=actor.position.direction_to(extra.target)
  if evening and extra.returning:
   # Only this nearby temporary actor asks its local obstacle cache for a route.
   go=actor.navigation.direction(game,actor.position,extra.target,step)
  var next:=actor.position+go*float(extra.speed)*step
  if actor.position.distance_squared_to(extra.target)<18.0*18.0 and not extra.returning:
   extra.target=extra.origin+(extra.axis if actor.position.dot(extra.axis)<extra.origin.dot(extra.axis) else -extra.axis)*75.0
  elif not game.level.blocked(next,12.0):actor.position=next
  elif not extra.returning:extra.target=extra.origin
  actor.age+=step
  actor.walking=not go.is_zero_approx()
  actor.visual.rotation=sin(actor.age*12)*.045 if actor.walking else 0.0
  actor.visual.position.y=sin(actor.age*12)*1.6 if actor.walking else 0.0

func maintain(center:Vector2,screen:Rect2)->void:
 var slot:=phase(state.time)
 var day_end:=slot>=DUSK or slot<LIFE.OPEN
 var retirement:=maxf(OUTSIDE,screen.size.length()*.5+280.0)
 for i in range(people.size()-1,-1,-1):
  var row:Dictionary=people[i]
  var actor:Node2D=row.actor
  if not is_instance_valid(actor):people.remove_at(i);continue
  var near_doors:bool=row.returning and actor.position.distance_squared_to(row.target)<19.0*19.0
  if near_doors or not screen.has_point(actor.position) and (actor.position.distance_squared_to(center)>retirement*retirement or (day_end and slot>=NIGHT)):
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
  person.role="passerby"
  add_child(person)
  var target:=candidate+axis*75.0
  people.append({"actor":person,"home":home,"source_cell":cell,"origin":candidate,"axis":axis,"target":target,"speed":rng.randf_range(42.0,63.0),"returning":false})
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
