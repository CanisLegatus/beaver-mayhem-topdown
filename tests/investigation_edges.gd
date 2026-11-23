extends SceneTree
const Game=preload("res://scripts/game.gd")
const Store=preload("res://scripts/investigation/save_store.gd")
var errors=0
func _initialize():call_deferred("run")
func check(ok,text):
 if ok:print("PASS ",text)
 else:errors+=1;push_error("FAIL "+text)
func run():
 var game=Game.new();root.add_child(game);game.start_level(42);game.resume()
 await physics_frame;await physics_frame
 var data=game.level.model.investigation
 var target=game.trump.position
 data.talk("witness-1","What do you know about Trump?")
 var event=data.events["witness-1"];event.phase="active"
 var fake=game.create_enemy("engineer",Vector2(2000,2000));game.pursuit.register(fake,event.group);fake.set_physics_process(false)
 game.player.position=Vector2(11000,11000)
 var controller
 for child in game.world.get_children():
  if child.get_script()==preload("res://scripts/investigation/events.gd"):controller=child
 controller._process(.1)
 check(event.phase=="escaped" and data.people["witness-1"].state=="PLAYER_ESCAPED","escape resolves event without requiring combat victory")
 for person in data.people.values():person.alive=false
 check(data.validate().is_empty(),"critical mutation: all witnesses dead retains reachable evidence")
 var clue=data.inspect("paper-6")
 check(clue.contains(data.district(game.level.model.trump.cell)) and target==game.trump.position,"physical target exists before clues and is never spawned by progress")
 var rng=RandomNumberGenerator.new();rng.seed=42;var sizes={};var quiet=0
 for i in range(3000):
  var size=game.level.encounter_size(rng,"suburb");sizes[size]=true
  if size==0:quiet+=1
 var all=true
 for size in range(1,13):all=all and sizes.has(size)
 check(all and quiet>0,"configurable encounters cover all sizes 1–12 and quiet areas")
 var store=Store.new();var path="user://invalid-case-test.dat"
 var file=FileAccess.open(path,FileAccess.WRITE);file.store_var({"version":999});file.close()
 var seed_before=game.world_seed
 check(store.load_game(game,path)==ERR_FILE_UNRECOGNIZED and seed_before==game.world_seed,"unknown save version is rejected without changing session")
 DirAccess.remove_absolute(path)
 game.view.toggle_map()
 check(game.mode=="map" and game.view.strategy_view.current_tab=="territory","world map opens during investigation")
 game.resume()
 game.player.position=target+Vector2(0,40);game.level.stream_at(target,true)
 game.interact()
 check(data.found and game.mode=="comic","target can be found without a mandatory dialogue chain; original comic is preserved")
 game.queue_free();await physics_frame;await physics_frame;quit(errors)
