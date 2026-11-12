extends Node2D
const ObjectScript=preload("res://scripts/combat/field_object.gd")
const B=preload("res://scripts/balance.gd")
var game
var reinforcements=[]
func setup(g):game=g
func count(kind:String,owner_actor=null)->int:
 var total=0
 for object in get_children():
  if object.is_queued_for_deletion():continue
  if object.kind==kind and (owner_actor==null or object.owner_actor==owner_actor):total+=1
 return total
func spawn(kind:String,pos:Vector2,owner_actor=null):
 var hazard=kind in ["fire","strike","shell"]
 var number=0
 for child in get_children():
  if (child.kind in ["fire","strike","shell"])==hazard:number+=1
 if number>=(B.HAZARD_CAP if hazard else B.DEPLOYABLE_CAP):return null
 var object=ObjectScript.new();object.setup(game,kind,pos,owner_actor);add_child(object)
 if kind=="turret":game.level.nav_revision+=1
 return object
func free_position(center:Vector2,radius=24.0)->Vector2:
 for i in range(24):
  var p=center+Vector2.from_angle(i*2.4)*(30+i*6)
  if not game.level.blocked(p,radius):return p
 return Vector2.ZERO
func intercept(shot,next:Vector2)->bool:
 if not shot.friendly:return false
 for field in get_children():
  if field.kind!="shield" or field.is_queued_for_deletion():continue
  var hit=Geometry2D.get_closest_point_to_segment(field.position,shot.position,next)
  # A shot fired inside the shield may still hit its occupant.
  if shot.position.distance_to(field.position)>field.radius and hit.distance_to(field.position)<field.radius:
   game.burst(hit,Color("91ddff"),14);game.sound.play_sfx("shield");return true
 return false
func convoy(owner_actor)->int:
 reinforcements=reinforcements.filter(func(a):return is_instance_valid(a) and not a.dead)
 if reinforcements.size()+B.REINFORCEMENT_CARS*4>16 or count("car")>0 or not game.pursuit.vehicles.is_empty() or game.level.enemy_count()+game.pursuit.reserved_seats()+B.REINFORCEMENT_CARS*4>B.ENEMY_CAP:return 0
 var cell=Vector2i(owner_actor.last_seen/800)
 var center=Vector2(cell)*800+Vector2(400,440)
 var created=0
 for axis in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
  var landing=center+axis*(180+created*120)
  var entry=center-axis*1000
  var exit=center+axis*1000
  var clear=true
  for i in range(43):
   var p=entry.lerp(exit,i/42.0)
   if game.level.blocked(p,40):clear=false;break
  if not clear or entry.distance_to(game.player.position)<650:continue
  var car=spawn("car",entry,owner_actor)
  if not car:break
  car.route=[entry,landing,exit];car.route_index=1;car.wave_slot=created
  created+=1
  if created>=B.REINFORCEMENT_CARS:break
 if created>0:game.sound.play_sfx("engine")
 return created
func orbital(owner_actor,pattern:int):
 var center=owner_actor.last_seen
 # Finite non-filled patterns always leave gaps larger than the player diameter.
 for i in range(7):
  var p=center
  match pattern%3:
   0:p+=Vector2((i-3)*105,0)
   1:p+=Vector2.from_angle(i*TAU/7)*190
   2:p+=Vector2((i%3-1)*150,(i/3-1)*150)
  var strike=spawn("strike",p,owner_actor)
  if strike:strike.delay=1.35+i*.12;strike.lifetime=strike.delay+.45
 game.sound.play_sfx("radio")
func _physics_process(_dt):
 if not is_instance_valid(game.player):return
 for a in reinforcements:
  if is_instance_valid(a) and not a.dead and not a.is_queued_for_deletion() and a.position.distance_to(game.player.position)>1900:game.pursuit.virtualize(a)
 reinforcements=reinforcements.filter(func(a):return is_instance_valid(a) and not a.is_queued_for_deletion() and not a.dead)
