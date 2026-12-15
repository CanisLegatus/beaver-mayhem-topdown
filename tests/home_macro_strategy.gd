extends SceneTree

const Game=preload("res://scripts/game.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(what)

func run()->void:
 var game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,1)
 game.resume()
 game.sound.muted=true
 var door:Vector2=game.level.home_site.door
 game.player.position=door;game.level.stream_at(door,true)
 await physics_frame;await physics_frame
 var state=game.strategy.state
 var assault:=""
 var shipment:=""
 for faction:String in ["redneck","spacex","beaver"]:
  if assault.is_empty():
   for zone:String in state.territories:
    if zone=="frontier" or state.territories[zone].control.distance_to(door)<3300.0:continue
    assault=state.order(faction,zone,3,true)
    if not assault.is_empty():break
  if shipment.is_empty():
   for source:String in state.territories:
    if source=="frontier" or state.territories[source].owner!=faction or state.territories[source].control.distance_to(door)<2500.0:continue
    for dest:String in state.neighbors(source):
     if state.territories[dest].owner!=faction:continue
     shipment=state.dispatch_supply(source,dest,faction)
     if not shipment.is_empty():break
    if not shipment.is_empty():break
 check(assault!="" and shipment!="","Actual campaign accepts remote invasion and supply shipment")
 if assault=="" or shipment=="":
  print("fixture assault=",assault," shipment=",shipment)
  quit(1);return
 var delivery:Dictionary=state.deliveries[shipment]
 var vehicle_id:String=delivery.vehicle_id
 game.interact()
 if game.home_room==null:
  check(false,"Actual house entrance");quit(1);return
 var saved_elapsed:float=game.elapsed
 var macro:float=state.time
 var carried_phase:float=game.separated_clock
 var locality:Vector2=state.local_simulation_center
 var nearby:Dictionary=state.local_simulation_zones.duplicate()
 var guard:Dictionary=state.security.memory("beaver")
 state.reputation.beaver=-31
 state.security.player_position=door
 guard.active=true;guard.deadline=macro+.1;guard.reason="old outdoor warning"
 var patrol_zone:String=state.key(Vector2i(door/800))
 var stationary_positions:Dictionary={}
 for r in state.territories[patrol_zone].militia:stationary_positions[r.id]=r.position
 # Drive the same Game frame entry point, with exterior physics still disabled.
 for i in range(480):game._process(.5)
 check(is_equal_approx(state.time,macro+carried_phase+240.0) and game.elapsed==saved_elapsed,"Macro clock runs inside; exterior frame clock stays frozen")
 check(game.player.position==door and state.local_simulation_center==locality and state.local_simulation_zones==nearby,"Player avatar and exterior locality untouched")
 check(state.security.player_position==door and not guard.active and guard.hostile_until<=state.time,"No phantom ignored border warning at stale parked avatar")
 check(state.fleet.vehicles.has(vehicle_id) and (state.fleet.vehicles[vehicle_id].task!=shipment or is_zero_approx(state.fleet.vehicles[vehicle_id].cargo)),"The same supply vehicle unloads, not an imaginary duplicate")
 check(delivery.status=="Completed","Supply shipment resolves while indoors")
 check(state.operations[assault].status in ["Assaulting","Completed","Failed"] and not state.operations[assault].physical,"Invasion progresses as aggregate, not as live exterior NPCs")
 var patrolling_unchanged:=true
 for r in state.territories[patrol_zone].militia:
  if stationary_positions.has(r.id) and stationary_positions[r.id]!=r.position:patrolling_unchanged=false
 check(patrolling_unchanged and not game.world.visible and game.world.process_mode==Node.PROCESS_MODE_DISABLED,"Exterior patrol records and rendering stay dormant")
 game._close_home()
 check(game.mode=="playing" and game.simulating() and game.world.process_mode!=Node.PROCESS_MODE_DISABLED,"Exiting re-enables live exterior")
 game.queue_free()
 await process_frame
 print("HOME_MACRO_STRATEGY checks=",checks," failures=",failures)
 quit(1 if failures>0 else 0)
