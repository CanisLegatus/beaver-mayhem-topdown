extends CharacterBody2D
# The operation roster stays inside this truck until disembarkation.
var runtime
var operation_id=""
var faction="neutral"
var dead=false
var slow_time=0.0
var navigation=preload("res://scripts/world/agent_route.gd").new()
var art
func setup(r,id):
 runtime=r;operation_id=id
 var o=r.state.operations[id]
 faction=o.faction;position=o.position
 collision_layer=4;collision_mask=1|2|4;set_meta("field_object",self)
 var c=CollisionShape2D.new();var shape=RectangleShape2D.new();shape.size=Vector2(48,72);c.shape=shape;add_child(c)
 art=Sprite2D.new();art.texture=r.game.assets.get_texture("cybertruck" if faction=="spacex" else "roadster")
 if art.texture:art.scale=Vector2.ONE*(100.0/art.texture.get_height())
 add_child(art);z_index=120
func _physics_process(dt):
 if runtime.game.mode!="playing":return
 var o=runtime.state.operations[operation_id]
 if o.status!="Traveling":queue_free();return
 if o.route_index>=o.route.size():runtime.state.unload_reserves(o);queue_free();return
 var goal=Vector2(o.route[o.route_index])
 velocity=navigation.direction(runtime.game,position,goal,dt)*170
 if slow_time>0:slow_time-=dt;velocity*=.5
 move_and_slide();o.position=position
 if velocity.length()>1:art.rotation=velocity.angle()+PI/2
 if position.distance_to(goal)<30:o.route_index+=1
 if o.route_index>=o.route.size():runtime.state.unload_reserves(o);queue_free()
func record_attacker(f):
 if f=="player":runtime.state.aggression(faction)
func damage(amount):
 var o=runtime.state.operations[operation_id]
 o.vehicle_hp=maxf(0,o.get("vehicle_hp",200.0)-amount)
 if o.vehicle_hp<=0:
  dead=true;o.physical=false
  # Surviving passengers disembark at the wreck with their original IDs/wounds.
  runtime.state.unload_reserves(o)
  runtime.state.event(faction+" reinforcement truck disabled; passengers disembark")
  queue_free()
func receive_impulse(force):velocity+=force*.15
