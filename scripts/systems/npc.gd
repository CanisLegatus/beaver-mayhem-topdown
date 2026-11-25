extends Node2D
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
var art_size=80.0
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
func setup(g,type:String,pos:Vector2):
 game=g;kind=type;position=pos;z_index=80
 for i in range(3):
  var path="res://assets/"+kind+"_"+str(i)+".png"
  if ResourceLoader.exists(path):frames.append(game.assets.get_texture(kind+"_"+str(i)))
 visual=Sprite2D.new()
 if not frames.is_empty():
  visual.texture=frames[0];visual.scale=Vector2.ONE*(art_size/maxi(visual.texture.get_width(),visual.texture.get_height()));visual.scale=Vector2.ONE*(art_size/maxi(visual.texture.get_width(),visual.texture.get_height()))
 add_child(visual)
func _process(dt):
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
   lod_virtual=false;street_destination=Vector2.INF
   navigation.target=Vector2.INF
 if distance>preload("res://scripts/strategy/war_balance.gd").NEAR_RADIUS and lod_clock>0:return
 dt=lod_dt;lod_dt=0.0;lod_clock=.25
 age+=dt
 if case_id!="" and game.level.model.investigation.people.has(case_id):
  var person=game.level.model.investigation.people[case_id]
  if (role=="merchant")!=(person.get("service","")!=""):configure_person(person)
  if person.has("civil_route"):person.erase("civil_route")
  if not talking:street_routine(person,dt)
  person.position=position;person.cell=Vector2i(position/800);person.district=game.level.model.investigation.district(person.cell)
 elif is_instance_valid(room) and role!="merchant" and not talking:routine(dt)

 if frames.size()==3:
  visual.texture=frames[int(age*3)%3] if talking or activity in ["Work","Cook","Tend plants"] else frames[0]
  visual.scale=Vector2(1+sin(age*3)*.02,1-sin(age*3)*.02)*(art_size/maxi(visual.texture.get_width(),visual.texture.get_height()))
 visual.rotation=sin(age*12)*.07 if walking else sin(age*4)*.06 if activity in ["Work","Cook","Tend plants"] else -.08 if activity=="Rest" else 0
 visual.position.y=sin(age*12)*2 if walking else 0
 queue_redraw()
func _draw():
 if activity=="Read" and role!="merchant":
  var paper=game.assets.get_texture("projectile_blueprint")
  if paper:draw_texture_rect(paper,Rect2(-12,4,24,24),false)
 draw_circle(Vector2(0,14),20,Color(0,0,0,.25))
 if role!="merchant" and is_instance_valid(room):
  draw_string(ThemeDB.fallback_font,Vector2(-30,-44),activity.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("c5c69b"))
 if is_instance_valid(game.player) and position.distance_to(game.player.position)<140:
  draw_string(ThemeDB.fallback_font,Vector2(-30,-57),(game.level.model.investigation.people[case_id].name if case_id!="" else "E / TALK" if role=="merchant" or kind=="trump" else "E / GREET"),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("f6d58d"))

func set_art(art_identity:String):
 identity=art_identity
 frames.clear()
 for i in range(3):
  var texture=game.assets.get_texture(art_identity+"_"+str(i))
  if texture:frames.append(texture)
 if frames.is_empty():
  var texture=game.assets.get_texture(art_identity)
  if texture:frames=[texture,texture,texture]
 art_size=68.0
 if not frames.is_empty():
  visual.texture=frames[0];visual.scale=Vector2.ONE*(art_size/maxi(visual.texture.get_width(),visual.texture.get_height()))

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
 var t=s.territories[zone]
 if t.get("shot_until",0)>s.time and position.distance_to(t.get("shot_position",position))<650:
  fear_clock=7.0
  var threat=t.shot_position
  if not afraid or roam_target.distance_to(threat)<650:
   var best=-INF
   var shelters=streets.tour(zone) if zone!="frontier" else [position+(position-threat).normalized()*220,position+Vector2(150,0),position-Vector2(150,0),position+Vector2(0,-150)]
   for point in shelters:
    if not game.level.loaded.has(Vector2i(point/800)) or game.level.blocked(point,18):continue
    var distance=position.distance_to(point)
    if distance>1000:continue
    var score=point.distance_to(threat)-distance*.25
    if score>best:best=score;roam_target=point
 afraid=fear_clock>0
 if not afraid:roam_target=game.level.model.civilians.goal(person,s)
 var goal=roam_target
 if afraid:street_destination=Vector2.INF
 else:goal=scheduled_waypoint(roam_target)
 person["fleeing"]=afraid
 activity="Shelter" if afraid else person.get("task","Walk")
 var dir=navigation.direction(game,position,goal,dt)
 walking=dir.length()>.1
 var travel=game.strategy.traffic.pedestrian(case_id,position,dir*(150 if afraid else 42+posmod(case_id.hash(),18)),dt)
 walk_direction=travel.normalized();walking=travel.length()>1
 var next=position+travel.limit_length(position.distance_to(goal)/maxf(.001,dt))*dt
 street_retry=maxf(0,street_retry-dt)
 var blocked=game.level.blocked(next,18)
 if not blocked:position=next
 if street_retry<=0 and (blocked or (dir.is_zero_approx() and position.distance_to(goal)>10)):
  navigation.target=Vector2.INF
  street_retry=.35

func scheduled_waypoint(destination:Vector2)->Vector2:
 if street_destination.distance_to(destination)>10:
  var route=game.level.model.civilians.doorway_route(position,destination)
  street_portals=route.exit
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

func damage(_amount):
 if case_id=="":return
 var data=game.level.model.investigation
 data.people[case_id].alive=false;data.people[case_id]["died_at"]=game.strategy.state.time
 data.record("lost-"+case_id,data.people[case_id].name+" is dead. Other witnesses and roadside documents remain available.","Source lost")
 for chunk in game.level.loaded.values():chunk.npcs.erase(self)
 game.burst(position,Color("bdae77"),8);queue_free()

func record_attacker(allegiance):
 if allegiance!="player" or case_id=="" or not is_instance_valid(game.strategy):return
 var person=game.level.model.investigation.people[case_id]
 game.strategy.state.aggression(game.strategy.state.territories[game.strategy.state.key(person.cell)].owner)

func configure_person(p):
 role="merchant" if p.get("service","")!="" else "witness"
 if role=="merchant":set_meta("shop_type",p.service)
 var f=p.get("faction","beaver")
 set_art("civilian_cook" if f=="beaver" and p.get("service","")=="tavern" else "civilian_worker" if f=="redneck" and p.get("service","")=="workshop" else "civilian_"+f)
 visual.modulate=Color(1.0,.95+posmod(p.id.hash(),6)*.01,.92+posmod(p.id.hash(),8)*.01)
