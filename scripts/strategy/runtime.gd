extends Node2D
const State=preload("res://scripts/strategy/world_state.gd")
var game
var state=State.new()
var soldiers={}
var structures={}
var clock=0.0
var held=""
var selected_faction="beaver"
var escort_destination=""
var respawns=0
var convoy
func setup(g):
 game=g;state.setup(game.level.model)
func _process(dt):
 if game.mode!="playing" or game.strategy!=self:return
 sync();state.advance(dt)
 clock-=dt
 if clock<=0:
  clock=.4;update_presence();update_structures()
 var id=state.key(Vector2i(game.player.position/800))
 if state.territories.has(id):
  state.observe(id)
  if held==id:
   var t=state.territories[id];var clear=t.garrison==0
   var garrison=state.operations.get("garrison-"+id,{})
   if not garrison.is_empty() and not garrison.defenders.is_empty():clear=false
   for o in state.operations.values():
    if o.target==id and o.status=="Assaulting" and (not o.soldiers.is_empty() or not o.defenders.is_empty()):clear=false
   for a in soldiers.values():
    if is_instance_valid(a) and not a.dead and game.player.position.distance_to(a.position)<350 and state.hostile("player",a.faction):clear=false
   if state.capture(id,selected_faction,dt,clear and game.player.position.distance_to(t.control)<85):
    state.operations.erase("garrison-"+id);held=""
 if state.target.state=="Escorted":update_escort(dt)
 elif state.target.state=="In Transit":
  var nearby=game.level.loaded.has(state.target.cell)
  state.target.physical=nearby
  if nearby and not is_instance_valid(convoy):
   convoy=preload("res://scripts/strategy/convoy.gd").new();convoy.setup(self);add_child(convoy)
  elif not nearby and is_instance_valid(convoy):convoy.queue_free();convoy=null
  game.trump.position=state.target.position;game.trump.visible=is_instance_valid(convoy) and convoy.boarding
 else:game.trump.position=state.target.position;game.trump.visible=state.target.state!="Awaiting Transfer"
 if state.target.state in ["Escorted","In Transit","Under Protection","Escaped"]:
  game.level.model.trump.position=state.target.position;game.level.model.trump.cell=state.target.cell;game.level.model.trump.outside=state.target.position;game.level.model.trump.inside=false
 game.level.model.trump["state"]=state.target.state
 queue_redraw()
func update_presence():
 for id in soldiers.keys():
  var a=soldiers[id]
  if not is_instance_valid(a):soldiers.erase(id);continue
  var operation=state.operations.get(a.operation_id,{})
  if operation.get("status","") in ["Completed","Failed","Cancelled"]:
   a.queue_free();soldiers.erase(id)
 for a in game.combatants:
  if not is_instance_valid(a) or a.strategic_id!="" or a.dead:continue
  var id=state.key(a.home_cell)
  if a.group_id.begins_with("chunk-") and state.territories.has(id):
   var owner=state.territories[id].owner
   if owner!="neutral":a.faction=owner
 # At most two physical operations, within the global population limit.
 for o in state.operations.values():
  if o.status not in ["Traveling","Assaulting"]:continue
  var t=state.territories[o.target]
  var center=o.position if o.status=="Traveling" else t.control
  var nearby=game.player.position.distance_to(center)<1100 and game.level.loaded.has(Vector2i(center/800))
  if nearby:
   o.physical=true
   materialize(o.soldiers,o.faction,o,center+Vector2(-130,0))
   if o.status=="Assaulting":
    materialize(o.defenders,t.owner,o,t.control+Vector2(130,0))
    if o.soldiers.is_empty() or o.defenders.is_empty():dematerialize(o);state.finish(o);o.physical=false
  elif o.physical:
   dematerialize(o);o.physical=false
 # Garrisons become actual finite soldiers when the player attempts a capture.
 if held!="" and state.territories.has(held):
  var t=state.territories[held];var gid="garrison-"+held
  if game.player.position.distance_to(t.control)>1300:held=""
  if not state.operations.has(gid):
   var defenders=t.militia.duplicate(true);t.militia=[]
   state.serial+=1
   for i in range(defenders.size(),t.garrison):defenders.append({"id":gid+"-"+str(state.serial)+"-"+str(i),"hp":75,"kind":"engineer" if t.owner=="spacex" else "lumberjack"})
   t.garrison=0
   state.operations[gid]={"id":gid,"faction":t.owner,"source":held,"target":held,"status":"Garrison","soldiers":[],"defenders":defenders,"physical":true,"remaining":0,"paid":false,"position":t.control,"outcome":""}
  var o=state.operations[gid];materialize(o.defenders,t.owner,o,t.control+Vector2(0,-120))
  # Presence of every unmaterialized defender must also block capture.
  if not o.defenders.is_empty():t.capture=0.0
 for o in state.operations.values():
  if o.status=="Garrison" and o.target!=held:
   dematerialize(o);state.territories[o.target].garrison+=o.defenders.size();state.territories[o.target].militia=o.defenders.duplicate(true);state.operations.erase(o.id);state.territories[o.target].status="Secure";state.territories[o.target].capture=0.0
