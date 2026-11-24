extends SceneTree
const Game=preload("res://scripts/game.gd")

func _initialize():run.call_deferred()

func run():
 var game=Game.new()
 root.add_child(game)
 game.start_level(42,1)
 game.resume()
 game.strategy.set_process(false)
 var state=game.strategy.state
 var v=state.fleet.available("zone-0-3","infantry")[0]
 var spot:Vector2=game.level.model.spawn
 for x in [0,150,-150,280,-280]:
  var candidate=game.level.model.spawn+Vector2(x,-130)
  if not game.level.blocked(candidate,74):
   spot=candidate
   break
 game.player.position=spot-Vector2(250,0)
 v.position=spot
 v.heading=0.0
 v.status="Unloading"
 var wall=Rect2(spot+Vector2(46,-95),Vector2(75,190))
 game.level.solid(wall)
 await physics_frame
 await physics_frame
 var right=spot+Vector2(61,-22)
 var used=[]
 for i in range(3):
  var point=game.strategy.vehicle_exit(v,right,used)
  if point.is_finite():used.append(point)
 var ok=used.size()==3 and used.all(func(p):return not wall.grow(17).has_point(p))
 print("PASS " if ok else "FAIL ","an actual wall across one side leaves three distinct foot exits",used)
 game.queue_free()
 await process_frame
 quit(0 if ok else 1)
