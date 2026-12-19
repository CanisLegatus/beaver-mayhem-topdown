extends SceneTree
const Game=preload("res://scripts/game.gd")
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var game=Game.new();root.add_child(game);await process_frame
 game.start_level(42,10);game.resume();game.sound.muted=true
 var stop={}
 for n in game.transit_network.stops:
  if n.mode!="metro":continue
  var key=n.get("province",n.zone)
  if game.strategy.state.territories.has(key):
   stop=n;game.strategy.state.territories[key].owner="outcast";break
 if stop.is_empty():push_error("no provincial station");quit(2);return
 game.player.position=stop.get("street_entrance",stop.position);game.level.stream_at(game.player.position,true)
 game.camera.reset_smoothing();game.camera.force_update_scroll();game.external_action_age=0.0
 for i in 4:await process_frame
 print("entry ",stop.id," at ",game.player.position," mode ",game.mode," candidate ",game.nearby_transit().get("id","NONE"));game.open_transit("metro:"+str(stop.id))
 if not is_instance_valid(game.separated) or game.mode!="station":push_error("street entry unavailable");quit(3);return
 var st=game.separated;var deadline=Time.get_ticks_msec()+12000
 while Time.get_ticks_msec()<deadline:
  await process_frame
  if st.gallery.vehicle.faction=="outcast" and st.gallery.vehicle.badge=="ОССУАРИЙ":break
 var ok=st.gallery.vehicle.faction=="outcast" and is_instance_valid(st.gallery.vehicle.body.get_node_or_null("Car1")) and st.gallery.vehicle.body.get_node("Car1").mesh.resource_path.get_file()=="ossPioneer.res"
 print("Real metro open_transit / current owner = ",st.operator_id," | consist = ",st.gallery.vehicle.badge," | mounted=",ok)
 quit(0 if ok else 1)
