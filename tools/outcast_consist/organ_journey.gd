extends SceneTree
const Track=preload("res://scripts/transit/metro_double_track.gd")
const Vehicle=preload("res://scripts/transit/metro_vehicle.gd")
var failures:=0
func require(ok:bool,label:String)->void:
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1

func walk(st,target:Vector2)->bool:
 for i in range(600):
  var now:Vector2=st.pose
  if now.distance_to(target)<.042:return true
  st._walk_step(now.move_toward(target,.095))
  st._advance(.024)
 return false

func key(st:Control,code:Key)->void:
 var ev:=InputEventKey.new();ev.keycode=code;ev.pressed=true
 st._unhandled_key_input(ev)

const Game=preload("res://scripts/game.gd")
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var game=Game.new();root.add_child(game);await process_frame
 var fixed_world:="--world-30x-experiment" in OS.get_cmdline_user_args()
 if fixed_world:
  var time_limit:=Time.get_ticks_msec()+200000
  while (game.level==null or game.mode=="loading") and Time.get_ticks_msec()<time_limit:await process_frame
  if game.level==null or game.level.model.generation!=12:push_error("fixed world not loaded");quit(2);return
 else:game.start_level(42,10)
 game.resume();game.sound.muted=true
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
 if not ok:quit(1);return
 game.money=25
 require(walk(st,Vector2(0,0)) and walk(st,Vector2(-3.55,-1.23)),"walk up to cashier")
 key(st,KEY_E)
 require(st.ticket and game.money==17,"E ticket action still works")
 require(walk(st,Vector2(0,.1)) and walk(st,Vector2(0,18.3)),"physical turnstile and escalator")
 var deck := Track.surface(Vector2(0,22.0),st.track_side)
 if st.track_side==1:
  require(walk(st,Vector2(0,Track.LANDING)) and walk(st,Vector2(Track.BRIDGE_X,Track.LANDING)) and walk(st,Vector2(Track.BRIDGE_X,Track.MIRROR-Track.LANDING)) and walk(st,Vector2(0,Track.MIRROR-Track.LANDING)),"cross through the physical ramp to opposite platform")
 require(walk(st,deck) and not st.action.visible,"organ unavailable on platform")
 for i in range(2400):
  if st.train_open and st.door_slide>.86:break
  st._advance(.075)
 require(st.train_open,"train arrives and stops")
 require(walk(st,Track.surface(Vector2(0,Vehicle.CENTER),st.track_side)) and st.boarding,"board the physical middle car")
 require(walk(st,Track.surface(Vector2(2.5,Vehicle.CENTER),st.track_side)) and walk(st,Track.surface(Vector2(2.5,Vehicle.CENTER+.81),st.track_side)),"walk to pipe organ")
 st._feedback()
 require(st.action.visible and st.action.text=="Играть на органе","touch prompt near the instrument")
 var v=st.gallery.vehicle
 key(st,KEY_E)
 require(v.organ_chord==-1,"game mute prevents playing")
 game.sound.muted=false
 key(st,KEY_E)
 require(v.organ_chord==0 and is_instance_valid(v.pipe_organ) and v.pipe_organ.stream.get_length()>4.0,"E triggers a spatial, imported pipe sound")
 if is_instance_valid(v.pipe_organ):
  st.action.pressed.emit()
  require(v.organ_chord==0,"rapid tap cannot stack or switch chords")
  for i in range(3):
   v.organ_time_msec=0;v.pipe_organ.stop();st.action.pressed.emit()
   require(v.organ_chord==i+1 and v.pipe_organ.stream.get_length()>4.0,"distinct touch chord %d"%(i+1))
  st.set_focused(false)
  require(not v.pipe_organ.playing,"focus loss mutes organ")
  st.set_focused(true)
 require(walk(st,Track.surface(Vector2(2.5,Vehicle.CENTER),st.track_side)),"step back to the aisle")
 for i in range(1400):
  if st.moving:break
  st._advance(.060)
 require(st.moving and st.boarding,"native service departs with player still aboard")
 var t:float=st.travel
 require(walk(st,Track.surface(Vector2(19.,Vehicle.CENTER),st.track_side)) and st.travel>t and not st._organ_available(),"walk through gangway in moving train; organ out of reach")
 require(walk(st,Track.surface(Vector2(-19.,Vehicle.CENTER),st.track_side)) and st.boarding,"both gangways and 3 coaches passable")
 quit(0 if failures==0 else 1)
