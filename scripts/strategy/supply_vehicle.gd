extends CharacterBody2D
var runtime
var faction="neutral"
var dead=false
var slow_time=0.0
var delivery_id=""
var navigation=preload("res://scripts/world/agent_route.gd").new()
var art
func setup(r,id):
 runtime=r;delivery_id=id;faction=r.state.deliveries[id].faction;position=r.state.deliveries[id].position;collision_layer=4;collision_mask=1|2|4;set_meta("field_object",self)
 var c=CollisionShape2D.new();var b=RectangleShape2D.new();b.size=Vector2(48,72);c.shape=b;add_child(c)
 art=Sprite2D.new();art.texture=r.game.assets.get_texture("cybertruck");art.scale=Vector2.ONE*(95.0/art.texture.get_height());add_child(art);z_index=120
func _physics_process(dt):
 if runtime.game.mode!="playing":return
 var d=runtime.state.deliveries[delivery_id]
 if d.status!="Traveling":queue_free();return
 if d.index>=d.route.size():runtime.state.complete_delivery(d);queue_free();return
 var goal=Vector2(d.route[d.index]);velocity=navigation.direction(runtime.game,position,goal,dt)*85
 var previous=position;move_and_slide();d.position=position;d.distance+=position.distance_to(previous)
 if velocity.length()>1:art.rotation=velocity.angle()+PI/2
 if position.distance_to(goal)<25:d.index+=1
func record_attacker(f):
 if f=="player":runtime.state.aggression(runtime.state.deliveries[delivery_id].faction)
func damage(amount):
 var d=runtime.state.deliveries[delivery_id];d.hp=maxf(0,d.hp-amount)
 if d.hp<=0:dead=true;d.status="Failed";runtime.state.event("Supply convoy destroyed en route to "+runtime.state.place(d.destination));queue_free()

func receive_impulse(force):velocity+=force*.15
