extends Node2D
## Cosmetic local traffic; uses generated roads but owns no strategic state.
## Join one route hop at a time; no path search, fleet record, physics body or save data.
const LIMIT := 8
const CELL := 800.0
const MIN_WIDTH := 128.0
const SPAWN_MARGIN := 144.0
const SCAN_RADIUS := 1500.0
const RETIRE_RADIUS := 1670.0
const PLAN_INTERVAL := .46
const SENSE_INTERVAL := .14
const STOP_TTL := 9.0
const COLORS := [Color("#739b93"), Color("#ba864f"), Color("#986259"), Color("#687b97")]
const PICKUP_REGION := Rect2(103,14,177,354)
const PICKUP_PATH := "res://assets/cybertruck.png"

class Car extends RefCounted:
 var parked:=false
 var token:=0
 var from_id:=-1
 var to_id:=-1
 var pos:=Vector2.ZERO
 var direction:=Vector2.UP
 var angle:=-PI*.5
 var trail:=PackedVector2Array()
 var knot:=0
 var length:=132.0
 var width:=53.0
 var cruise:=174.0
 var limit:=174.0
 var speed:=168.0
 var skin:=0
 var stuck:=0.0

var game
var country
var graph:AStar2D
var cars:Array[Car]=[]
var textures:Array[Texture2D]=[]
var pickup:Texture2D
var rng:=RandomNumberGenerator.new()
var clock:=0.0
var sense_time:=0.0
var next_token:=0
var attempts:=0
var spawns:=0
var retires:=0
var rejected_visible:=0
var nearest_scan:=INF
var current_screen:=Rect2()
var last_scan_cell:=Vector2i(-200,-200)

func setup(owner)->void:
 game=owner
 z_index=14
 if game.level.model.generation<3:
  # Older seeded campaigns do not expose the generated country lane geometry.
  set_process(false);return
 country=game.level.model.country
 graph=country.graph
 rng.seed=int(game.world_seed)*12143+4357
 pickup=load(PICKUP_PATH)
 for i in COLORS.size():textures.append(_paint_compact(COLORS[i],i%2==1))
 set_process(true)

func _process(dt:float)->void:
 if graph==null or not is_instance_valid(game) or not is_instance_valid(game.player):return
 if game.mode!="playing" and not (game.mode=="transit" and game.trip.get("mode")=="bus"):return
 var p:Vector2=game.player.position
 var step:=clampf(dt,0.,.09)
 clock-=step;sense_time-=step
 if clock<=0.0:
  clock=PLAN_INTERVAL
  _perform_maintenance(p,_screen(p))
 if cars.is_empty():return
 if sense_time<=0.0:
  sense_time=SENSE_INTERVAL
  for car:Car in cars:car.limit=_speed_limit(car,p)
 var redraw:=false
 for car:Car in cars:
  if car.parked:continue
  var rate:=310.0 if car.limit<car.speed else 97.0
  var previous:=car.pos
  var prior_speed:=car.speed
  # The player can enter the lane between two 7-Hz obstacle samples.
  var limit:=minf(car.limit,_object_limit(car,p,20.0))
  car.speed=move_toward(car.speed,limit,rate*step)
  _advance(car,car.speed*step)
  if car.speed<1.0:car.stuck+=step
  else:car.stuck=0.0
  redraw=redraw or (car.pos.distance_squared_to(previous)>.005 or absf(prior_speed-car.speed)>.025)
 if redraw:queue_redraw()

func _screen(point:Vector2)->Rect2:
 var half:Vector2=game.view_world_half()
 var screen:=Rect2(point-half,half*2.0)
 if is_instance_valid(game.camera) and game.camera.is_inside_tree():
  var center:Vector2=game.camera.get_screen_center_position()
  screen=screen.merge(Rect2(center-half,half*2.0))
 return screen.grow(SPAWN_MARGIN)

func _perform_maintenance(player_pos:Vector2,screen:Rect2)->void:
 current_screen=screen
 for i in range(cars.size()-1,-1,-1):
  var car:=cars[i]
  var distance:=car.pos.distance_squared_to(player_pos)
  if not screen.has_point(car.pos) and (distance>RETIRE_RADIUS*RETIRE_RADIUS or car.stuck>STOP_TTL):
   cars.remove_at(i);retires+=1;queue_redraw()
 if cars.size()>=LIMIT:return
 _try_spawn(player_pos,screen)

