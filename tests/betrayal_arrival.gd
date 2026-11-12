extends SceneTree
var game
func _initialize():call_deferred("run")
func run():
 game=preload("res://scripts/game.gd").new();root.add_child(game);game.start_level(42);game.resume()
 game.player.hp=100000;game.player.max_hp=100000
 var data=game.level.model.investigation
 var home=data.people["witness-1"].position
 game.player.position=home+Vector2(100,180);game.level.stream_at(home,true);game.camera.reset_smoothing()
 data.talk("witness-1","What do you know about Trump?")
 var arrived=false;var car
 for i in range(1800):
  await physics_frame
  if not game.pursuit.vehicles.is_empty() and car==null:car=game.pursuit.vehicles[-1]
  if is_instance_valid(car) and car.deployed:
   arrived=true;break
 var event=data.events["witness-1"];var passengers=0
 if game.pursuit.groups.has(event.group):
  for id in game.pursuit.groups[event.group].ids:
   if is_instance_valid(game.pursuit.members[id].actor):passengers+=1
 var ok=arrived and passengers==3
 if ok:print("PASS betrayal Cybertruck actually drives its road route and disembarks three persistent passengers")
 else:push_error("FAIL betrayal arrival: deployed=%s passengers=%d phase=%s"%[arrived,passengers,event.phase])
 game.queue_free();await physics_frame;await physics_frame;quit(0 if ok else 1)