func materialize(records,f,o,origin):
 for i in range(records.size()):
  var record=records[i]
  if soldiers.has(record.id) and is_instance_valid(soldiers[record.id]):continue
  if game.combatants.size()>=64:return
  var p=record.get("position",origin+Vector2((i%3)*38,(i/3)*38))
  if not game.level.loaded.has(Vector2i(p/800)):continue
  if game.level.blocked(p,20):
   var found=false
   for ring in range(1,7):
    for direction in range(8):
     var candidate=origin+Vector2.from_angle(direction*TAU/8)*ring*35
     if not game.level.blocked(candidate,20) and game.level.loaded.has(Vector2i(candidate/800)):
      p=candidate;found=true;break
    if found:break
   if not found:continue
  var a=game.create_enemy(record.kind,p)
  a.strategic_id=record.id;a.faction=f;a.operation_id=o.id;a.hp=record.hp
  soldiers[record.id]=a;game.level.active_enemies.append(a)
func dematerialize(o):
 for record in o.soldiers+o.defenders:
  if not soldiers.has(record.id):continue
  var a=soldiers[record.id]
  if is_instance_valid(a):
   record.hp=a.hp;record.position=a.position;a.queue_free()
  soldiers.erase(record.id)
func sync():
 for o in state.operations.values():
  for record in o.soldiers+o.defenders:
   var a=soldiers.get(record.id)
   if is_instance_valid(a):record.hp=a.hp;record.position=a.position
func died(a):
 var o=state.operations.get(a.operation_id,{})
 if o.is_empty():return
 for side in [o.soldiers,o.defenders]:
  for i in range(side.size()-1,-1,-1):
   if side[i].id==a.strategic_id:side.remove_at(i)
 soldiers.erase(a.strategic_id)
 if a.last_attacker=="player":
  state.contracts.contribute(a.operation_id)
  state.aggression(a.faction)
  if a.faction!="beaver":state.reward("beaver","kill-"+a.strategic_id,1)
func combat(a,dt):
 var target=null;var closest=650.0
 for other in [game.player]+game.combatants:
  if not is_instance_valid(other) or other==a or other.dead or not state.hostile(a.faction,other.faction):continue
  var d=a.position.distance_to(other.position)
  if d<closest and game.line_clear(a.position,other.position):target=other;closest=d
 if target==null:
  var operation=state.operations.get(a.operation_id,{})
  a.velocity=a.navigation.direction(game,a.position,operation.position,dt)*100 if operation.get("status","")=="Traveling" and a.position.distance_to(operation.position)>45 else Vector2.ZERO
  a.state="March" if a.velocity.length()>0 else "Guard";return
 a.aim=(target.position-a.position).normalized();a.last_seen=target.position;a.visible_target=true
 a.velocity=a.navigation.direction(game,a.position,target.position,dt)*85 if closest>230 else Vector2.ZERO
 if a.cooldown<=0:
  var type="axe" if a.kind=="lumberjack" else "blueprint"
  game.launch(a.position+a.aim*28,a.aim,type,false)
  var shot=game.shots.get_child(-1);shot.faction=a.faction;shot.target_actor=target
  a.cooldown=1.4/(1+.12*state.factions.get(a.faction,{"tech":0}).tech);a.fire_anim=.2