func _try_spawn(player_pos:Vector2,screen:Rect2)->bool:
 # Sample bounded rings of the EXISTING sparse chunk index. No graph traversal
 # happens to find a route; no dictionaries are added to the strategic model.
 var cell:=Vector2i((player_pos/CELL).floor())
 last_scan_cell=cell
 for scan in 18:
  var angle:=rng.randf_range(0.0,TAU)
  var distance:=rng.randf_range(485.0,SCAN_RADIUS)
  var probe:=player_pos+Vector2.RIGHT.rotated(angle)*distance
  if screen.has_point(probe):continue
  var key:=Vector2i((probe/CELL).floor())
  var edges:Array=country.cells.get(key,[])
  if edges.is_empty():continue
  for sample in 3:
   var edge:Dictionary=edges[rng.randi_range(0,edges.size()-1)]
   attempts+=1
   var width:float=edge.width
   if width<MIN_WIDTH:continue
   var a:Vector2=edge.a
   var b:Vector2=edge.b
   if a.distance_squared_to(b)<38.0*38.0:continue
   var center:=a.lerp(b,rng.randf_range(.27,.58))
   if center.distance_squared_to(player_pos)>SCAN_RADIUS*SCAN_RADIUS:continue
   var from_id:=_road_id(a);var to_id:=_road_id(b)
   if from_id<0 or to_id<0:continue
   if rng.randf()<.80 and b.distance_squared_to(player_pos)>a.distance_squared_to(player_pos):
    var other:=from_id;from_id=to_id;to_id=other
   var incoming:Vector2=(graph.get_point_position(to_id)-graph.get_point_position(from_id)).normalized()
   var offset:=_lane_offset(width)
   var point:=center+_right(incoming)*offset
   if screen.grow(35.0).has_point(point):
    rejected_visible+=1;continue
   var skin:=rng.randi_range(0,4)
   var dimensions:=traffic_dimensions(skin)
   var curb:=next_token%5==4
   if curb:point=center+_right(incoming)*(width*.5+dimensions.x*.53+5.)
   if screen.grow(dimensions.y*.5).has_point(point) or not _safe_spawn(point,incoming,dimensions):continue
   var car:=Car.new()
   car.token=next_token;next_token+=1
   car.from_id=from_id;car.to_id=to_id
   car.pos=point;car.direction=incoming;car.angle=incoming.angle()
   car.cruise=rng.randf_range(168.0,218.0)
   car.speed=car.cruise*.94;car.limit=car.cruise
   car.parked=curb
   if curb:car.speed=0.;car.limit=0.
   car.skin=skin
   car.width=dimensions.x
   car.length=dimensions.y
   if not _make_hop(car):continue
   cars.append(car)
   nearest_scan=minf(nearest_scan,point.distance_to(player_pos));spawns+=1
   queue_redraw()
   return true
 return false

func _road_id(point:Vector2)->int:
 var precise:=Vector2i((point*100.0).round())
 var id:int=country.preview_point_ids.get(precise,-1)
 if id>=0 and graph.has_point(id):return id
 var grid:=Vector2i((point/100.0).floor())
 id=grid.y*int(country.columns)+grid.x
 if graph.has_point(id) and graph.get_point_position(id).distance_squared_to(point)<.05:return id
 return -1

func _edge_width(from_id:int,to_id:int)->float:
 var edge:Dictionary=country.segments.get(Vector2i(mini(from_id,to_id),maxi(from_id,to_id)),{})
 return float(edge.get("width",0.0))

static func traffic_dimensions(skin:int)->Vector2:
 if skin==4:return Vector2(60.0,152.0)
 return Vector2(53.0,132.0) if skin%2==0 else Vector2(55.0,140.0)

func _safe_spawn(point:Vector2,incoming:Vector2,dimensions:Vector2)->bool:
 # Check rear, centre and nose with the same scale used for drawing.
 for along:float in [-dimensions.y*.40,0.0,dimensions.y*.40]:
  if game.level.blocked(point+incoming*along,dimensions.x*.47):return false
 for car:Car in cars:
  var offset:=car.pos-point
  if absf(offset.dot(incoming))<(car.length+dimensions.y)*.5+22.0 and absf(offset.cross(incoming))<(car.width+dimensions.x)*.5+6.0:return false
 var traffic=_persistent_traffic()
 if traffic!=null:
  for row:Dictionary in traffic.nearby(traffic.cars,point):
   if Vector2(row.position).distance_squared_to(point)<(dimensions.y*.5+80.0)**2:return false
 return true

func _persistent_traffic():
 if not is_instance_valid(game.strategy):return null
 return game.strategy.traffic

func _right(d:Vector2)->Vector2:
 return Vector2(-d.y,d.x)

func _lane_offset(width:float)->float:
 return clampf(width*.245,31.0,38.0)

