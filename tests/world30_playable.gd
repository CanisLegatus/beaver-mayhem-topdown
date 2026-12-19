extends SceneTree
# Cold process, no previous user data. Identical probe also works in the archived ×10 source.
# The APK menu and the smoke route use the same Play/Resume handler and player locomotion.
const MainScene = preload("res://scenes/main.tscn")
var failed := false

func _initialize() -> void:
 call_deferred("_probe")

func verify(ok:bool, label:String) -> bool:
 print("PASS " if ok else "FAIL ", label)
 if not ok: failed = true
 return ok

func _probe() -> void:
 var gen12 := "--world-30x-experiment" in OS.get_cmdline_user_args()
 var game = MainScene.instantiate()
 root.add_child(game)
 var timeout_at := Time.get_ticks_msec() + 260000
 while (game.level == null or game.mode == "loading") and Time.get_ticks_msec() < timeout_at:
  await process_frame
 if not verify(is_instance_valid(game.level) and is_instance_valid(game.player), "playable level and player installed"):
  quit(1);return
 if not gen12 and game.mode == "playing": game.show_screen("menu") # ×10 proof flag skips this UI after boot.
 var button = game.view.panel.get_node_or_null("FrontMenu/NewGame")
 if not verify(game.mode == "menu" and button != null, "actual New Game action available"):
  quit(1);return
 button.pressed.emit()
 var wheel = game.roulette
 if not verify(is_instance_valid(wheel), "new game opened the appearance roulette"):
  quit(1);return
 wheel.action.pressed.emit()
 while (wheel.stage != 2 or wheel.action.disabled) and Time.get_ticks_msec() < timeout_at: await process_frame
 if not verify(wheel.stage == 2 and not wheel.action.disabled, "roulette finished"):quit(1);return
 wheel.action.pressed.emit()
 if not verify(game.mode == "playing", "campaign controls unlocked"):
  quit(1);return
 var start:Vector2 = game.player.position
 for direction in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
  # Send movement through the exact stick inputs consumed by player locomotion; never move the player directly.
  game.controls.left_id = 0
  game.controls.movement = direction
  for i in 4: await physics_frame
  if game.player.position.distance_to(start) > 0.1: break
 game.controls.reset()
 if not verify(game.player.position.distance_to(start) > 0.1, "input moved the player"):
  quit(1);return
 print("WORLD_PLAYABLE generation=", game.level.model.generation, " seed=", game.world_seed)
 var model = game.level.model
 verify(model.generation == (12 if gen12 else 11), "selected the expected world")
 verify(game.world_seed == 60, "canonical seed")
 verify(not game.level.loaded.is_empty() and game.level.loaded.size() <= 9, "bounded initial scene ring")
 if gen12:
  var pack = model.get("world_pack")
  if verify(pack != null, "using baked map store"):
   var reads:int = pack.page_reads
   var resident:int = pack.cache.size()
   print("WORLD_RESIDENCY reads=", reads, " resident=", resident, " scenes=", game.level.loaded.size())
   verify(reads > 0 and reads < 100 and resident <= 36, "cold start did not hydrate whole world")
  verify(game.strategy.state.validate().is_empty(), "valid political state")
 if gen12 and "--save-proof" in OS.get_cmdline_user_args():
  await _save_probe(game)
 game.queue_free()
 await process_frame
 await process_frame
 quit(2 if failed else 0)

func _save_probe(game) -> void:
 # The runner always sets a fresh isolated XDG_DATA_HOME. Never run this write test in normal user data.
 if not verify(OS.get_environment("WORLD30_ISOLATED_QA") == "1", "isolated save sandbox"):
  return
 var saves = load("res://scripts/investigation/save_store.gd").new()
 var path:String = "user://woodland-world-30x-fixed-v1.dat"
 var protected_slots = [saves.PATH,saves.DISTRICT_PATH,saves.DISTRICT_STREETS_PATH,saves.DISTRICT_PLAN_PATH,saves.DISTRICT_LARGE_TEST_PATH,saves.WORLD_10X_PATH]
 for slot in protected_slots:
  if not verify(not FileAccess.file_exists(slot), "empty isolated slot "+str(slot)): return
  var sentinel = FileAccess.open(slot,FileAccess.WRITE)
  sentinel.store_string("unchanged:"+str(slot));sentinel.close()
 var expected_money:int = game.money + 317
 game.money = expected_money
 var pos:Vector2 = game.player.position
 game.save_game()
 if not verify(FileAccess.file_exists(path), "saved to world30 slot"):return
 game.money = 0
 game.load_game()
 verify(game.money == expected_money and game.player.position.distance_to(pos) < 1 and game.level.model.generation == 12, "campaign save/load round trip")
 verify(not FileAccess.file_exists(path+".tmp"), "atomic save completed")
 for slot in protected_slots:
  verify(FileAccess.get_file_as_string(slot) == "unchanged:"+str(slot), "preserved "+str(slot))