func begin_capture(id,f):
 if not state.territories.has(id) or state.territories[id].owner==f or state.hostile("player",f):return false
 if not state.hostile(f,state.territories[id].owner):return false
 held=id;selected_faction=f;state.territories[id].status="Contested";state.event("Player begins a capture at "+state.place(id));update_presence();return true
func respawn():
 respawns+=1;game.money=int(game.money*.5)
 var destination=game.level.model.spawn;var closest=INF
 for t in state.territories.values():
  if not state.hostile("player",t.owner) and state.fort_strength(t)>0 and t.status!="Contested":
   var d=game.player.position.distance_to(t.control)
   if d<closest:closest=d;destination=t.control
 game.player.position=destination;game.player.hp=game.player.max_hp;game.player.dead=false;game.player.collision_layer=2;game.player.collision_mask=7;game.player.hit_grace=3
 game.player.impacts.velocity=Vector2.ZERO
 game.camera.reset_smoothing();game.level.stream_at(destination,true);game.controls.reset()
 state.advance(60);state.event("Beaver recovered at a shelter; half of carried cash was lost.")
 game.resume()
func update_structures():
 for key in structures.keys():
  var s=structures[key]
  if not game.level.loaded.has(s.cell):s.queue_free();structures.erase(key)
 for t in state.territories.values():
  if not game.level.loaded.has(t.cell) or t.buildings.is_empty():continue
  if not structures.has(t.id):
   var node=preload("res://scripts/strategy/structure.gd").new();node.setup(self,t.id);add_child(node);structures[t.id]=node
  structures[t.id].queue_redraw()
func escort(id)->bool:
 if not state.territories.has(id):return false
 var t=state.territories[id]
 if state.hostile("player",t.owner) or t.owner=="neutral" or state.level(t,"fort")==0:return false
 if game.player.position.distance_to(game.trump.position)>100:return false
 if state.target.state=="In Transit":return false
 var source=state.territories[state.key(state.target.cell)]
 if state.hostile("player",state.target.owner) and source.garrison>0:return false
 for o in state.operations.values():
  if o.target==source.id and o.status in ["Assaulting","Garrison"] and (not o.soldiers.is_empty() or not o.defenders.is_empty()):return false
 for a in soldiers.values():
  if is_instance_valid(a) and not a.dead and state.hostile("player",a.faction) and a.position.distance_to(game.trump.position)<300:return false
 game.trump.show()
 state.target.state="Escorted";state.target.escort="player";state.target.destination=id
 escort_destination=id;return true
func update_escort(dt):
 var npc=game.trump;var delta=game.player.position-npc.position
 if delta.length()>60:
  npc.position+=npc.navigation.direction(game,npc.position,game.player.position,dt)*110*dt
 state.target.position=npc.position;state.target.cell=Vector2i(npc.position/800)
 game.level.model.trump.position=npc.position;game.level.model.trump.cell=state.target.cell;game.level.model.trump.outside=npc.position;game.level.model.trump.inside=false
 var t=state.territories.get(state.target.destination,{})
 if not t.is_empty() and npc.position.distance_to(t.control)<100:
  state.target.state="Under Protection";state.target.owner=t.owner;state.target.escort="";state.target.last_move=state.time
  state.reward(t.owner,"target-delivery-"+str(state.serial),18);state.achievements["strategic-control"]=true
  state.event(t.owner+" secured Trump under protection at "+t.id)
func _draw():
 if state.achievements.has("great-dam") and game.level.loaded.has(Vector2i(7,14)):
  for i in range(14):
   var p=Vector2(5700+i*42,11900)
   draw_rect(Rect2(p,Vector2(32,150)),Color("987346"));draw_circle(p,16,Color("b28f54"))
 for t in state.territories.values():
  if not game.level.loaded.has(t.cell):continue
  var p=t.control
  draw_line(p,p-Vector2(0,50),Color("ead7a1"),4)
  draw_colored_polygon(PackedVector2Array([p-Vector2(0,50),p+Vector2(34,-43),p-Vector2(0,32)]),State.COLORS[t.owner])
  if held==t.id:draw_arc(p,48,-PI/2,-PI/2+TAU*t.capture/state.capture_duration,32,Color("efd391"),5)
