extends SceneTree
## Actual procedural crowd and native mouse → actor → log → collision.
## godot --headless --path . --fixed-fps 60 -s tests/civilian_street_projectile.gd -- --district-world --seed=42
const Game=preload("res://scripts/game.gd")
const Vitals=preload("res://scripts/combat/civilian_vitals.gd")
const Contact=preload("res://scripts/combat/contact.gd")
var g
var passed:=0
var failed:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,msg:String)->bool:
 if ok:passed+=1
 else:failed+=1;printerr("FAIL Street projectile: ",msg)
 return ok
func frames(n:int)->void:
 for i in n:await physics_frame
func aim_at(world:Vector2)->Vector2:
 return g.player.get_global_transform_with_canvas()*(g.player.position.direction_to(world)*150.)
func mouse(world:Vector2,down:bool)->void:
 var point:=aim_at(world)
 if down:
  var motion:=InputEventMouseMotion.new();motion.position=point;root.push_input(motion)
 var mb:=InputEventMouseButton.new()
 mb.button_index=MOUSE_BUTTON_LEFT;mb.pressed=down;mb.position=point
 root.push_input(mb)
func cooldown()->void:
 for i in 60:
  if g.player.cooldown<=0.:return
  await physics_frame
func fire(target:Vector2,override:int=0):
 var known:Array=g.shots.get_children()
 await cooldown()
 mouse(target,true)
 var shot=null
 for i in 4:
  await physics_frame
  for candidate in g.shots.get_children():
   if candidate.friendly and candidate not in known:shot=candidate;break
  if is_instance_valid(shot):break
 if is_instance_valid(shot) and override>0:shot.damage_override=override
 mouse(target,false)
 return shot
func place(position:Vector2)->void:
 g.player.position=position
 g.level.stream_at(position,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 await frames(4)
func probe(target:Node2D,through_wall:bool,state)->Vector2:
 var aim:=target.position
 var zone:String=state.key(Vector2i((aim/800.).floor()))
 for radius:float in [118.,145.,169.,195.,222.]:
  for i in 40:
   var p:=aim+Vector2.from_angle(float(i)*TAU/40.)*radius
   if state.key(Vector2i((p/800.).floor()))!=zone or g.level.blocked(p,24.):continue
   if not g.level.loaded.has(Vector2i((p/800.).floor())):continue
   var hit:=Contact.ray(g,p,aim,7,g.player.get_rid())
   if hit.is_empty():continue
   var collider=hit.collider
   if through_wall:
    if collider is StaticBody2D and collider.collision_layer==1 and p.distance_to(hit.position)>37.:return p
   elif collider.has_meta("civilian") and collider.get_meta("civilian")==target:
    return p
 return Vector2.INF
func _run()->void:
 root.size=Vector2i(960,540);root.content_scale_size=root.size
 var typed:Dictionary={"alive":true}
 check(not Vitals.hit(typed,0).accepted and Vitals.hp(typed)==Vitals.FULL_HP,"zero-damage probe changes nothing")
 check(Vitals.hit(typed,Vitals.FULL_HP-1).hp==1 and Vitals.alive(typed),"shared HP holds a survivor at 1")
 check(Vitals.hit(typed,1).killed and not Vitals.hit(typed,1).accepted,"shared death transition is accepted only once")
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8 or g.world_seed!=42:g.start_level(42,8)
 g.resume()
 g.sound.muted=true
 var crowd=g.strategy.local_crowd
 var city=g.level.model.civilians
 var people:Dictionary=g.level.model.investigation.people
 var residents:=people.values().filter(func(row):return city.nominal_household(row) and g.level.model.province(row.get("home_cell",row.cell))=="zone-4-3")
 g.strategy.state.time=50.
 var choose:Vector2=city.door(city.buildings[residents[0].home_building])
 await place(choose)
 var state=g.strategy.state
 var area=state.territories[state.key(Vector2i(choose/800.))]
 area.population_density=1.0
 var view:=Rect2(choose-Vector2(350,240),Vector2(700,480))
 for j in 55:crowd.maintain(choose,view)
 crowd.set_process(false) # Keep the actual, engine-generated targets still during collision A/B.
 g.strategy.set_process(false)
 for actor in g.combatants:actor.set_physics_process(false)
 await frames(4)
 check(crowd.people.size()>=4,"real lightweight procedural citizens spawned outdoors")
 var victim:Node2D=null
 var clear:=Vector2.INF
 var blocked:=Vector2.INF
 for row in crowd.people:
  var actor:Node2D=row.actor
  var sight:=probe(actor,false,state)
  var wall:=probe(actor,true,state)
  if sight.is_finite() and wall.is_finite():
   victim=actor;clear=sight;blocked=wall;break
 if not check(is_instance_valid(victim),"same native passer admits a clear ray and a wall-protected position"):g.queue_free();quit(1);return
 var spawn_id:=victim.get_instance_id()
 var victim_pos:=victim.position
 var zone:String=state.key(Vector2i((victim_pos/800.).floor()))
 if not check(zone!="frontier","victim is in a policed jurisdiction rather than unpoliced frontier"):g.queue_free();quit(1);return
 var owner:String=state.territories[zone].owner
 var law_before:int=state.civic_law.level(owner)
 var reputation:int=state.reputation[owner]
 var standing_record:Dictionary=victim.vitality()
 await place(blocked)
 var wall_shot=await fire(victim_pos)
 check(is_instance_valid(wall_shot),"real mouse input creates a live shot even with a distant wall ahead")
 await frames(18)
 check(is_instance_valid(victim) and Vitals.hp(standing_record)==Vitals.FULL_HP and state.civic_law.level(owner)==law_before,"wall blocks native log, no damage or offense")
 await place(clear)
 var partial=await fire(victim_pos,Vitals.FULL_HP-1)
 check(is_instance_valid(partial),"same gameplay input launches the partial-damage fixture")
 await frames(20)
 check(is_instance_valid(victim) and victim.get_instance_id()==spawn_id and Vitals.hp(standing_record)==1 and Vitals.alive(standing_record),"moving native log visibly connects with the real passer and leaves 1 HP")
 check(state.civic_law.level(owner)==law_before,"a surviving civilian does not report a murder")
 var full=await fire(victim_pos)
 check(is_instance_valid(full),"ordinary-strength second log launched")
 await frames(24)
 check(not Vitals.alive(standing_record) and not is_instance_valid(victim),"zero HP kills the actual world instance")
 check(state.civic_law.level(owner)==law_before+2 and state.reputation[owner]==reputation-25,"same death raises exactly one murder case with its original severity")
 await fire(victim_pos)
 await frames(12)
 check(state.civic_law.level(owner)==law_before+2 and state.reputation[owner]==reputation-25,"empty former contact cannot generate a duplicate warrant or penalty")
 var civilians:Dictionary=g.level.model.investigation.people
 check(not civilians.has(str(spawn_id)),"anonymous passer never created another strategic resident")
 print("Street civilians: ",passed,"/",passed+failed," zone=",zone," actor=",spawn_id," HP=0 warrant=",state.civic_law.level(owner))
 g.queue_free()
 await frames(2)
 quit(1 if failed>0 else 0)
