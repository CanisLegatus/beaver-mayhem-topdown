extends SceneTree
const Game=preload("res://scripts/game.gd")
const Store=preload("res://scripts/investigation/save_store.gd")
var failures=0
var game
func check(ok,msg):
 if ok:print("PASS ",msg)
 else:failures+=1;push_error("FAIL "+msg)
func frames(n):
 for i in range(n):await physics_frame
func _initialize():call_deferred("run")
func run():
 root.size=Vector2i(540,960);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.start_level(42);game.resume();game.sound.muted=true
 game.player.max_hp=100000;game.player.hp=100000
 var s=game.strategy.state;s.tick_interval=100000
 var zone="zone-0-3";var dest="zone-0-4"
 game.player.position=s.territories[zone].base.parking.get_center()+Vector2(-200,0);game.level.stream_at(game.player.position,true);game.camera.reset_smoothing()
 game.strategy.update_structures();game.strategy.update_transport()
 await frames(10)
 check(game.strategy.bases.has(zone) and game.strategy.vehicle_nodes.size()>0,"HQ parking and persistent vehicles materialize in loaded province")
 var aid=s.reinforce(zone,dest,"beaver",6);var o=s.operations[aid];var id=o.vehicle_ids[0];var v=s.fleet.vehicles[id]
 var passenger=o.soldiers[0]
 var point=s.boarding_point(v)
 for i in range(o.soldiers.size()):
  o.soldiers[i].position=point+Vector2(-26+i*10,0)
  var actor=game.strategy.soldiers.get(o.soldiers[i].id)
  if is_instance_valid(actor):actor.position=o.soldiers[i].position
 game.strategy.update_transport()
 var node=game.strategy.vehicle_nodes.get(id);var origin=v.position
 for i in range(600):
  if v.position.distance_to(origin)>80:break
  await frames(1)
 check(is_instance_valid(node) and node.position.distance_to(origin)>80,"loaded Infantry Transport physically exits parking and advances along road")
 passenger.hp=31
 var actor=game.strategy.soldiers.get(passenger.id)
 if is_instance_valid(actor):actor.hp=31
 game.strategy.sync();var store=Store.new();var path="user://war-v080-test.dat"
 check(store.save_game(game,path)==OK,"atomic format-4 save during active transport")
 var fleet_count=s.fleet.vehicles.size();var soldier_id=passenger.id
 check(store.load_game(game,path)==OK,"format-4 load restores moving vehicles and passengers")
 await frames(5);s=game.strategy.state
 check(s.fleet.vehicles.size()==fleet_count and s.validate().is_empty(),"loading moving fleet creates no duplicate vehicles or soldier IDs: "+str(s.validate()))
 var found=false
 for operation in s.operations.values():
  for r in operation.soldiers:
   if r.id==soldier_id and r.hp==31:found=true
 check(found,"actual save/load preserves transported soldier wound")
 # Reject malformed new fleet data before replacing the live session or original file.
 var invalid_file=FileAccess.open(path,FileAccess.READ);var invalid=invalid_file.get_var(false);invalid_file.close()
 var preserved_seed=game.world_seed;var bad_id=invalid.strategy.fleet.keys()[0];invalid.strategy.fleet[bad_id].model="unknown-car"
 invalid_file=FileAccess.open(path+".invalid",FileAccess.WRITE);invalid_file.store_var(invalid);invalid_file.close()
 check(store.load_game(game,path+".invalid")==ERR_FILE_CORRUPT and game.world_seed==preserved_seed,"malformed fleet is rejected before changing the running session")
 DirAccess.remove_absolute(path+".invalid")
 # v3 file migration retains all actual in-flight IDs and creates a one-time backup.
 var file=FileAccess.open(path,FileAccess.READ);var legacy=file.get_var(false);file.close();legacy.version=3;legacy.strategy.erase("fleet");legacy.strategy.erase("battles");legacy.strategy.erase("security")
 file=FileAccess.open(path,FileAccess.WRITE);file.store_var(legacy);file.close()
 check(store.load_game(game,path)==OK and game.strategy.state.validate().is_empty(),"legacy v3 active transport migrates without duplicate passengers")
 check(store.save_game(game,path)==OK and FileAccess.file_exists(path+".v3.backup"),"first overwrite retains original v3 save backup")
 # A legacy pursuit car is adopted by the finite fleet, and format 4 reloads its lease.
 var rider=game.create_enemy("engineer",game.player.position+Vector2(500,0));rider.hp=37
 game.pursuit.register(rider,"migration-ride");var rid=rider.pursuit_id;game.pursuit.virtualize(rider)
 var selected=""
 for asset in game.strategy.state.fleet.vehicles.values():
  if asset.faction=="spacex" and asset.role=="infantry" and asset.status=="Parked":selected=asset.id;break
 var old_car=preload("res://scripts/combat/pursuit_vehicle.gd").new()
 old_car.setup(game.pursuit,"migration-ride",[rid],PackedVector2Array([game.player.position+Vector2(500,0),game.player.position+Vector2(900,0)]),selected)
 game.world.add_child(old_car);game.pursuit.vehicles.append(old_car);game.pursuit.members[rid].vehicle=old_car
 store.save_game(game,path);file=FileAccess.open(path,FileAccess.READ);legacy=file.get_var(false);file.close()
 legacy.version=3;legacy.strategy.erase("fleet")
 for saved_car in legacy.cars:saved_car.erase("vehicle_id")
 file=FileAccess.open(path,FileAccess.WRITE);file.store_var(legacy);file.close()
 var lease_ok=store.load_game(game,path)==OK
 check(lease_ok and game.strategy.state.fleet.vehicles.size()==75 and game.pursuit.vehicles.size()==1 and game.pursuit.vehicles[0].vehicle_id!="" and game.pursuit.members[rid].hp==37,"v3 pursuit car adopts one existing asset and retains wounded passenger ID")
 check(store.save_game(game,path)==OK and store.load_game(game,path)==OK and game.pursuit.vehicles.size()==1 and game.strategy.state.fleet.vehicles.size()==75,"format-4 active pursuit lease reloads without a second vehicle")
 s=game.strategy.state;game.view.toggle_map();game.strategy.virtualize_all();await frames(3)
 check(game.strategy.vehicle_nodes.is_empty() and s.fleet.vehicles.size()>=fleet_count,"virtualization removes presentation while preserving every vehicle record")
 # Exercise twin-stick movement orientation independently of aim.
 game.player.position=Vector2(2000,11600);game.level.stream_at(game.player.position,true);game.camera.reset_smoothing();game.resume()
 game.controls.left_id=1;game.controls.movement=Vector2.RIGHT;game.controls.right_id=2;game.controls.aiming=Vector2.UP
 await frames(15)
 check(game.player.body_direction.x>.8 and game.player.aim.y<-.8,"player turns toward actual running direction independently of twin-stick aim")
 game.controls.reset()
 # Patrol border admission and actionable warnings use the existing command panel.
 var enemy="zone-0-0";var r=s.security.record(enemy);r.state="Warn";r.warned_at=s.time
 game.view.strategy_menu();game.view.strategy_view.guard_dialogue(enemy)
 check(game.mode=="strategy" and game.view.panel.get_child_count()>=6,"Android guard dialogue presents leave, negotiate, pay and ignore controls")
 var before=s.time;await frames(65)
 check(s.time>before,"strategic time continues during warning and command interfaces")
 game.resume();game.player.position=Vector2(2000,11480)
 # Two opposing vehicles on an unobstructed two-lane street must both make progress.
 for car in s.fleet.vehicles.values():car.physical=false
 game.strategy.set_process(false);game.strategy.virtualize_all();await frames(2)
 var cars=[]
 for car in s.fleet.vehicles.values():
  if car.faction=="beaver" and car.role=="infantry" and car.status=="Parked":cars.append(car)
  if cars.size()==2:break
 if cars.size()==2:
  var a=cars[0];var b=cars[1];a.position=Vector2(1640,11604);b.position=Vector2(2360,11676)
  a.route=[Vector2(1600,11640),Vector2(2400,11640)];b.route=[Vector2(2400,11640),Vector2(1600,11640)];a.index=1;b.index=1;a.status="Traveling";b.status="Traveling";a.task="traffic-test";b.task="traffic-test"
  game.level.stream_at(game.player.position,true);game.strategy.update_transport();var ap=a.position;var bp=b.position
  for tick in range(300):
   if tick%9==0:game.strategy.traffic.rebuild()
   await frames(1)
  print("TRAFFIC ",ap," -> ",a.position," / ",bp," -> ",b.position," status=",a.status,"/",b.status)
  check(a.position.x>b.position.x and a.position.x>ap.x+150 and b.position.x<bp.x-150,"opposing vehicles pass on separate lanes without symmetric deadlock")
 # Shared pedestrian routing must let two physical bodies pass in opposing directions.
 game.strategy.virtualize_all();await frames(3)
 var left=game.create_enemy("beaver",Vector2(1760,11640));var right=game.create_enemy("beaver",Vector2(2240,11640))
 left.set_physics_process(false);right.set_physics_process(false)
 for tick in range(540):
  if tick%9==0:game.strategy.rebuild_grid()
  left.velocity=left.navigation.direction(game,left.position,Vector2(2240,11640),1.0/60)*70
  right.velocity=right.navigation.direction(game,right.position,Vector2(1760,11640),1.0/60)*70
  left.move_and_slide();right.move_and_slide();await frames(1)
 check(left.position.x>right.position.x,"opposing physical pedestrians avoid each other and resume their routes")
 left.queue_free();right.queue_free();await frames(2)
 # Existing fort damage/repair, world-preserving death, trade and legacy progress.
 game.strategy.set_process(true);game.resume();game.player.position=s.territories[zone].control;game.level.stream_at(game.player.position,true)
 s.territories[zone].buildings.fort={"level":1,"hp":100.0};game.strategy.update_structures();await frames(4)
 check(game.strategy.structures.has(zone),"completed fort has a physical streamed structure")
 if game.strategy.structures.has(zone):
  game.strategy.structures[zone].damage(30)
  check(s.territories[zone].buildings.fort.hp<100 and s.repair(zone,"beaver"),"physical fort damage and repair change the persistent model")
 var seed_before=game.world_seed;game.money=100;game.strategy.respawn()
 check(game.world_seed==seed_before and game.money==50 and game.player.hp==game.player.max_hp,"death retains world and upgrades while respawning with half cash")
 # Exercise actual v1/v2 disk migration using this known-good case payload.
 game.money=90;game.damage_level=2;store.save_game(game,path)
 file=FileAccess.open(path,FileAccess.READ);var base=file.get_var(false);file.close()
 for version in [1,2]:
  var old=base.duplicate(true);old.version=version
  if version==1:old.erase("strategy");old.erase("strategy_runtime")
  file=FileAccess.open(path,FileAccess.WRITE);file.store_var(old);file.close()
  var result=store.load_game(game,path)
  check(result==OK and game.money==90 and game.damage_level==2 and game.strategy.state.validate().is_empty(),"v%d migration preserves player progress and unique world entities"%version)
 # Save cleanup is confined to test-specific paths.
 for suffix in ["",".tmp",".v3.backup"]:
  if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(path+suffix)
 print("WAR_PHYSICAL failures=",failures)
 game.queue_free();await frames(3);quit(failures)
