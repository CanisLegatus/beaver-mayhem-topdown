extends SceneTree
const Game=preload("res://scripts/game.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const TEST_SAVE="user://family-roulette-validation.dat"
var game
var failures:=0
var checks:=0

func _initialize()->void:
 call_deferred("_run")

func check(ok:bool, description:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL family: "+description)

func _run()->void:
 game=Game.new()
 root.add_child(game)
 await process_frame
 game.sound.muted=true
 var old_hp:int=game.player.hp
 var body:float=game.player.body_radius
 var hurt:float=game.player.hurt_radius
 var old_world:Node=game.world
 check(game.mode=="menu", "real front menu is visible")
 var menu=game.view.panel.get_node("FrontMenu")
 menu.actions["NewGame"].pressed.emit()
 var wheel=game.roulette
 check(game.mode=="family_roulette" and wheel!=null and not game.simulating(), "new game opens roulette on frozen world")
 check(not game.view.hud.visible and wheel.size.is_equal_approx(Vector2(960,540)), "roulette fills safe menu canvas and hides HUD")
 check(wheel.portraits.size()==10 and not wheel.portraits.has(null), "ten different full-figure textures loaded")
 for i in range(5):check(wheel.sounds[i].stream!=null,"sound "+str(i)+" imported")
 var winner:int=wheel.winner_id
 wheel.back.pressed.emit()
 check(game.mode=="menu" and game.roulette==null and game.player_look_id==4, "back cancels without changing save or player")
 game.view.panel.get_node("FrontMenu").actions["NewGame"].pressed.emit()
 wheel=game.roulette
 check(wheel.winner_id==winner,"returning cannot change the pending roll")
 wheel.action.pressed.emit()
 wheel.action.pressed.emit()
 check(wheel.stage==1 and not game.simulating(),"first press starts and repeated press cannot skip")
 wheel.set_process(false)
 for i in range(36):wheel._process(0.1)
 wheel._process(0.4)
 check(wheel.stage==2 and posmod(int(wheel.track),10)+1==winner,"visible stopped card is actual result")
 wheel.action.pressed.emit()
 check(game.mode=="playing" and game.roulette==null and game.player_look_id==winner,"confirmation starts play with the drawn outfit")
 check(game.world==old_world and game.player.hp==old_hp and game.player.body_radius==body and game.player.hurt_radius==hurt,"look does not affect HP/world/collision")
 for i in range(1,11):
  game.set_player_look(i)
  if i==4:
   check(game.player.visual.texture==game.player.frames[0] and game.player.frames.size()==6,"classic uses exact original animation atlas")
  else:
   check(game.player.visual.texture.resource_path=="res://assets/family/sprites/%02d.png"%i,"each cosmetic applies its own overhead sprite")
 var counts:Dictionary={}
 for i in range(4000):
  var value:int=game.draw_player_look()
  counts[value]=counts.get(value,0)+1
 check(counts.size()==10 and counts.values().min()>300 and counts.values().max()<510,"all ten outcomes hit in seeded-scale draw test")
 var store=Save.new()
 check(store.save_game(game,TEST_SAVE)==OK,"save with look metadata")
 game.set_player_look(1)
 check(store.load_game(game,TEST_SAVE)==OK and game.player_look_id==10,"load restores stored cosmetic")
 game.player.dead=true
 game.strategy.respawn()
 check(game.player_look_id==10 and game.player.visual.texture.resource_path.ends_with("/10.png"),"respawn retains selected look")
 var file=FileAccess.open(TEST_SAVE,FileAccess.READ)
 var old:Dictionary=file.get_var(false);file.close()
 old.erase("look_id")
 file=FileAccess.open(TEST_SAVE,FileAccess.WRITE);file.store_var(old);file.close()
 check(store.load_game(game,TEST_SAVE)==OK and game.player_look_id==4,"older v4 save without cosmetic keeps classic")
 DirAccess.remove_absolute(TEST_SAVE)
 root.remove_child(game);game.queue_free()
 await process_frame
 print("Family roulette: %d checks, %d failures" % [checks,failures])
 quit(1 if failures>0 else 0)
