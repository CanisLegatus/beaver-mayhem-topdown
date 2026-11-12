extends SceneTree
const Game=preload("res://scripts/game.gd")
var game
var failed=false
func _initialize():call_deferred("run")
func frames(n):
 for i in range(n):await physics_frame
func run():
 game=Game.new();root.add_child(game);game.start_level(20261112);game.view.panel.hide();game.sound.muted=true
 var trump_id=game.trump.get_instance_id()
 var peak_nodes=0;var peak_enemies=0;var peak_chunks=0
 var start_memory=Performance.get_monitor(Performance.MEMORY_STATIC)
 # Fixture traversal stresses stream/revisit lifetime; it is not a human playthrough.
 for i in range(96):
  var cell=Vector2i(2+(i*7)%12,2+(i*5)%11)
  game.player.position=Vector2(cell)*800+Vector2(400,440)
  game.level.stream_at(game.player.position)
  await frames(12)
  var actors=game.level.enemy_count()
  peak_nodes=maxi(peak_nodes,int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)));peak_enemies=maxi(peak_enemies,actors);peak_chunks=maxi(peak_chunks,game.level.loaded.size())
  if actors>game.level.max_enemies or game.level.loaded.size()>9 or game.trump.get_instance_id()!=trump_id:failed=true
  # Suppress only attacks during fixture traversal; ordinary live AI has separate coverage.
  for actor in game.level.active_enemies:
   if is_instance_valid(actor):actor.set_physics_process(false)
 print("STREAM visits=96 peak_nodes=",peak_nodes," peak_enemies=",peak_enemies," peak_chunks=",peak_chunks," generation_ms=",game.level.generation_ms," peak_chunk_ms=",game.level.max_chunk_ms," build_ms=",game.level.max_build_ms," population_ms=",game.level.max_population_ms," memory_start=",start_memory," memory_end=",Performance.get_monitor(Performance.MEMORY_STATIC))
 print("PASS streaming bounds and unique NPC" if not failed else "FAIL streaming bounds")
 game.queue_free();await frames(4);await create_timer(.6).timeout;OS.delay_msec(250);await frames(3);quit(1 if failed else 0)
