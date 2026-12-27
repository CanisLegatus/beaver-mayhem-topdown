extends Node2D
const Contact=preload("res://scripts/combat/contact.gd")
const B=preload("res://scripts/balance.gd")
var game
var owner_actor
var kind="fire"
var age=0.0
var lifetime=8.0
var inactive_for=0.0
var engineer_id=""
var hp=32
var radius=42.0
var delay=1.0
var tick=0.0
var target=Vector2.ZERO
var start=Vector2.ZERO
var direction=Vector2.RIGHT
var stage=0
var subject
var visual:Sprite2D
var collider:StaticBody2D
var deployed=false
var impacted=false
var route=[]
var route_index=0
var wave_slot=0
var vehicle_contacts=preload("res://scripts/strategy/vehicle_contact.gd").new()
var navigation=preload("res://scripts/world/agent_route.gd").new()
func setup(g,type,pos,owner_node=null):
 game=g;kind=type;position=pos;owner_actor=owner_node
 z_index=2000 if kind in ["car","turret","guard","electric"] else 5
 if kind in ["fireball","giant_axe","repentance"]:lifetime=3.0;radius=24;z_index=3000
 if kind=="blue_fire":lifetime=4.0;radius=42;tick=.3
 if kind=="seismic":lifetime=1.6;delay=.7;radius=230
 if kind=="depression":lifetime=5.0;radius=250
 if kind=="burrow_fx":lifetime=1.1;radius=65
 if kind=="fire":lifetime=B.FIRE_LIFETIME;radius=46
 if kind=="strike":lifetime=2.0;delay=1.25;radius=45
 if kind=="shell":lifetime=2.0;delay=1.1;radius=38
 if kind=="shield":lifetime=5.5;radius=100;hp=999
 if kind=="turret":lifetime=INF;hp=48;delay=1.4;tick=2
 if kind in ["guard","electric"]:lifetime=9;hp=24
 if kind=="car":lifetime=12;hp=9999;radius=29
 if kind in ["turret","guard","electric","car"]:
  visual=Sprite2D.new();visual.show_behind_parent=true;visual.texture=game.assets.get_texture({"turret":"turret_base","guard":"guard_drone","electric":"electric_drone","car":"cybertruck"}[kind]);add_child(visual)
  if visual.texture:visual.scale=Vector2.ONE*((180.0 if kind=="car" else 56.0)/visual.texture.get_width())
 if kind in ["turret","guard","electric"]:
  collider=StaticBody2D.new();collider.collision_layer=4;collider.collision_mask=0
  collider.set_meta("field_object",self)
  var c=CollisionShape2D.new();var s=CircleShape2D.new();s.radius=17;c.shape=s;collider.add_child(c);add_child(collider)
 if kind=="guard":
  var best=INF
  for ally in game.combatants:
   if not is_instance_valid(ally) or ally.dead or ally==owner_actor or ally.shield_time>0:continue
   if is_instance_valid(owner_actor) and ally.faction!=owner_actor.faction:continue
   var dist=position.distance_to(ally.position)
   if dist<best:best=dist;subject=ally
 if kind=="turret":start=position
func damage(amount):
 if kind in ["car","shield"]:return
 hp-=amount
 if hp<=0:
  game.explode(position);game.sound.play_sfx("explosion");queue_free()
func expire():
 game.burst(position,Color("72d7ed"),9);queue_free()
