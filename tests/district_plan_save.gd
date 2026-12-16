extends SceneTree
## On an isolated XDG_DATA_HOME run: godot --headless --path . --script tests/district_plan_save.gd -- --district-world-next --seed=42
const Game=preload("res://scripts/game.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
var failures:=0
var checks:=0

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL Plan slot: ",message)

func _run()->void:
 if OS.get_environment("XDG_DATA_HOME").is_empty():
  printerr("FAIL Plan slot: use an isolated XDG_DATA_HOME");quit(1);return
 if [Save.PATH,Save.DISTRICT_PATH,Save.DISTRICT_STREETS_PATH,Save.DISTRICT_PLAN_PATH,Save.DISTRICT_LARGE_TEST_PATH].any(FileAccess.file_exists):
  printerr("FAIL Plan slot: isolated data folder is not fresh");quit(1);return
 var g=Game.new()
 root.add_child(g)
 await process_frame
 var large:bool="--large-district-test" in OS.get_cmdline_user_args()
 var generation:=10 if large else 9
 var slot:=Save.DISTRICT_LARGE_TEST_PATH if large else Save.DISTRICT_PLAN_PATH
 var other_slot:=Save.DISTRICT_PLAN_PATH if large else Save.DISTRICT_LARGE_TEST_PATH
 _check(g.level.model.generation==generation and g.world_seed==42,"explicit pilot flag, not regular launch")
 if g.level.model.generation!=generation:quit(1);return
 var house=g.level.home_site.door
 var position=g.player.position
 var plan:Dictionary=g.level.model.district_pilot.duplicate(true)
 _check(not plan.is_empty(),"the new world includes actual planned addresses")
 g.money=659
 var storage=Save.new()
 _check(storage.save_game(g)==OK,"normal save on Gen %d"%generation)
 _check(FileAccess.file_exists(slot)
  and not FileAccess.file_exists(other_slot)
  and not FileAccess.file_exists(Save.DISTRICT_STREETS_PATH)
  and not FileAccess.file_exists(Save.DISTRICT_PATH)
  and not FileAccess.file_exists(Save.PATH),"new slot only, legacy untouched")
 g.money=3
 g.load_game()
 _check(g.level.model.generation==generation and g.money==659,"normal load chooses the new slot, restores money")
 _check(g.level.home_site.door==house and g.player.position.distance_to(position)<.3,"original seed preserved and home address fixed")
 _check(g.level.model.district_pilot==plan,"same district roles, parcels and footpaths after the native load")
 if large:
  var state=g.strategy.state
  _check(state.topology.valid_territories(state.territories) and g.level.model.chunks.size()==2209,"complete new topology is restored")
  var snapshot:Dictionary=state.snapshot()
  snapshot.territories=snapshot.territories.duplicate(true)
  snapshot.territories["zone-0-0"].cells[0]=Vector2i(1,1)
  _check(not state.valid_payload(snapshot,10),"malformed enlarged slot is rejected, without transplanting old coordinates")
  _check(g.level.loaded.size()<=9,"restored player uses the same streaming radius")
 g.queue_free()
 await process_frame
 print("District plan save: ",checks," checks, ",failures," failures.")
 quit(1 if failures else 0)
