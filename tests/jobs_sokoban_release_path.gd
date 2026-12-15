extends SceneTree
# Current production touch surface and disk save/load buttons. The only debug
# setup puts the avatar by the real warehouse doorway in an isolated seed.
const Game=preload("res://scripts/game.gd")
const Depot=preload("res://scripts/jobs/warehouse.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const DIR=["←","↑","→","↓"]
var game
var board
var checks:=0
var bad:=0
var touched:=0
var minimum:=Vector2(INF,INF)

func _initialize()->void:_run.call_deferred()

func check(ok:bool,what:String)->bool:
 checks+=1
 if not ok:bad+=1;printerr("FAIL sokoban release: ",what)
 return ok

func frames(n:=3)->void:
 for i in n:await process_frame

func get_button(node:Node,caption:String,include_disabled:=false)->Button:
 if not is_instance_valid(node):return null
 if node is Button and node.is_visible_in_tree() and (include_disabled or not node.disabled) and node.text.begins_with(caption):return node
 for child:Node in node.get_children():
  var found:=get_button(child,caption,include_disabled)
  if found:return found
 return null

func text_has(node:Node,part:String)->bool:
 if not is_instance_valid(node):return false
 if node is Label and node.is_visible_in_tree() and node.text.contains(part):return true
 for child:Node in node.get_children():
  if text_has(child,part):return true
 return false

func coords(pos:Vector2)->void:
 for down in [true,false]:
  var t:=InputEventScreenTouch.new()
  t.index=7;t.pressed=down;t.position=pos
  root.push_input(t,true)
  await process_frame
 await frames()
 touched+=1

func tap(target:Button,caption:String)->bool:
 if not check(is_instance_valid(target) and not target.disabled,caption+" enabled"):return false
 var r:=target.get_global_rect()
 if not check(root.get_visible_rect().grow(.7).encloses(r) and r.size.x>=(44 if caption=="Pause" else 46) and r.size.y>=38,caption+" inside and usable: "+str(r)):return false
 minimum=minimum.min(r.size)
 await coords(r.get_center())
 return true

func press(caption:String)->bool:return await tap(get_button(game.view.panel,caption),caption)

func pause_screen()->bool:
 if not await tap(game.view.hud.pause_button,"Pause"):return false
 return check(game.mode=="paused","actual normal pause")

func open_jobs()->bool:
 if not await pause_screen():return false
 if not await press("РАБОТА"):return false
 return check(game.mode=="jobs" and is_instance_valid(board.screen),"normal jobs screen")

func _disabled(caption:String)->bool:
 var b:=get_button(game.view.panel,caption,true)
 return b!=null and b.disabled

func _fixture() -> void:
 game=Game.new();root.add_child(game);await process_frame
 game.start_level(42,8);game.resume();game.sound.muted=true;game.set_immortal(true)
 board=game.work_board
 var place:Dictionary=board.nearest("loader",game.player.position)
 if not check(not place.is_empty(),"seed 42 available warehouse"):return
 game.player.position=place.approach
 game.level.stream_at(place.approach,true)
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 game.external_action_age=0.0;board.timer=0.
 await physics_frame;await frames()

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1200 if "wide" in OS.get_cmdline_user_args() else 960,540)
 await _fixture()
 if bad>0:quit(1);return
 var initial_cash:int=game.money
 if not await open_jobs():quit(1);return
 if not await press("Грузчик"):quit(1);return
 if not check(text_has(board.screen,"Рампа  01 / 24") and _disabled("Назад") and _disabled("Дальше"),"new career starts with only ramp 1 unlocked"):quit(1);return
 if not await press("Начать смену"):quit(1);return
 if not check(board.contract.id=="loader" and board.contract.shift.level==0 and board.screen.page=="shift","first map started by real hiring button"):quit(1);return
 var path:=Depot.solution(board.contract.shift)
 if not check(path.size()==3,"first ramp genuinely solvable in three prescribed pushes"):quit(1);return
 if not await press(DIR[path[0]]):quit(1);return
 var after_first:Dictionary=board.contract.shift.duplicate(true)
 if not await press(DIR[path[1]]):quit(1);return
 var almost:Dictionary=board.contract.duplicate(true)
 if not check(almost.shift.steps==2 and almost.shift.pushes==2 and almost.shift.undo.size()==2 and game.money==initial_cash,"two real pushes, one left, no pay"):quit(1);return
 if not await press("К смене"):quit(1);return
 if not await press("На улицу"):quit(1);return
 if not await pause_screen():quit(1);return
 await frames(30)
 if not check(board.contract==almost and game.money==initial_cash,"ordinary pause freezes exact board and wallet"):quit(1);return
 if not await press("SAVE GAME"):quit(1);return
 var f:=FileAccess.open(Save.DISTRICT_STREETS_PATH,FileAccess.READ)
 if not check(f!=null,"real SAVE GAME writes to isolated V4 campaign slot"):quit(1);return
 var disk:Variant=f.get_var(false);f.close()
 if not check(disk is Dictionary and disk.version==4 and disk.civil_jobs.active==almost,"disk has exact active second push and full undo history"):quit(1);return
 if not await press("RETURN"):quit(1);return
 if not await pause_screen():quit(1);return
 if not await press("LOAD GAME"):quit(1);return
 board=game.work_board
 if not check(board.contract==almost and game.money==initial_cash,"real LOAD GAME restores exact board, identity, crate positions, undo and wallet"):quit(1);return
 if not await press("RETURN"):quit(1);return
 if not await open_jobs():quit(1);return
 if not check(board.screen.page=="shift","same active warehouse shift reopens"):quit(1);return
 if not await press("Отменить ход"):quit(1);return
 var now:Dictionary=board.contract.shift
 if not check(now.hero==after_first.hero and now.boxes==after_first.boxes and now.steps==1 and now.pushes==1 and now.undo==after_first.undo,
  "post-load Undo rewinds one actual push, counts and crate positions"):quit(1);return
 if not await press(DIR[path[1]]):quit(1);return
 var last:=get_button(game.view.panel,DIR[path[2]])
 if not check(last!=null,"last push is still reachable at restored state"):quit(1);return
 var final_at:=last.get_global_rect().get_center()
 if not await tap(last,"Final push"):quit(1);return
 if not check(board.screen.page=="receipt" and board.contract.is_empty() and board.completed.get("loader",0)==1,"one receipt for completed work"):quit(1);return
 if not check(game.money==initial_cash+45 and board.records.get(0)==[3,3,3] and board.last_level()==1,
  "exactly $45 once, gold record and next level unlocked"):quit(1);return
 await coords(final_at);await coords(final_at);await frames(12)
 if not check(game.money==initial_cash+45 and board.completed.loader==1,"repeat touches at final push cannot duplicate pay"):quit(1);return
 if not await press("К работе"):quit(1);return
 if not await press("Грузчик"):quit(1);return
 if not check(text_has(board.screen,"Рампа  02 / 24") and _disabled("Дальше"),"load progression defaults to unlocked second ramp; third remains locked"):quit(1);return
 if not await press("Назад"):quit(1);return
 if not check(text_has(board.screen,"Рампа  01 / 24") and text_has(board.screen,"Золото") and not _disabled("Дальше"),"first ramp remains selectable with earned gold and next arrow"):quit(1);return
 if not await press("Дальше"):quit(1);return
 if not check(text_has(board.screen,"Рампа  02 / 24"),"touch selects second ramp again"):quit(1);return
 if not await press("Начать смену"):quit(1);return
 if not check(board.contract.shift.level==1 and board.contract.shift.steps==0,"next map starts from its own blank board"):quit(1);return
 for d:String in DIR:
  var btn:=get_button(game.view.panel,d)
  check(btn!=null and root.get_visible_rect().encloses(btn.get_global_rect()) and btn.size.y>=60,"next map direction touch reachable "+d)
 game.queue_free();await frames()
 print("Sokoban release touch/paused V4: ",checks-bad,"/",checks,", ",touched," touches, ",root.size,", min tested rect ",minimum)
 quit(1 if bad else 0)