func _physics_process(dt):
 if not game.simulating() or is_queued_for_deletion() or get_parent()!=game.fields:return
 age+=dt;tick-=dt
 visible=position.distance_to(game.player.position)<(950 if game.low_quality else 1600)
 if age>lifetime or (kind!="turret" and position.distance_to(game.player.position)>2200):
  expire();return
 if kind=="turret":
  if is_instance_valid(owner_actor) and owner_actor.dead:expire();return
  if not is_instance_valid(owner_actor) and engineer_id=="":expire();return
 elif kind in ["guard","electric","car"] and (not is_instance_valid(owner_actor) or owner_actor.dead):
  if kind=="car":stage=2
  else:expire();return
 if kind in ["fireball","giant_axe","repentance","blue_fire","seismic","depression","burrow_fx"]:
  boss_effect(dt);queue_redraw();return
 var current_target=victim()
 var peaceful=not is_instance_valid(owner_actor) or not is_instance_valid(current_target) or (is_instance_valid(owner_actor) and not boss_enemy(current_target))
 match kind:
  "fire":
   if tick<=0:
    tick=B.FIRE_TICK
    area_damage(B.FIRE_DAMAGE)
    game.atmosphere.flash(position,Color("ff7b36"),.2,.6)
    game.burst(position+Vector2(randf_range(-25,25),0),Color("ffb346"),3)
  "strike","shell":
   if age>=delay and not impacted:
    impacted=true
    area_damage(30 if kind=="strike" else 10)
    game.explode(position);game.sound.play_sfx("orbital" if kind=="strike" else "explosion")
    game.fields.spawn("fire",position,owner_actor)
  "turret":
   if position.distance_to(game.player.position)>B.TURRET_ABANDON_RANGE:
    var occupied=not peaceful and current_target.position.distance_to(position)<B.TURRET_RANGE and game.line_clear(position,current_target.position)
    inactive_for=0.0 if occupied else inactive_for+dt
   else:inactive_for=0.0
   if inactive_for>=B.TURRET_ABANDON_TIME:expire();return
   if tick<=0 and age>1 and not peaceful:
    tick=2.7
    if game.line_clear(position,current_target.position) and game.clear_fire_lane(owner_actor,position,current_target.position,current_target) and position.distance_to(current_target.position)<B.TURRET_RANGE:
     target=current_target.position
     var shell=game.fields.spawn("shell",target,owner_actor)
     if shell:shell.start=position
     game.sound.play_sfx("turret")
   if is_instance_valid(current_target):direction=(current_target.position-position).normalized()
   visual.scale=Vector2.ONE*(56.0/visual.texture.get_width())*minf(1,age)
  "guard":
   if not is_instance_valid(subject) or subject.dead:expire();return
   var delta=subject.position-position
   direction=delta.normalized()
   position+=delta.limit_length(210*dt)
   if delta.length()<24:
    subject.shield_time=6;game.sound.play_sfx("shield");expire();return
  "electric":
   if peaceful:return
   var delta=current_target.position-position
   direction=delta.normalized()
   if delta.length()>58:
    position+=navigation.direction(game,position,current_target.position,dt)*190*dt
   elif tick<=0 and Contact.clear(game,position,current_target.position):
    tick=1.5
    if Contact.apply(owner_actor,current_target,5):current_target.slow_time=1.2
    game.burst(current_target.position,Color("85ecff"),14);game.sound.play_sfx("electric")
  "car":update_car(dt)
 if visual and kind in ["guard","electric"]:
  visual.position.y=sin(age*12)*3
  visual.rotation=direction.angle()+PI/2+sin(age*7)*.03
 if visual and kind=="car":
  visual.rotation=direction.angle()+PI/2
  visual.position.y=sin(age*38)*.7
 queue_redraw()
func update_car(dt):
 if route.is_empty():queue_free();return
 if age<.9+wave_slot*1.5:return
 if stage==1:
  if tick>0:return
  stage=2;route_index=2
 if route_index>=route.size():queue_free();return
 var goal=route[route_index]
 var delta=goal-position
 direction=delta.normalized()
 if delta.length()<12:
  route_index+=1
  if route_index==2 and not deployed and stage!=2:
   deployed=true;stage=1;tick=1.1
   for i in range(4):
    var pos=position+Vector2(-65 if i<2 else 65,-65 if i%2==0 else 65)
    if game.level.blocked(pos,20):pos=game.fields.free_position(pos,24)
    if pos==Vector2.ZERO or game.level.enemy_count()>=B.ENEMY_CAP:continue
    var enemy=game.create_enemy("engineer",pos)
    enemy.alerted=true;enemy.last_seen=owner_actor.last_seen;enemy.home_cell=Vector2i(pos/800)
    game.level.active_enemies.append(enemy)
    game.pursuit.register(enemy,"reinforcement-"+str(get_instance_id()))
    game.fields.reinforcements.append(enemy)
   game.sound.play_sfx("radio")
  return
 var next=position+direction*minf(delta.length(),400*dt)
 vehicle_contacts.sweep(game,self,position,next,Vector2(60,112),direction.angle()+PI/2,dt)
 position=next
 if tick<=0:
  tick=.13;game.smoke(position-direction*68)