func _next_id(a:int,b:int,heading:Vector2)->int:
 var winner:=-1
 var score:=-INF
 var at:=graph.get_point_position(b)
 for i in graph.get_point_connections(b):
  if i==a or _edge_width(b,i)<MIN_WIDTH:continue
  var offset:=graph.get_point_position(i)-at
  var align:=offset.normalized().dot(heading)
  if align<-.80:continue
  var rank:=align*.76+rng.randf_range(0.,.9)
  if rank>score:
   winner=i;score=rank
 return a if winner<0 else winner

func _make_hop(car:Car)->bool:
 if not graph.has_point(car.from_id) or not graph.has_point(car.to_id):return false
 var a:=graph.get_point_position(car.from_id)
 var b:=graph.get_point_position(car.to_id)
 var incoming:=(b-a).normalized()
 if incoming.length_squared()<.9:return false
 var next:=_next_id(car.from_id,car.to_id,incoming)
 if next==car.from_id:return _make_turnaround(car,a,b,incoming)
 var c:=graph.get_point_position(next)
 var outgoing:=(c-b).normalized()
 if outgoing.length_squared()<.9:return false
 var in_offset:=_lane_offset(_edge_width(car.from_id,car.to_id))
 var out_offset:=_lane_offset(_edge_width(car.to_id,next))
 var trim:=minf(58.0,minf(a.distance_to(b),b.distance_to(c))*.43)
 var approach:=b-incoming*trim+_right(incoming)*in_offset
 if (advance_dot(car.pos,approach,incoming))<0.0:approach=car.pos
 var leave:=b+outgoing*trim+_right(outgoing)*out_offset
 var control:=b+(_right(incoming)*in_offset+_right(outgoing)*out_offset)*.5
 var path:=PackedVector2Array()
 path.append(approach)
 for n in range(1,5):
  var t:=float(n)*.2
  path.append(approach.lerp(control,t).lerp(control.lerp(leave,t),t))
 path.append(leave)
 car.from_id=car.to_id;car.to_id=next;car.trail=path;car.knot=0
 return true

func advance_dot(from:Vector2,to:Vector2,heading:Vector2)->float:
 return (to-from).dot(heading)

func _make_turnaround(car:Car,a:Vector2,b:Vector2,incoming:Vector2)->bool:
 # Curve at the end of the actual road, not a U-turn through a scenery lot.
 var radius:=_lane_offset(_edge_width(car.from_id,car.to_id))
 var half_room:=minf(b.distance_to(a)*.37,radius*.92)
 var center:=b-incoming*half_room
 var across:=_right(incoming)
 var path:=PackedVector2Array()
 path.append(center+across*radius)
 for n in range(1,10):
  var t:=float(n)*PI/9.0
  path.append(center+across*cos(t)*radius+incoming*sin(t)*half_room)
 var next_from:=car.to_id;car.to_id=car.from_id;car.from_id=next_from
 car.trail=path;car.knot=0
 return true

func _advance(car:Car,remaining:float)->void:
 var hops:=0
 while remaining>.0001 and hops<12:
  hops+=1
  if car.knot>=car.trail.size():
   if not _make_hop(car):
    car.speed=0.0;return
  var target:=car.trail[car.knot]
  var offset:=target-car.pos
  var length:=offset.length()
  if length<=.01:
   car.knot+=1;continue
  var direction:=offset/length
  var amount:=minf(remaining,length)
  car.pos+=direction*amount
  car.direction=direction
  car.angle=lerp_angle(car.angle,direction.angle(),clampf(amount*.075,.06,1.0))
  remaining-=amount
  if amount>=length-.001:car.knot+=1

func _object_limit(car:Car,point:Vector2,radius:float)->float:
 var offset:=point-car.pos
 var along:=offset.dot(car.direction)
 if along<=0.0 or along>176.0 or absf(offset.cross(car.direction))>car.width*.5+radius:return car.cruise
 return clampf((along-car.length*.5-radius-11.0)*2.65,0.,car.cruise)

