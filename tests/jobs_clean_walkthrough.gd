extends SceneTree
# Android-style touch through the production job offer and controls. SaveStore
# writes to an isolated local fixture. No calls to Cleaner.turn or board.action
# for a paid order. Only initial placement by the real doorway is a fixture.
const Game=preload("res://scripts/game.gd")
const C=preload("res://scripts/jobs/clean_shift.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const FIXTURE="user://clean-mid-shift.dat"
var game
var board
var tested:=0
var failures:=0
var inputs:=0

func _initialize()->void:_run.call_deferred()

func check(ok:bool,msg:String)->bool:
 tested+=1
 if not ok:failures+=1;printerr("FAIL cleaner UI: ",msg)
 return ok

func frames(n:=3)->void:
 for i in n:await process_frame

func node_for(node:Node,key:Variant)->Button:
 if not is_instance_valid(node):return null
 if node is Button and not node.disabled and node.is_visible_in_tree():
  if (key is int and node.get_meta("shift_action",-1)==key) or (key is String and node.text.begins_with(key)):return node
 for child:Node in node.get_children():
  var found:=node_for(child,key)
  if found:return found
 return null

func tap(button:Button,key:Variant)->bool:
 if not check(is_instance_valid(button),"button %s exists and is enabled"%str(key)):return false
 var r:=button.get_global_rect()
 if not check(root.get_visible_rect().grow(.7).encloses(r) and r.size.y>=43 and (not key is int or r.size.y>=46),
  "touch target visible and clear: %s (%s)"%[str(key),str(r)]):return false
 for down in [true,false]:
  var t:=InputEventScreenTouch.new()
  t.index=7;t.pressed=down;t.position=r.get_center()
  root.push_input(t,true)
  await process_frame
 await frames()
 inputs+=1
 return true

func press(key:Variant)->bool:return await tap(node_for(game.view.panel,key),key)

func open_jobs()->bool:
 if not await tap(game.view.hud.pause_button,"Pause"):return false
 if not check(game.mode=="paused","normal pause opened"):return false
 if not await press("РАБОТА"):return false
 return check(game.mode=="jobs" and is_instance_valid(board.screen),"normal jobs page opened")

func _hire(tier:int)->bool:
 if not await open_jobs():return false
 if not await press("Уборщик"):return false
 if not await press("Начать смену"):return false
 return check(board.screen.page=="shift" and board.contract.get("id","")=="cleaner" and board.contract.shift.tier==tier,"hire opens the expected puzzle tier")

func _restart()->bool:
 if not await press("Заново"):return false
 # Allow a future confirmation panel, but do not require one.
 var confirmation:=node_for(game.view.panel,"Перезапустить")
 if confirmation!=null:
  if not await tap(confirmation,"Restart confirmation"):return false
 return check(board.contract.shift.moves==0 and board.contract.debit==3 and board.contract.shift.tier==1,"restart exact work order with published $3 debit")

func _finish(path:Array,cash:int,tier:int,paid:int)->bool:
 for i in path.size():
  if not await press(path[i]):return false
  if i<path.size()-1 and not check(board.screen.page=="shift" and game.money==cash,"cash unchanged before checking in at a station"):return false
 if not check(board.screen.page=="receipt" and board.contract.is_empty() and board.completed.cleaner==tier+1,"end with a single receipt and no active contract"):return false
 if not check(game.money==cash+paid,"wallet receives exactly $%d once"%paid):return false
 for i in 10:await process_frame
 return check(game.money==cash+paid,"ordinary frame progression cannot pay again")

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1200 if "wide" in OS.get_cmdline_user_args() else 960,540)
 game=Game.new();root.add_child(game);await process_frame
 game.start_level(42,8);game.resume();game.sound.muted=true;game.set_immortal(true)
 board=game.work_board
 board.hiring=preload("res://scripts/jobs/catalog.gd").LIST.keys() # Internal test fixture.
 var place:Dictionary=board.nearest("cleaner",game.player.position)
 if not check(not place.is_empty(),"seed 42 has valid hospital/shop/barn employer"):quit(1);return
 game.player.position=place.approach
 game.level.stream_at(place.approach,true)
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 game.external_action_age=0.0;board.timer=0.
 await physics_frame;await frames()
 if not await _hire(0):quit(1);return
 var cash:int=game.money
 var path:Array=board.contract.shift.reference.duplicate()
 if not await press(path[0]):quit(1);return
 if not await press(C.UNDO):quit(1);return
 if not check(board.contract.shift.moves==0 and board.contract.shift.charge==4
  and board.contract.shift.dirty.size()==board.contract.shift.total,"touch undo reverses both position and resources"):quit(1);return
 for i in 12:
  if not await press(path.pop_front()):quit(1);return
 var snapshot:Dictionary=board.contract.duplicate(true)
 if not await press("К смене"):quit(1);return
 if not await press("На улицу"):quit(1);return
 if not check(game.mode=="playing","street mode is restorable"):quit(1);return
 var store:=Save.new()
 if not check(store.save_game(game,FIXTURE)==OK and store.load_game(game,FIXTURE)==OK,"SaveStore wrote and reopened the actual V4 file"):quit(1);return
 board=game.work_board
 board.hiring=preload("res://scripts/jobs/catalog.gd").LIST.keys() # Internal test fixture.
 await frames()
 if not check(board.contract==snapshot and game.money==cash,"entire seeded active order, route history, stains, charge, tool and wallet restored"):quit(1);return
 if not await open_jobs():quit(1);return
 if not check(board.screen.page=="shift","same employer resumes active job"):quit(1);return
 if not await _finish(path,cash,0,40):quit(1);return
 if not await press("На улицу"):quit(1);return

 # Second shift proves progression and the intentional restart cost (no new
 # random route and no underhanded debit merely for a mistaken move).
 if not await _hire(1):quit(1);return
 cash=game.money
 path=board.contract.shift.reference.duplicate()
 if not await press(path[0]):quit(1);return
 if not await _restart():quit(1);return
 if not check(board.contract.shift.reference==path and game.money==cash,"restart preserved the exact puzzle, independent of wallet until payroll"):quit(1);return
 if not await _finish(path,cash,1,37):quit(1);return

 game.queue_free();await frames()
 print("Cleaner UI + mid-shift V4 on Linux: ",tested-failures,"/",tested,", touches ",inputs,", size ",root.size)
 quit(1 if failures>0 else 0)