func _draw():
 if kind in ["fireball","giant_axe","repentance","blue_fire","seismic","depression","burrow_fx"]:
  draw_boss_effect();return
 match kind:
  "fire":
   draw_circle(Vector2.ZERO,radius,Color(.12,.08,.05,.45))
   var tex=game.assets.get_texture("fx_fire")
   if tex:
    for i in range(4):
     var p=Vector2.from_angle(i*2.4)*sqrt(float(i)/4)*radius*.55
     var size=42+sin(age*13+i)*5
     draw_texture_rect(tex,Rect2(p-Vector2(size,size)*.5,Vector2(size,size)),false)
  "strike","shell":
   if age<delay:
    var t=age/delay
    draw_circle(Vector2.ZERO,radius,Color(1,.22,.10,.1+t*.12))
    draw_arc(Vector2.ZERO,radius,0,TAU,36,Color("ffb062"),2)
    draw_arc(Vector2.ZERO,radius*(1-t),0,TAU,32,Color("fff2b1"),2)
    draw_line(Vector2(-radius,0),Vector2(radius,0),Color("ff735b"),2)
    if kind=="shell":
     var p=(start-position).lerp(Vector2.ZERO,t)+Vector2(0,-sin(t*PI)*90)
     var tex=game.assets.get_texture("turret_shell")
     if tex:draw_texture_rect(tex,Rect2(p-Vector2(16,16),Vector2(32,32)),false)
   elif kind=="strike" and age<delay+.3:
    draw_line(Vector2(0,-1300),Vector2.ZERO,Color(.7,.9,1,.8),14)
    draw_line(Vector2(0,-1300),Vector2.ZERO,Color.WHITE,4)
  "shield":
   var alpha=minf(1,minf(age*3,(lifetime-age)*2))
   draw_circle(Vector2.ZERO,radius,Color(.2,.6,1,.12*alpha))
   for i in range(12):
    var a=i*TAU/12
    draw_line(Vector2.from_angle(a)*radius,Vector2.from_angle(a+TAU/12)*radius,Color(.35,.8,1,.8*alpha),3)
   draw_arc(Vector2.ZERO,radius-8,age,age+PI,32,Color(.7,.9,1,alpha),2)
  "turret":
   if visual and visual.texture:
    draw_set_transform(Vector2.ZERO,direction.angle()+PI/2)
    var tex=game.assets.get_texture("turret_gun")
    if tex:draw_texture_rect(tex,Rect2(-34,-44,68,68),false)
    draw_set_transform(Vector2.ZERO)
   if hp<48:draw_line(Vector2(-20,-30),Vector2(-20+40*hp/48.0,-30),Color("ffbb77"),3)
  "electric":
   if position.distance_to(game.player.position)<70 and tick>1.15:
    var p=game.player.position-position
    draw_polyline(PackedVector2Array([Vector2.ZERO,p*.3+Vector2(8,-8),p*.6-Vector2(7,5),p]),Color("9bf2ff"),3)
  "car":
   # Headlight beams and wheel wakes reinforce approaching vehicle direction.
   var front=direction*68
   var side=direction.orthogonal()*23
   for offset in [-side,side]:
    draw_colored_polygon(PackedVector2Array([front+offset,front+direction*130+offset+side*.8,front+direction*130+offset-side*.8]),Color(1,.94,.62,.13))
   if stage==0:
    var end=route[1]-position if route.size()>1 else Vector2.ZERO
    draw_line(Vector2.ZERO,end,Color(1,.55,.2,.22),5)
    draw_string(ThemeDB.fallback_font,Vector2(-65,-105),"CONVOY — CLEAR THE ROAD",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("ffd394"))

func _exit_tree():
 if kind=="turret" and is_instance_valid(game) and is_instance_valid(game.level) and get_parent()==game.fields:game.level.nav_revision+=1

func victim():
 if is_instance_valid(owner_actor) and owner_actor.strategic_id!="":
  if is_instance_valid(owner_actor.combat_target) and not owner_actor.combat_target.dead and boss_enemy(owner_actor.combat_target):return owner_actor.combat_target
  var closest=INF;var chosen=null
  for a in [game.player]+game.combatants:
   if not is_instance_valid(a) or a.dead or not boss_enemy(a):continue
   var d=position.distance_squared_to(a.position)
   if d<closest:closest=d;chosen=a
  if chosen!=null:return chosen
 return game.player
