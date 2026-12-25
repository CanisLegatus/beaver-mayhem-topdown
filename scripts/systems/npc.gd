extends Node2D
const Proportions=preload("res://scripts/visual/actor_proportions.gd")
const Octants=preload("res://scripts/visual/octant_art.gd")
var octants:=Octants.new()
var octant_position:=Vector2.INF
const Vitals=preload("res://scripts/combat/civilian_vitals.gd")
const Contact=preload("res://scripts/combat/contact.gd")
var street_vitals:Dictionary={}
var pending_attacker:=""
var case_id=""
var kind="trump"
var game
var frames=[]
var visual:Sprite2D
var age=0.0
var talking=false
var walking=false
var role="merchant"
var room
var home=Vector2.ZERO
var roam_target=Vector2.ZERO
var roam_clock=0.0
var _visual_anchor_texture:Texture2D
var _visual_size:=1.0
var identity="keeper"
var activity="Rest"
var routine_step=0
var routine_clock=0.0
var fear_clock=0.0
var route_clock=0.0
var walk_direction=Vector2.ZERO
var navigation=preload("res://scripts/world/agent_route.gd").new()
var afraid=false
var lod_clock=0.0
var lod_dt=0.0
var lod_virtual=false
var street_destination=Vector2.INF
var street_portals=PackedVector2Array()
var street_index=0
var street_retry=0.0
var schedule_time=-INF
var scheduled_target=Vector2.ZERO
var scheduled_home=""
var scheduled_work=""
var schedule_plan={}
var shelter_source=Vector2.INF
var shelter_retry=0.0
var shelter_revision=-1
var shelter_group={}
var shelter_branch=false
var shelter_opening_until=0.0
var last_draw_activity=""
var last_draw_near=false
func setup(g,type:String,pos:Vector2):
 game=g;kind=type;identity=type;position=pos;octant_position=pos;z_index=80
 for i in range(3):
  var path="res://assets/"+kind+"_"+str(i)+".png"
  if ResourceLoader.exists(path):frames.append(game.assets.get_texture(kind+"_"+str(i)))
 visual=Sprite2D.new()
 if not frames.is_empty():
  visual.texture=frames[0];_update_visual_size()
 add_child(visual)
 if Octants.animated(identity):octants.render_sprite(visual,identity,Proportions.CIVILIAN)
func _update_visual_size()->void:
 if visual.texture==null or visual.texture==_visual_anchor_texture:return
 _visual_anchor_texture=visual.texture
 _visual_size=Proportions.fit(visual.texture,Proportions.CIVILIAN)
 visual.offset=Proportions.center(visual.texture)
 visual.scale=Vector2.ONE*_visual_size

func _process(dt):
 var timings=game.perf_timings
 var started=Time.get_ticks_usec() if timings else 0
 _civilian_step(dt)
 if timings:timings.record("civilian",started)