func _speed_limit(car:Car,player_pos:Vector2)->float:
 var target:=_object_limit(car,player_pos,20.)
 for other:Car in cars:
  if other==car or other.pos.distance_squared_to(car.pos)>195.0*195.0:continue
  var follow:=other.direction.dot(car.direction)>.43
  if follow or car.token>other.token or other.pos.distance_squared_to(car.pos)<69.0*69.0:
   target=minf(target,_object_limit(car,other.pos,other.width*.55 if follow else other.width*.56))
 var traffic=_persistent_traffic()
 if traffic!=null:
  var count:=0
  for row:Dictionary in traffic.nearby(traffic.walkers,car.pos):
   if Vector2(row.position).distance_squared_to(car.pos)>185.0*185.0:continue
   target=minf(target,_object_limit(car,row.position,14.0))
   count+=1
   if count>=14:break
  count=0
  for row:Dictionary in traffic.nearby(traffic.cars,car.pos):
   if Vector2(row.position).distance_squared_to(car.pos)>220.0*220.0:continue
   target=minf(target,_object_limit(car,row.position,float(row.size.x)*.60))
   count+=1
   if count>=10:break
 # Do not drive through newly streamed static buildings, parked fleet or fences.
 var probe:=_ahead_on_curve(car,car.length*.5+24.0)
 if game.level.blocked(probe,car.width*.47):
  target=minf(target,car.cruise*.34)
  if game.level.blocked(_ahead_on_curve(car,car.length*.5+5.0),car.width*.42):target=0.0
 return target

func _ahead_on_curve(car:Car,distance:float)->Vector2:
 var last:=car.pos
 var remaining:=distance
 for i in range(car.knot,car.trail.size()):
  var next:=car.trail[i]
  var length:=last.distance_to(next)
  if length>remaining:return last.lerp(next,remaining/length)
  remaining-=length
  last=next
 return last

func _draw()->void:
 for car:Car in cars:
  var yaw:=car.angle+PI*.5
  draw_set_transform(car.pos,yaw)
  var width:=car.width;var length:=car.length
  draw_rect(Rect2(Vector2(-width*.45,-length*.42)+Vector2(4,5),Vector2(width*.98,length*.94)),Color(.015,.021,.022,.28))
  var bounds:=Rect2(Vector2(-width*.5,-length*.5),Vector2(width,length))
  if car.skin==4 and pickup!=null:
   draw_texture_rect_region(pickup,bounds,PICKUP_REGION,Color(.90,.92,.89))
  elif not textures.is_empty():
   draw_texture_rect(textures[posmod(car.skin,textures.size())],bounds,false)
  var front_y:=-length*.43
  var rear_y:=length*.43
  var braking:=car.limit+22.0<car.cruise or car.speed+30.0<car.cruise
  for sign_:int in [-1,1]:
   var side:=sign_*width*.30
   var tail:=Vector2(side,rear_y)
   if braking:draw_circle(tail,4.0,Color(.98,.15,.055,.18),true,-1.,true)
   draw_rect(Rect2(tail-Vector2(1.7,1.0),Vector2(3.4,2.0)),Color("#ffd0b5") if braking else Color("#bc3e32"))
   draw_rect(Rect2(Vector2(side-1.6,front_y),Vector2(3.2,1.8)),Color("#dfdfb5"))
 draw_set_transform(Vector2.ZERO)

func _paint_compact(color:Color,wagon:bool)->Texture2D:
 # Small reusable mipmapped car atlas, authored once, not rebuilt while moving.
 var image:=Image.create(64,124,false,Image.FORMAT_RGBA8)
 image.fill(Color.TRANSPARENT)
 for y in 124:
  var v:=(float(y)-61.5)/60.0
  for x in 64:
   var u:=(float(x)-31.5)/29.0
   var center:=absf(u)
   var tip:=maxf(0.0,absf(v)-.68)/.34
   var outline:=.86-.33*tip*tip
   var tire:=center>.69 and center<.96 and (absf(v-.55)<.145 or absf(v+.54)<.145)
   if absf(v)>.985 or (center>outline and not tire):continue
   var shade:Color=color.darkened(pow(center,2.0)*.20+maxf(v,0.)*.28)
   if tire and center>=outline-.023:
    shade=Color("#1c2221")
    if center>.84 and y%4==0:shade=Color("#333b38")
   elif center>outline-.055 or absf(v)>.93:
    shade=color.darkened(.56)
   elif center<.58 and ((v>-.61 and v<-.29) or (v>.31 and v<(.65 if wagon else .51))):
    var fade:=clampf((u+v)*.30+.12,0.,.50)
    shade=Color("#1a2931").lightened(fade)
    if absf(u+.14*v+.08)<.023 and v<0.0:shade=Color("#8da2a1")
   elif (v>-.31 and v<.31) and center>.53 and center<.69:
    shade=Color("#25363a").lightened(.10 if u<0.0 else 0.0)
   elif center<.51 and (v>-.285 and v<.315):
    shade=color.lightened(.10 + maxf(0.0,.03-u*.075))
   if absf(v)>.86 and center>.24 and center<.51:
    shade=Color("#d3dbb7") if v<0. else Color("#a83d35")
   if y in [4,119] and center<.24:shade=Color("#cba682")
   image.set_pixel(x,y,shade)
 image.generate_mipmaps()
 return ImageTexture.create_from_image(image)
