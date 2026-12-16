extends SceneTree
## The actual front menu must expose the released large world and its V4.
## godot --headless --path . --fixed-fps 60 -s tests/large_district_launch.gd -- --large-district-test --seed=42
const Game=preload("res://scripts/game.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const Tap=preload("res://tests/field_hud_tap.gd")
var g
var passed:=0
var failed:=0

func _initialize()->void:_run.call_deferred()
func check(ok:bool,what:String)->bool:
 if ok:passed+=1
 else:failed+=1;printerr("FAIL Large launch: ",what)
 return ok
func menu(id:String)->Button:
 var view=g.view.panel.get_node_or_null("FrontMenu")
 return view.get_node_or_null(id) if view!=null else null
func frames(n:=3)->void:
 for i in n:await process_frame
func _run()->void:
 var old_slots: Array[String]=[Save.PATH,Save.DISTRICT_PATH,Save.DISTRICT_STREETS_PATH,Save.DISTRICT_PLAN_PATH]
 if OS.get_environment("XDG_DATA_HOME").is_empty() or old_slots.any(FileAccess.file_exists) or FileAccess.file_exists(Save.DISTRICT_LARGE_TEST_PATH):
  printerr("Use a fresh dedicated XDG_DATA_HOME");quit(2);return
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=true
 check(Game.campaign_generation(PackedStringArray(),true)==10 and Game.campaign_generation(PackedStringArray(),false)==6,"export and editor use their intended versions")
 check(Game.campaign_generation(PackedStringArray(["--legacy-world"]),true)==1 and Game.campaign_generation(PackedStringArray(["--district-world"]),true)==8,"explicit old world choices retain their generator")
 g=Game.new();root.add_child(g)
 await frames()
 if not check(g.level.model.generation==10 and g.level.model.chunk_count==47,"ordinary opt-in test startup, same generator as exported World Edition"):quit(1);return
 g.show_screen("menu")
 await frames()
 var keep:=menu("Continue")
 if not check(is_instance_valid(keep) and keep.disabled,"Continue correctly disabled on empty installation"):quit(1);return
 await Tap.tap(menu("Load"))
 if not check(g.mode=="menu_load" and is_instance_valid(menu("Slot3")),"actual Load button exposes new slot"):quit(1);return
 var extra:=menu("Slot3")
 check(extra.disabled and extra.size.y>=48. and not extra.get_global_rect().intersects(menu("Back").get_global_rect()),"empty new slot is disabled, size and layout safe")
 check(menu("Slot0").disabled and menu("Slot1").disabled and menu("Slot2").disabled,"previous three actual slots remain, empty and separate")
 await Tap.tap(menu("Back"))
 await Tap.tap(menu("NewGame"))
 if not check(g.mode=="family_roulette" and is_instance_valid(g.roulette),"real New Game tap opens existing appearance roulette"):quit(1);return
 var reel=g.roulette
 var drawn:int=reel.winner_id
 await Tap.tap(reel.action)
 for i in 420:
  if reel.stage==2 and not reel.action.disabled:break
  await process_frame
 if not check(reel.stage==2 and not reel.action.disabled,"ordinary frames finish the roulette and unlock confirmation"):quit(1);return
 await Tap.tap(reel.action)
 if not check(g.mode=="playing" and g.level.model.generation==10 and g.player_look_id==drawn,"roulette enters the same big campaign with chosen look"):quit(1);return
 g.money=117
 g.save_game()
 check(FileAccess.file_exists(Save.DISTRICT_LARGE_TEST_PATH) and not old_slots.any(FileAccess.file_exists),"normal Save doesn't overwrite any legacy slot")
 g.show_screen("menu")
 await frames()
 var keep2:=menu("Continue")
 if not check(is_instance_valid(keep2) and not keep2.disabled,"default Continue discovers the new slot"):quit(1);return
 g.money=0
 await Tap.tap(keep2)
 check(g.mode=="playing" and g.money==117 and g.player_look_id==drawn and g.level.model.generation==10,"native Continue restores Gen10 wallet and look")
 g.show_screen("menu")
 await frames()
 await Tap.tap(menu("Load"))
 if not check(is_instance_valid(menu("Slot3")) and not menu("Slot3").disabled,"explicit new slot appears populated"):quit(1);return
 g.money=0
 await Tap.tap(menu("Slot3"))
 check(g.mode=="playing" and g.money==117 and g.level.model.topology.province_cells==5,"explicit slot also loads Gen10 without remapping")
 g.queue_free()
 await frames()
 print("Large world front menu: ",passed,"/",passed+failed)
 quit(1 if failed>0 else 0)