func _civilian_step(dt):
 if not game.simulating() and game.mode!="cutscene" or is_queued_for_deletion() or not game.world.is_ancestor_of(self):return
 var distance=position.distance_to(game.player.position)
 lod_clock-=dt;lod_dt+=dt
 if case_id!="" and game.level.model.investigation.people.has(case_id):
  var persistent=game.level.model.investigation.people[case_id]
  if not persistent.alive:visible=false;return
  if distance>preload("res://scripts/strategy/war_balance.gd").MID_RADIUS:
   persistent.physical=false;lod_virtual=true;position=persistent.position;visible=false;return
  visible=true;persistent.physical=true
  if lod_virtual:
   position=persistent.position
   lod_virtual=false;street_destination=Vector2.INF;schedule_time=-INF;schedule_plan.clear()
   navigation.target=Vector2.INF;shelter_group={}
 if distance>preload("res://scripts/strategy/war_balance.gd").NEAR_RADIUS and lod_clock>0:return
 dt=lod_dt;lod_dt=0.0;lod_clock=.25
 age+=dt
 if case_id!="" and game.level.model.investigation.people.has(case_id):
  var person=game.level.model.investigation.people[case_id]
  if (role=="merchant")!=(person.get("service","")!=""):configure_person(person)
  if person.has("civil_route"):person.erase("civil_route")
  if not talking:street_routine(person,dt)
  var investigation=game.level.model.investigation
  investigation.move_person(person,position);person.cell=Vector2i(position/800);person.district=investigation.district(person.cell)
  var residence_id:String=schedule_plan.get("residence_destination","")
  if not talking and not afraid and residence_id!="" and is_instance_valid(game.strategy):
   if game.level.model.civilians.enter_residence(person,residence_id,position):
    # Disable the outdoor body immediately; the room gets the very same record.
    hide()
    for node in get_children():
     if node is CollisionObject2D:
      node.set_deferred("collision_layer",0)
      node.set_deferred("collision_mask",0)
    for chunk in game.level.loaded.values():
     chunk.npcs.erase(self)
    queue_free()
    return
 elif is_instance_valid(room) and role!="merchant" and not talking:routine(dt)

 if Octants.animated(identity):
  octants.advance(position-octant_position if octant_position.is_finite() else Vector2.ZERO,dt,game.player.position-position,talking,Octants.stride_for(identity,Proportions.CIVILIAN))
  octant_position=position
  octants.render_sprite(visual,identity,Proportions.CIVILIAN)
  visual.position=Vector2.ZERO
 else:
  if frames.size()==3:
   visual.texture=frames[int(age*3)%3] if talking or activity in ["Work","Cook","Tend plants"] else frames[0]
   _update_visual_size()
   visual.scale=Vector2(1+sin(age*3)*.02,1-sin(age*3)*.02)*_visual_size
  visual.rotation=sin(age*12)*.07 if walking else sin(age*4)*.06 if activity in ["Work","Cook","Tend plants"] else -.08 if activity=="Rest" else 0
  visual.position.y=sin(age*12)*2 if walking else 0
 var near=position.distance_squared_to(game.player.position)<140.0*140.0
 if last_draw_activity!=activity or last_draw_near!=near:
  last_draw_activity=activity
  last_draw_near=near
  queue_redraw()

