extends SceneTree
# Fixed V3 game; initialize a known combat warrant and one real Actor to make
# strengths observable without unrelated district casualties and traffic.
const Game=preload("res://scripts/game.gd")
var g
var n:=0
var bad:=0
var captures:=""
func _initialize():run.call_deferred()
func check(ok:bool,msg:String)->void:
 n+=1
 if not ok:bad+=1
 print(("PASS " if ok else "FAIL ")+msg)
func frames(count:int)->void:
 for i in count:await physics_frame
func snap(name:String)->void:
 if captures.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(captures+"/"+name+".png")
func run()->void:
 root.size=Vector2i(960,540)
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):captures=arg.trim_prefix("capture=")
 g=Game.new();root.add_child(g)
 var deadline:=Time.get_ticks_msec()+50000
 while Time.get_ticks_msec()<deadline and (g.level==null or g.mode=="loading"):await process_frame
 if g.level==null or g.mode=="loading":check(false,"boot");quit(1);return
 g.resume();g.sound.muted=true
 var s=g.strategy.state
 var site:Dictionary={}
 for row:Dictionary in g.building_portals.by_id.values():
  var zone:String=s.key(Vector2i(Vector2(row.approach)/800.))
  if s.territories.get(zone,{}).get("owner","")=="spacex" and row.kind=="house":site=row;break
 check(not site.is_empty(),"V3 SpaceX residence found")
 if site.is_empty():quit(1);return
 var zone:String=s.key(Vector2i(Vector2(site.approach)/800.))
 var player_at:Vector2=site.approach+Vector2(site.normal)*55.0
 g.player.position=player_at;g.level.stream_at(player_at,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 await frames(4)
 var start:=Vector2.INF
 for i in 16:
  var p:=player_at+Vector2.from_angle(i*TAU/16)*145.0
  if s.key(Vector2i(p/800.))==zone and not g.level.blocked(p,24.) and g.line_clear(p,player_at):start=p;break
 check(start.is_finite(),"clear exterior combat lane")
 if not start.is_finite():quit(1);return
 var npc=g.create_enemy("engineer",start)
 npc.strategic_id="qa-engineer";npc.operation_id="patrol:"+zone;npc.set_meta("policing",true)
 g.strategy.soldier_records[npc.strategic_id]={"policing":true}
 var legal_test=g.fields.spawn("electric",start,npc)
 check(not legal_test.boss_enemy(g.player),"peaceful civic deployable will not attack")
 check(s.civic_law.record_crime("spacex","attack_police",true,true,"ability-qa").get("aggressive",false),"combat warrant established")
 check(legal_test.boss_enemy(g.player),"device sees dangerous civic case even without faction war")
 legal_test.queue_free()
 npc.abilities.turret_clock=.10;npc.cooldown=2.0
 await frames(35)
 check(g.fields.count("turret",npc)==1,"actual strategic AI deploys real turret")
 await snap("street-turret")
 if is_instance_valid(npc.abilities.deployable):npc.abilities.deployable.queue_free()
 npc.abilities.turret_clock=.10;npc.cooldown=2.0
 await frames(35)
 check(g.fields.count("electric",npc)==1,"actual strategic AI deploys next drone after device removed")
 if is_instance_valid(npc.abilities.deployable):npc.abilities.deployable.queue_free()
 npc.position=start;npc.aim=npc.position.direction_to(player_at);npc.alerted=true;npc.visible_target=true
 npc.windup=.42;npc.tactics.evade_clock=0.0;npc.tactics.threat_clock=0.0
 var dir:=player_at.direction_to(start)
 var shot=g.launch(start-dir*50.,dir,"log",true,"player",g.player)
 npc.update_enemy(.016)
 check(is_instance_valid(shot) and npc.tactics.dash>0.0 and npc.windup==0.0,"strategic windup yields to actual dodge")
 if is_instance_valid(shot):shot.queue_free()
 npc.set_physics_process(false)
 g.player.position=site.approach
 check(g._enter_resolved_building(site),"real SpaceX house scene opened")
 await frames(4)
 var room=g.separated;var encounter=g.indoor_encounter
 check(is_instance_valid(encounter) and encounter.admit(npc),"same outdoor engineer admitted to room adapter")
 if not is_instance_valid(encounter) or not encounter._inside.has(npc.get_instance_id()):quit(1);return
 var row:Dictionary=encounter._inside[npc.get_instance_id()]
 var pair:Array[Vector2]=[]
 for j in room.plan.width*room.plan.height:
  var q:Vector2=room._centre(Vector2i(j%room.plan.width,j/room.plan.width))
  if not encounter._walkable(room,q):continue
  for i in 16:
   var other:=q+Vector2.from_angle(i*TAU/16.)*62.
   var side:=q.direction_to(other).orthogonal()*26.
   if encounter._line(room,q,other) and (encounter._line(room,q,q+side) or encounter._line(room,q,q-side)):
    pair=[q,other];break
  if not pair.is_empty():break
 check(pair.size()==2,"room furniture allows combat lane")
 if pair.is_empty():quit(1);return
 row.point=pair[0];room.avatar=pair[1];row.wait=0.;row.attack=0.
 npc.abilities.turret_clock=0.;npc.abilities.drone_type=0
 encounter.advance(.016)
 check(encounter._devices.has(npc.get_instance_id()),"indoor engine deploys real local device")
 if not encounter._devices.has(npc.get_instance_id()):quit(1);return
 var device:Dictionary=encounter._devices[npc.get_instance_id()]
 device.clock=0.
 encounter.advance(.016)
 check(device.wind>0. and device.target==room.avatar,"indoor turret shows tracked telegraph before impact")
 await snap("house-turret")
 var hp:int=g.player.hp
 for i in 13:encounter.advance(.1)
 check(g.player.hp<hp,"indoor device actually deals damage")
 encounter._inside.erase(npc.get_instance_id())
 encounter._devices.clear()
 var lumber=g.create_enemy("lumberjack",start)
 lumber.strategic_id="qa-lumberjack";lumber.set_physics_process(false)
 g.strategy.soldier_records[lumber.strategic_id]={}
 check(encounter.admit(lumber),"faction lumberjack shares room adapter")
 if encounter._inside.has(lumber.get_instance_id()):
  var lumber_row:Dictionary=encounter._inside[lumber.get_instance_id()]
  lumber_row.point=pair[0];room.avatar=pair[1];lumber_row.wait=0.;lumber_row.attack=0.
  var old_hp:int=g.player.hp
  g.player.hp=120;g.player.hit_grace=0.0
  var axe=encounter.launch(pair[0].direction_to(pair[1]),"axe",false,lumber,pair[0])
  if is_instance_valid(axe):axe._projectile_step(.2)
  var tech:int=g.strategy.state.factions.get(lumber.faction,{}).get("tech",0)
  check(120-g.player.hp==int(12*(1.0+.12*tech)),"ranged indoor axe matches ordinary outdoor axe formula")
  lumber.charge_clock=0.
  encounter.advance(.016)
  check(lumber_row.charge_phase==1 and g.player.hp<120,"charge warning precedes melee hit")
  await snap("house-charge-warning")
  for i in 12:encounter.advance(.08)
  check(g.player.last_damage==80,"landed indoor charge uses original 80 damage")
  g.player.hp=old_hp
 encounter.clear()
 check(encounter._devices.is_empty(),"exit cleanup discards room-only device state")
 print("Faction combat ",n-bad,"/",n)
 g.queue_free();await process_frame;quit(1 if bad>0 else 0)