func area_damage(amount):
 if not is_instance_valid(owner_actor):return
 for a in [game.player]+game.combatants:
  if not is_instance_valid(a) or a.dead or a.position.distance_to(position)>=radius:continue
  if not boss_enemy(a) or not Contact.clear(game,position,a.position):continue
  Contact.apply(owner_actor,a,amount)

 for structure in game.strategy.structures.values():
  if structure.position.distance_to(position)<radius+80 and is_instance_valid(owner_actor) and game.strategy.state.hostile(owner_actor.faction,game.strategy.state.territories[structure.territory_id].owner) and game.strategy.state.security.permits_hit(owner_actor.faction,owner_actor.position,owner_actor.operation_id,structure):structure.damage(amount)
 for base in game.strategy.bases.values():
  if base.global_position.distance_to(position)<radius+100 and is_instance_valid(owner_actor) and game.strategy.state.hostile(owner_actor.faction,game.strategy.state.territories[base.territory_id].owner) and game.strategy.state.security.permits_hit(owner_actor.faction,owner_actor.position,owner_actor.operation_id,base):base.damage(amount)

func boss_enemy(a)->bool:
 if not is_instance_valid(owner_actor):return false
 if a==owner_actor or (owner_actor.combat_target==game.player and a!=game.player):return false
 var s=game.strategy.state
 var wanted_combat:bool=a==game.player and owner_actor.get_meta("policing",false) and s.civic_law.encounter(owner_actor.faction).kind=="combat"
 var hostile=owner_actor.confused_time>0 or s.hostile(owner_actor.faction,a.faction) or (a==game.player and s.security.hostile_faction(owner_actor.faction)) or wanted_combat or (a==game.player and game.strategy.territorial_opponent(owner_actor))
 return hostile and s.security.permits_hit(owner_actor.faction,owner_actor.position,owner_actor.operation_id,a,game.strategy.battle.home_zone(owner_actor))
func boss_area(amount,slow=false):
 for a in [game.player]+game.combatants:
  if not is_instance_valid(a) or a.dead or not boss_enemy(a) or a.position.distance_to(position)>radius or not Contact.clear(game,position,a.position):continue
  if slow:
   if a.can_take_hit(0):a.slow_time=maxf(a.slow_time,.6)
  else:Contact.apply(owner_actor,a,amount)
func boss_effect(dt):
 if not is_instance_valid(owner_actor) or owner_actor.dead:expire();return
 if kind in ["fireball","giant_axe","repentance"]:
  var speed=340 if kind=="fireball" else 430 if kind=="giant_axe" else 270
  var next=position+direction*speed*dt
  var hit=Contact.ray(game,position,next,7,owner_actor.get_rid())
  if not hit.is_empty():
   position=hit.position;var a=hit.collider
   if a.has_meta("field_object"):a=a.get_meta("field_object")
   if a==game.player or a in game.combatants:
    if not boss_enemy(a):expire();return
   elif not game.strategy.state.security.permits_hit(owner_actor.faction,owner_actor.position,owner_actor.operation_id,a):expire();return
   if a.has_method("damage"):
    if Contact.apply(owner_actor,a,45 if kind=="fireball" else 60 if kind=="giant_axe" else 12) and kind=="repentance" and a.get("confused_time")!=null:a.confused_time=4.0
   if kind=="fireball":game.fields.spawn("blue_fire",position,owner_actor)
   expire();return
  position=next
  if kind=="fireball" and tick<=0:tick=.18;game.fields.spawn("blue_fire",position,owner_actor)
 elif kind=="blue_fire" and tick<=0:tick=.6;boss_area(8)
 elif kind=="depression" and tick<=0:tick=.25;boss_area(0,true)
 elif kind=="seismic" and age>=delay and not impacted:impacted=true;boss_area(70);game.burst(position,Color("d5ba91"),30)
func draw_boss_effect():
 var name={"fireball":"fx_blue_fire","blue_fire":"fx_blue_fire","giant_axe":"projectile_axe","repentance":"fx_repentance","seismic":"fx_seismic","burrow_fx":"fx_burrow","depression":"fx_repentance"}[kind]
 var tex=game.assets.get_texture(name);var size=radius*2
 if kind=="giant_axe":size=120;draw_set_transform(Vector2.ZERO,age*11)
 if kind=="depression":
  draw_circle(Vector2.ZERO,radius,Color(.35,.12,.5,.16));draw_arc(Vector2.ZERO,radius,0,TAU,64,Color(.65,.35,.9,.6),3);size=90
 if kind=="seismic":
  if age<delay:draw_arc(Vector2.ZERO,radius,0,TAU,64,Color("ffc891"),3);size=radius*2*age/delay
  else:size=radius*2*clampf((age-delay)/.4,0,1)
 if tex:draw_texture_rect(tex,Rect2(-Vector2.ONE*size*.5,Vector2.ONE*size),false,Color(1,1,1,clampf((lifetime-age)*2,0,1)))
 draw_set_transform(Vector2.ZERO)
