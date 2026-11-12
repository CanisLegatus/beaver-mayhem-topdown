extends SceneTree
const Game=preload("res://scripts/game.gd")
var game
var failed=0
func _initialize():call_deferred("run")
func frames(n):
 for i in range(n):await physics_frame
func path_ok(chunk,from:Vector2,to:Vector2)->bool:
 var base=Vector2(chunk.data.cell)*800
 var a=Vector2i((from-base)/40);var b=Vector2i((to-base)/40)
 if chunk.nav.is_point_solid(a) or chunk.nav.is_point_solid(b):return false
 return chunk.nav.get_point_path(a,b).size()>=1
func run():
 game=Game.new();root.add_child(game)
 for value in range(101,121):
  game.start_level(value)
  for info in [game.level.model.tavern,game.level.model.trump]:
   game.player.position=info.position;game.level.stream_at(info.position,true)
   var chunk=game.level.loaded[info.cell]
   if not path_ok(chunk,Vector2(info.cell)*800+Vector2(400,440),info.position):failed+=1;push_error("NPC path unavailable seed "+str(value))
  await frames(2)
 print("NPC reachability: ",40-failed,"/40 paths across 20 seeds")
 game.queue_free();await frames(4);await create_timer(.6).timeout;quit(1 if failed else 0)
