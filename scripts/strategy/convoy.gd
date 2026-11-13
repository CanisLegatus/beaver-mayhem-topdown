extends CharacterBody2D
var runtime
var faction="neutral"
var dead=false
var slow_time=0.0
var navigation=preload("res://scripts/world/agent_route.gd").new()
var boarding=true
var body_sprite
func setup(r):
 runtime=r;faction=r.state.target.owner;boarding=r.state.target.get("boarding",r.state.target.route_index==0);position=r.state.target.route[0] if boarding else r.state.target.position;collision_layer=4;collision_mask=1|2|4;set_meta("field_object",self)
 var shape=CollisionShape2D.new();var rectangle=RectangleShape2D.new();rectangle.size=Vector2(52,82);shape.shape=rectangle;add_child(shape)
 body_sprite=Sprite2D.new();body_sprite.texture=r.game.assets.get_texture("cybertruck")
 if body_sprite.texture==null:body_sprite.texture=r.game.assets.get_texture("roadster")
 if body_sprite.texture:body_sprite.scale=Vector2.ONE*(100.0/body_sprite.texture.get_height())
 add_child(body_sprite);z_index=100
func _physics_process(dt):
 if runtime.game.mode!="playing":return
 var t=runtime.state.target
 if t.state!="In Transit":queue_free();return
 if boarding:
  var npc=runtime.game.trump
  npc.position=t.position
  if npc.position.distance_to(position)>45:
   npc.position+=npc.navigation.direction(runtime.game,npc.position,position,dt)*110*dt;t.position=npc.position;return
  boarding=false;t["boarding"]=false;t.position=position
 if t.route_index>=t.route.size():return
 var goal=Vector2(t.route[t.route_index])
 velocity=navigation.direction(runtime.game,position,goal,dt)*90
 if velocity.length()>0:body_sprite.rotation=velocity.angle()+PI/2
 move_and_slide();t.position=position;t.cell=Vector2i(position/800)
 if position.distance_to(goal)<25:t.route_index+=1
 if t.route_index>=t.route.size():
  t.state="Under Protection";t.owner=runtime.state.territories[t.destination].owner;t.last_move=runtime.state.time
  var province=runtime.state.territories[t.destination];province.militia.append_array(t.get("guards",[]));province.garrison=province.militia.size();t.guards=[]
  runtime.state.event(t.owner+" delivered Trump by convoy to "+runtime.state.place(t.destination))
func damage(amount):
 var t=runtime.state.target;t.transport_hp=maxf(0,t.transport_hp-amount)
 if t.transport_hp<=0:
  dead=true
  t.state="Escaped";t.owner="neutral";t.last_move=runtime.state.time
  runtime.state.event("Trump's convoy was intercepted; the unique passenger survived.")
  queue_free()

func record_attacker(allegiance):
 if allegiance=="player":runtime.state.aggression(runtime.state.target.owner)

func receive_impulse(force):velocity+=force*.1