func _draw():
 if activity=="Read" and role!="merchant":
  var paper=game.assets.get_texture("projectile_blueprint")
  if paper:draw_texture_rect(paper,Rect2(-12,4,24,24),false)
 draw_circle(Vector2(0,14),20,Color(0,0,0,.25))
 if role!="merchant" and is_instance_valid(room):
  draw_string(ThemeDB.fallback_font,Vector2(-30,-44),activity.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("c5c69b"))
 if is_instance_valid(game.player) and position.distance_to(game.player.position)<140:
  if activity=="Off duty" and walking:
   draw_string_outline(ThemeDB.fallback_font,Vector2(-30,-40),"Уходит домой",HORIZONTAL_ALIGNMENT_LEFT,-1,12,4,Color("#1a2424"))
   draw_string(ThemeDB.fallback_font,Vector2(-30,-40),"Уходит домой",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#d9c897"))
  draw_string(ThemeDB.fallback_font,Vector2(-30,-57),(game.level.model.investigation.people[case_id].name if case_id!="" else "E / TALK" if role=="merchant" or kind=="trump" else "E / GREET"),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("f6d58d"))

func set_art(art_identity:String):
 identity=art_identity
 visual.flip_h=false
 visual.rotation=0.
 frames.clear()
 for i in range(3):
  var texture=game.assets.get_texture(art_identity+"_"+str(i))
  if texture:frames.append(texture)
 if frames.is_empty():
  var texture=game.assets.get_texture(art_identity)
  if texture:frames=[texture,texture,texture]
 if not frames.is_empty():
  visual.texture=frames[0];_update_visual_size()
 if Octants.animated(identity):octants.render_sprite(visual,identity,Proportions.CIVILIAN)

func routine(dt):
 if not is_instance_valid(room):return
 fear_clock-=dt;routine_clock-=dt;route_clock-=dt
 if fear_clock<=0:
  fear_clock=.6;afraid=false
  var threat=Vector2.ZERO
  for actor in game.combatants:
   if is_instance_valid(actor) and not actor.dead and actor.alerted and actor.position.distance_to(position)<300:threat=actor.position;afraid=true;break
  if not afraid:
   for shot in game.shots.get_children():
    if shot.position.distance_to(position)<180:threat=shot.position;afraid=true;break
  if afraid:
   activity="Shelter";var best=-INF
   for candidate in room.resident_positions:
    var p=room.position+candidate
    if room.blocked(p,18):continue
    var score=p.distance_to(threat)-p.distance_to(home)*.2
    if score>best:best=score;roam_target=p
 if not afraid and routine_clock<=0:
  routine_step+=1;routine_clock=4.0+fmod(home.x+home.y+routine_step,4.0)
  var tasks=["Walk","Work","Rest"] if identity=="worker" else ["Walk","Cook","Rest"] if identity=="npc_cook" else ["Walk","Tend plants","Rest"] if identity=="npc_farmer" else ["Walk","Read","Rest"]
  activity=tasks[routine_step%tasks.size()]
  if not room.resident_positions.is_empty():
   var index=posmod(int(home.x+home.y)+routine_step*7,room.resident_positions.size())
   roam_target=room.position+room.resident_positions[index]
 walking=position.distance_to(roam_target)>8
 if walking:
  walk_direction=navigation.direction(game,position,roam_target,dt)
  var next=position+walk_direction*dt*(46 if afraid else 25)
  if room.contains_floor(next) and not game.level.blocked(next,18):position=next
 if not walking and activity=="Walk":activity="Rest"
func street_routine(person,dt):
 if not is_instance_valid(game.strategy):return
 var s=game.strategy.state;var streets=s.streets;var zone=s.key(Vector2i(position/800))
 fear_clock-=dt
 shelter_retry-=dt
 var t=s.territories[zone]
 var threat:Vector2=t.get("shot_position",position)
 if t.get("shot_until",0)>s.time and position.distance_squared_to(threat)<650.0*650.0:
  fear_clock=7.0
  if not afraid:shelter_opening_until=game.elapsed+game.strategy.panic.LEADER_HEAD_START
  if not afraid or (shelter_retry<=0 and (shelter_source.distance_squared_to(threat)>120.0*120.0 or shelter_revision!=game.level.nav_revision or roam_target.distance_squared_to(threat)<650.0*650.0)):
   choose_shelter(streets,zone,threat,t.shot_until,s.time)
 var was_afraid=afraid
 afraid=fear_clock>0
 if not afraid:
  if was_afraid:shelter_group={}
  if was_afraid or schedule_time!=s.time or scheduled_home!=person.get("home_building","") or scheduled_work!=person.get("workplace",""):
   scheduled_target=game.level.model.civilians.world_goal(person,s,schedule_plan)
   schedule_time=s.time
   scheduled_home=person.get("home_building","")
   scheduled_work=person.get("workplace","")
  roam_target=scheduled_target
 var goal=roam_target
 var shared=false
 if afraid:
  street_destination=Vector2.INF
  if not shelter_group.is_empty() and not shelter_branch and shelter_revision==game.level.nav_revision:
   var anchor:Vector2=shelter_group.anchor
   if goal!=anchor and position.distance_squared_to(anchor)<=game.strategy.panic.BRANCH_RADIUS*game.strategy.panic.BRANCH_RADIUS and game.level.planner.clear_body(game.level,position,goal):
    shelter_branch=true;navigation.target=Vector2.INF
   else:
    goal=anchor;shared=true
 else:goal=scheduled_waypoint(roam_target)
 person["fleeing"]=afraid
 activity="Shelter" if afraid else person.get("task","Walk")
 if not afraid and role=="merchant" and activity in ["Home","Going home"] and game.level.model.civilians.is_managed_staff(person):
  var city=game.level.model.civilians
  if position.distance_to(city.door(city.buildings[person.workplace]))<220.0:activity="Off duty"
 var at_goal=position.distance_squared_to(goal)<=64.0
 if shared and not at_goal:game.strategy.panic.reuse(game.level,navigation,position,goal,shelter_group)
 var wait_for_corridor=shared and game.strategy.panic.waits_for_route(game.level,shelter_group,case_id)
 var dir=Vector2.ZERO if at_goal or wait_for_corridor else navigation.direction(game,position,goal,dt)
 if shared and not wait_for_corridor:game.strategy.panic.remember(game.level,navigation,shelter_group)
 if afraid and not at_goal and dir.is_zero_approx() and game.elapsed<shelter_opening_until:
  dir=game.strategy.panic.opening_step(game.level,position,goal,shelter_source)
 var travel=game.strategy.traffic.pedestrian(case_id,position,dir*(150 if afraid else 42+posmod(case_id.hash(),18)),dt)
 walk_direction=travel.normalized();walking=travel.length()>1
 var next=position+(travel if at_goal else travel.limit_length(position.distance_to(goal)/maxf(.001,dt)))*dt
 street_retry=maxf(0,street_retry-dt)
 if next==position and at_goal:return
 var blocked=game.level.blocked(next,18)
 if not blocked:position=next
 if street_retry<=0 and (blocked or (dir.is_zero_approx() and position.distance_to(goal)>10)):
  navigation.target=Vector2.INF
  street_retry=.35

func choose_shelter(streets,zone,threat:Vector2,until:float,now:float):
 shelter_source=threat
 shelter_retry=.45
 shelter_revision=game.level.nav_revision
 var previous_group=shelter_group
 var previous_branch=shelter_branch
 shelter_group={};shelter_branch=false
 if zone!="frontier":
  var outdoors=game.level.model.civilians.building_at(position).is_empty()
  var plan=game.strategy.panic.assign(game.level,streets,zone,threat,now,until,position,case_id,outdoors)
  if plan.goal.is_finite():
   if roam_target!=plan.goal or not afraid:navigation.target=Vector2.INF
   shelter_branch=previous_branch and is_same(previous_group,plan.group) and roam_target==plan.goal
   roam_target=plan.goal;shelter_group=plan.group
  return
 var best=-INF
 var shelters=[position+(position-threat).normalized()*220,position+Vector2(150,0),position-Vector2(150,0),position+Vector2(0,-150)]
 for point in shelters:
  var distance=position.distance_squared_to(point)
  if distance>1000.0*1000.0 or not game.level.loaded.has(Vector2i(point/800)):continue
  var score=point.distance_to(threat)-sqrt(distance)*.25
  if score<=best or game.level.blocked(point,18):continue
  best=score
  roam_target=point

func scheduled_waypoint(destination:Vector2)->Vector2:
 if street_destination.distance_to(destination)>10:
  var city=game.level.model.civilians
  var route=city.doorway_route(position,destination)
  street_portals=route.exit
  if role=="merchant" and not city.market_post.is_empty():
   var p:Dictionary=game.level.model.investigation.people.get(case_id,{})
   street_portals.append_array(city.market_waypoints(p,game.strategy.state,position,destination))
  street_portals.append_array(route.entry)
  street_index=0
  street_destination=destination
  navigation.target=Vector2.INF
 while street_index<street_portals.size() and position.distance_to(street_portals[street_index])<=9:
  street_index+=1
  navigation.target=Vector2.INF
 return street_portals[street_index] if street_index<street_portals.size() else destination

func _exit_tree():
 if case_id!="" and is_instance_valid(game) and is_instance_valid(game.level) and game.level.model.investigation.people.has(case_id):
  game.level.model.investigation.people[case_id].physical=false
func dialogue()->String:
 if afraid:return "Keep away from the windows. They're chasing someone outside!"
 return {"worker":"I mend tools here. If engines approach, leave the road.","npc_cook":"Soup needs patience. Those patrols have none.","npc_farmer":"I tend the seedlings. Patrols follow the paths between our houses.","resident":"I was reading. The noise outside makes it hard to concentrate."}.get(identity,"Good evening, traveller.")

func enable_passer_hits()->void:
 # An area is a projectile target, not a solid object in a foot traffic lane.
 if not street_vitals.is_empty():return
 street_vitals={"alive":true}
 var hurt:=Area2D.new();hurt.name="CivilianHurtbox"
 hurt.collision_layer=Contact.ENEMY_HURT;hurt.collision_mask=0
 hurt.monitoring=false;hurt.monitorable=false;hurt.set_meta("civilian",self)
 var body:=CollisionShape2D.new();var circle:=CircleShape2D.new();circle.radius=17.
 body.shape=circle;hurt.add_child(body);add_child(hurt)

func vitality()->Dictionary:
 if not case_id.is_empty() and is_instance_valid(game.level):
  return game.level.model.investigation.people.get(case_id,{})
 return street_vitals

func targetable()->bool:
 if not is_inside_tree() or not is_visible_in_tree() or is_queued_for_deletion():return false
 var record:=vitality()
 return not record.is_empty() and Vitals.alive(record)

func can_take_hit(amount:int)->bool:return amount>0 and targetable()

func record_attacker(allegiance):pending_attacker=str(allegiance)

func damage(amount:int)->void:
 var attacker:=pending_attacker;pending_attacker=""
 if not can_take_hit(amount):return
 var record:=vitality()
 var result:=Vitals.hit(record,amount)
 if not result.killed:return
 var state=game.strategy.state
 var data=game.level.model.investigation
 if not case_id.is_empty():data.civilian_lost(case_id,record,state.time)
 if attacker=="player":
  var jurisdiction:String=state.key(Vector2i((position/800.).floor()))
  if not game.record_civic_offense(self,jurisdiction,"murder"):
   state.aggression(state.territories[jurisdiction].owner)
 for chunk in game.level.loaded.values():chunk.npcs.erase(self)
 hide()
 game.burst(position,Color("bdae77"),8)
 queue_free()

func configure_person(p):
 schedule_time=-INF
 last_draw_activity=""
 role="merchant" if p.get("service","")!="" else "witness"
 if role=="merchant":set_meta("shop_type",p.service)
 var model=game.level.model
 var origin:Vector2i=p.get("home_cell",p.cell)
 # A vendor belongs to the settlement of their shop, not to the house
 # the schedule assigned to them (which can be across the border).
 if role=="merchant":
  var shop:Dictionary=model.civilians.buildings.get(p.get("workplace",""),{})
  if not shop.is_empty():origin=Vector2i((shop.rect.get_center()/800.0).floor())
 var home_chunk:Dictionary=model.chunks.get(origin,{})
 var pilot=preload("res://scripts/world/district_frontier_preview.gd")
 var district=pilot.active_theme(game,home_chunk)
 var variant=posmod(p.id.hash(),2)
 # Startup publishes nearby chunks before Strategy exists. Regional art is
 # immutable map data and must never depend on that initialization order.
 # The occupation overlay alone depends on current strategy.
 if home_chunk.has("regional_style"):
  var occupied=is_instance_valid(game.strategy) and game.strategy.state.has_outcast_occupation(model.province(origin))
  if occupied:set_art("district_outcast/"+("resident" if variant==0 else "resident_seer"))
  else:apply_regional_art(home_chunk.regional_style,p,variant)
  visual.modulate=Color.WHITE
  return
 if district in pilot.THEMES and (p.id.begins_with("citizen-") or district=="neutral"):
  var art=pilot.texture(district,"resident")
  if district=="neutral" and home_chunk.has("old_hamlet"):
   art="district_hamlet/"+("stepan" if p.id.ends_with("-1") else "agafya")
  if district=="outcast" and home_chunk.has("outcast_site"):
   art="district_outcast/"+("resident" if variant==0 else "resident_seer")
  if game.assets.get_texture(art):
   set_art(art)
   visual.modulate=Color.WHITE
   return
 var f=p.get("faction","beaver")
 if f=="neutral":apply_regional_art(f,p,variant)
 else:set_art("civilian_cook" if f=="beaver" and p.get("service","")=="tavern" else "civilian_worker" if f=="redneck" and p.get("service","")=="workshop" else "civilian_"+f)
 visual.modulate=Color(1.0,.95+posmod(p.id.hash(),6)*.01,.92+posmod(p.id.hash(),8)*.01)

func apply_regional_art(region:String,p:Dictionary,variant:int):
 var service:String=p.get("service","")
 match region:
  "neutral":set_art("district_hamlet/"+("stepan" if variant==0 else "agafya"))
  "beaver":set_art("civilian_cook" if service=="tavern" else "district_frontier/beaver_resident")
  "redneck":set_art("civilian_worker" if service=="workshop" else "civilian_redneck")
  "spacex":set_art("civilian_spacex")
