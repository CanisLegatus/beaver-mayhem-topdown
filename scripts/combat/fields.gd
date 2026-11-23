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
 var engineer_device=kind in ["turret","guard","electric"] and is_instance_valid(owner_actor) and owner_actor.kind=="engineer"
 if engineer_device and owner_actor.abilities.deployed():return null
 var hazard=kind in ["fire","strike","shell","fireball","blue_fire","seismic","giant_axe","depression","repentance","burrow_fx"]
 var number=0
 for child in get_children():
  if (child.kind in ["fire","strike","shell","fireball","blue_fire","seismic","giant_axe","depression","repentance","burrow_fx"])==hazard:number+=1
 if number>=(B.HAZARD_CAP if hazard else B.DEPLOYABLE_CAP):return null
 var object=ObjectScript.new();object.setup(game,kind,pos,owner_actor);add_child(object)
 if kind=="turret":game.level.nav_revision+=1
 if engineer_device:
  owner_actor.abilities.deployable=object
  object.engineer_id=owner_actor.strategic_id if owner_actor.strategic_id!="" else owner_actor.pursuit_id
 return object
func restore_engineer(actor,id:String):
 if actor.kind!="engineer" or id=="":return
 for field in get_children():
  if field.engineer_id!=id or field.is_queued_for_deletion():continue
  field.owner_actor=actor;actor.abilities.deployable=field
  return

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
 # Musk's radio still summons troops, but now spends existing garrisons and trucks.
 if not is_instance_valid(game.strategy):return 0
 var s=game.strategy.state;var target=s.key(Vector2i(owner_actor.position/800))
 if target=="frontier":return 0
 var count=0
 for t in s.territories.values():
  if t.id==target or t.owner!=owner_actor.faction or t.status=="Contested":continue
  var amount=mini(6,mini(s.fleet.capacity(t.id),t.militia.size()-s.reserve_floor(t)))
  if amount<1:continue
  if s.reinforce(t.id,target,owner_actor.faction,amount)!="":count+=1
  if count>=B.REINFORCEMENT_CARS:break
 return count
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
