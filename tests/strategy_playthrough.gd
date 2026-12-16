extends "res://tests/playthrough.gd"
# Controlled battle fixture, full-size geography and real movement/fire/hold.
# Invulnerable test HP isolates completion from human difficulty.
var goal=Vector2.ZERO
var route=PackedVector2Array()
var cursor=0
var started_capture=false
var capture_id="zone-0-2"
func start():
 root.size=Vector2i(540,960);root.content_scale_size=root.size;body_shape.radius=15
 game=Game.new();root.add_child(game)
 var wide:bool="--world-10x-experiment" in OS.get_cmdline_user_args()
 if not wide:game.start_level(42)
 game.resume();game.sound.muted=true
 game.player.hp=100000;game.player.max_hp=100000
 game.strategy.state.tick_interval=100000
 if wide and game.strategy.state.territories[capture_id].owner=="beaver":
  for t:Dictionary in game.strategy.state.territories.values():
   if t.id!="frontier" and t.owner!="beaver":capture_id=t.id;break
 var territory=game.strategy.state.territories[capture_id]
 territory.militia=territory.militia.slice(0,2);territory.garrison=2
 # Controlled capture fixture isolates input/combat/holding; transport is exercised separately.
 for v in game.strategy.state.fleet.vehicles.values():
  if v.faction==territory.owner:v.status="Disabled";v.wait=100000.0
 goal=game.strategy.state.territories[capture_id].control
 if wide:
  var offset:=Vector2(0.,220.)
  game.player.position=goal+offset
  game.level.stream_at(game.player.position,true)
  game.camera.reset_smoothing()
  game.strategy.update_presence()
 route=game.pursuit.road.route(game.player.position,goal)
 physics_frame.connect(step)
func step():
 if finishing:return
 ticks+=1
 if ticks>30000:print("STRATEGY PLAYTHROUGH TIMEOUT pos=",game.player.position," goal=",goal);end(1);return
 if game.mode!="playing":game.resume();return
 var s=game.strategy.state
 if s.territories[capture_id].owner=="beaver":
  print("STRATEGY INPUT CAPTURE COMPLETE ticks=",ticks," seconds=",game.elapsed," kills=",game.kills," visited=",game.level.explored.size()," world_size=",s.territories.size());end(0);return
 if not started_capture and game.player.position.distance_to(goal)<210:
  started_capture=game.strategy.begin_capture(capture_id,"beaver")
 var nearest=null;var distance=450.0
 for a in game.combatants:
  if not is_instance_valid(a) or a.dead or not s.hostile("player",a.faction):continue
  var d=game.player.position.distance_to(a.position)
  if d<distance and game.line_clear(game.player.position,a.position):nearest=a;distance=d
 game.controls.right_id=-1
 if nearest!=null:
  game.controls.right_id=1;game.controls.aiming=(nearest.position-game.player.position).normalized()
 while cursor<route.size() and game.player.position.distance_to(route[cursor])<60:cursor+=1
 var waypoint=route[cursor] if cursor<route.size() else goal
 game.controls.left_id=0
 game.controls.movement=game.player.navigation.direction(game,game.player.position,waypoint,1.0/60) if game.player.position.distance_to(goal)>40 else Vector2.ZERO
 if ticks%3600==0:print("STRATEGY INPUT pos=",game.player.position," capture=",s.territories[capture_id].capture," soldiers=",game.strategy.soldiers.size())
