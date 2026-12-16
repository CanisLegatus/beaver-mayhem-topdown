extends SceneTree
## Diagnose a legal precinct entrance vs its RESERVED police parking centre.
const Game=preload("res://scripts/game.gd")
var failures:=0

func _initialize():run.call_deferred()

func _probe(g,p:Vector2)->Array:
 var shape:=CircleShape2D.new();shape.radius=15.
 var param:=PhysicsShapeQueryParameters2D.new()
 param.shape=shape;param.transform=Transform2D(0.,p);param.collision_mask=g.player.collision_mask
 param.exclude=[g.player.get_rid()]
 var all:Array=g.player.get_world_2d().direct_space_state.intersect_shape(param,20)
 var result=[]
 for hit:Dictionary in all:
  var c=hit.collider
  if not is_instance_valid(c):continue
  var owner_shape_id:int=c.shape_find_owner(hit.shape)
  var owner=c.shape_owner_get_owner(owner_shape_id)
  var script=c.get_script()
  result.append({"name":str(c.name),"script":script.resource_path if script!=null else "",
   "at":c.global_position,"parent":str(c.get_parent().name),"shape":str(owner.shape) if owner is CollisionShape2D else str(owner),"layer":c.collision_layer})
 return result

func _check(ok:bool,line:String)->void:
 if ok:print("PASS ",line)
 else:printerr("FAIL ",line);failures+=1

func run()->void:
 root.size=Vector2i(960,540)
 var game=Game.new();root.add_child(game);await process_frame
 game.sound.muted=true;game.set_immortal(true)
 var world=game.level.model
 var site:Dictionary={}
 for entry in world.civic_sites.values():
  var p:Dictionary=entry.get("police",{})
  if p.is_empty() or world.owner_at(p.cell)!="beaver" or p.approach.distance_to(Vector2(12680.,6230.))>1.:continue
  site=p;break
 if site.is_empty():
  printerr("Expected exact Gen9/42 site is unavailable")
  game.queue_free();await process_frame;quit(1);return
 var portal:Dictionary=game.building_portals.at(site.id)
 var b:Dictionary=portal.building
 print("precinct ",site.id," turn=",site.turn," native_local=",b.entrance_local," normal=",site.normal," lot=",site.rect," parking=",site.parking," raw=",site.approach)
 var shoulder:Vector2=site.approach+Vector2(site.normal).orthogonal()*60.
 game.player.position=shoulder
 game.level.stream_at(shoulder,true)
 # Wait for actual traffic streaming/parked fleet bodies, not just terrain.
 var blocking:Array=[]
 for i in 120:
  await physics_frame
  await process_frame
  blocking=_probe(game,site.approach)
  if not blocking.is_empty():break
 var fleet:Array=[]
 for car in game.strategy.state.fleet.vehicles.values():
  if car.get("station","")==site.province:
   fleet.append({"id":car.id,"position":car.position,"heading":car.heading,"status":car.status})
 print("Native stationed fleet: ",fleet)
 print("Raw marker overlapping physics: ",blocking)
 _check(not blocking.is_empty(),"raw marker overlaps initialized fleet physics")
 var safe:Dictionary=game.building_portals.resolve(game.level,site.id,shoulder)
 if safe.is_empty():
  printerr("FAIL no safe portal approach")
  game.queue_free();await process_frame;quit(1);return
 print("Resolved shoulder=",safe.approach," solids at shoulder=",_probe(game,safe.approach))
 _check(_probe(game,safe.approach).is_empty(),"resolved threshold margin is physically clear")
 game.player.position=site.approach
 game.player.locomotion.stop_dodge();game.player.velocity=Vector2.ZERO
 game.player.impacts.velocity=Vector2.ZERO
 await physics_frame;await physics_frame;await physics_frame
 print("Raw after 3 ticks=",game.player.position)
 _check(game.player.position.distance_to(site.approach)>5.,"raw test pose is displaced, not valid entry position")
 game.player.position=safe.approach
 game.external_action_age=0.
 await physics_frame;await physics_frame;await process_frame
 print("Safe after ticks=",game.player.position)
 _check(game.player.position.distance_to(safe.approach)<2. and game.nearby_building().get("id","")==site.id,"native side approach is valid with actual collider alive")
 var event:=InputEventKey.new();event.keycode=KEY_G;event.physical_keycode=KEY_G;event.pressed=true
 game._input(event);await process_frame
 _check(game.mode=="building" and game.active_portal.id==site.id,"keyboard G enters the precinct using the real doorway")
 if game.mode=="building":
  game._close_separate();await process_frame
  _check(game.mode=="playing" and game.player.position.distance_to(safe.approach)<3.,"returns to same driveway shoulder")
 game.queue_free();await process_frame
 quit(1 if failures else 0)
