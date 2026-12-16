extends RefCounted
const B=preload("res://scripts/strategy/war_balance.gd")
var cooldowns={}
var clock=0.0
func sweep(game,car:Node2D,from:Vector2,to:Vector2,size:Vector2,heading:float,dt:float):
 var query=PhysicsShapeQueryParameters2D.new();var shape=RectangleShape2D.new()
 shape.size=size+Vector2.ONE*8+(to-from).rotated(-heading).abs()
 query.shape=shape;query.transform=Transform2D(heading,(from+to)*.5);query.collision_mask=2|4;query.exclude=[car.get_rid()] if car is CollisionObject2D else []
 clock+=dt
 var now=clock
 for id in cooldowns.keys():
  if cooldowns[id]<now:cooldowns.erase(id)
 var seen={}
 for hit in car.get_world_2d().direct_space_state.intersect_shape(query,64):
  var body=hit.collider;var node=body
  if body.has_meta("field_object"):node=body.get_meta("field_object")
  if body.has_meta("civilian"):node=body.get_meta("civilian")
  if not is_instance_valid(node) or seen.has(node.get_instance_id()) or node.is_queued_for_deletion():continue
  seen[node.get_instance_id()]=true
  if node.get("vehicle_id")!=null:continue
  if node.get("kind") in ["turret","guard","electric"]:
   node.damage(maxi(1,node.hp));continue
  if node.get("dead")==true:continue
  if not node.has_method("receive_impulse") and not body.has_meta("civilian"):continue
  var local=(node.position-to).rotated(-heading)
  var sign_side=1.0 if local.x>=0 else -1.0
  var side=Vector2.RIGHT.rotated(heading)*sign_side
  var step=minf(B.VEHICLE_SHOVE_SPEED*dt,maxf(0,size.x*.5+23-absf(local.x)))
  # Move only through statically clear space; never eject a person through a wall.
  var next=node.position+side*step
  if game.level.blocked(next,17) or not game.level.planner.clear_body(game.level,node.position,next):
   side=-side;next=node.position+side*step
  if not game.level.blocked(next,17) and game.level.planner.clear_body(game.level,node.position,next):
   node.position=next
   if body.has_meta("civilian"):
    var investigation=game.level.model.investigation
    if investigation.people.has(node.case_id):investigation.move_person(investigation.people[node.case_id],next)
  var id=node.get_instance_id()
  if node.has_method("receive_impulse") and not cooldowns.has(id):
   node.receive_impulse(side*B.VEHICLE_SHOVE_IMPULSE);cooldowns[id]=now+.6
