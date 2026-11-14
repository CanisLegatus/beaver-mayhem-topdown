extends "res://tests/playthrough.gd"
# Physical movement fixture: this tests traversal and interactions, not difficulty.
var hunt_stage=0
var route=PackedVector2Array()
var route_cursor=0
var hunt_goal=Vector2.ZERO
var hunt_case
var source
func start():
 root.size=Vector2i(540,960);root.content_scale_size=root.size
 body_shape.radius=15;game=Game.new();root.add_child(game);game.start_level(42);game.resume();game.sound.muted=true
 game.player.hp=100000;game.player.max_hp=100000
 hunt_case=game.level.model.investigation;set_goal(hunt_case.people["witness-0"].position)
 physics_frame.connect(step)
func set_goal(goal):
 hunt_goal=goal;route=game.pursuit.road.route(game.player.position,goal);route_cursor=0;path_points.clear()
func step():
 if finishing:return
 ticks+=1
 if ticks>150000:print("HUNT TIMEOUT stage=",hunt_stage," pos=",game.player.position," goal=",hunt_goal);end(1);return
 if game.mode in ["comic","cutscene","victory"]:
  print("HUNT PATH COMPLETE ticks=",ticks," simulated_seconds=",game.elapsed," discovered=",hunt_case.found," journal=",hunt_case.journal.size());end(0);return
 if game.mode!="playing":game.resume();return
 if hunt_stage in [0,1]:
  var moving=hunt_case.people["witness-%d"%hunt_stage].position
  if hunt_goal.distance_to(moving)>120:set_goal(moving)
  else:hunt_goal=moving
 if game.player.position.distance_to(hunt_goal)<65:
  if hunt_stage in [0,1]:
   var id="witness-%d"%hunt_stage
   var npc=game.nearby_npc()
   if npc==null or npc.case_id!=id:
    game.controls.left_id=0;game.controls.movement=game.player.navigation.direction(game,game.player.position,hunt_goal,1.0/60);return
   game.interact()
   game.view.conversation(npc,hunt_case.talk(id,"What do you know about Trump?"));game.resume()
   print("HUNT talked ",id," pos=",game.player.position)
   hunt_stage+=1
   if hunt_stage==1:set_goal(hunt_case.people["witness-1"].position)
   else:set_goal(hunt_case.clues["paper-4"].position)
  elif hunt_stage==2:
   game.interact();game.resume()
   if not hunt_case.clues["paper-4"].found:print("HUNT evidence not collected");end(1);return
   print("HUNT evidence collected after ambush escape")
   hunt_stage=3;set_goal(game.trump.position)
  else:
   game.interact()
   if hunt_case.found:print("HUNT TARGET FOUND");end(0);return
  return
 while route_cursor<route.size() and game.player.position.distance_to(route[route_cursor])<65:route_cursor+=1
 var waypoint=route[route_cursor] if route_cursor<route.size() else hunt_goal
 # Reach the road's approach before trying an interior across a chunk boundary.
 if route_cursor>=route.size():waypoint=hunt_goal
 var move=game.player.navigation.direction(game,game.player.position,waypoint,1.0/60)
 game.controls.left_id=0;game.controls.movement=move
 game.controls.right_id=-1
 # This fixture deliberately avoids combat input to avoid killing interviewed civilians.
 if ticks%3600==0:print("HUNT stage=",hunt_stage," pos=",game.player.position," goal=",waypoint," movement=",move)
