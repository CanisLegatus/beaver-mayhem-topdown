extends SceneTree
const Game=preload("res://scripts/game.gd")
var checks:=0
var failures:=0
var game
func _initialize()->void:
 call_deferred("_run")

func check(truth:bool,message:String)->void:
 checks+=1
 if not truth:
  failures+=1
  printerr("FAIL chess home: ",message)

func wait_for(predicate:Callable,timeout:=12.0)->bool:
 var deadline:=Time.get_ticks_msec()+int(timeout*1000)
 while not predicate.call() and Time.get_ticks_msec()<deadline:
  await create_timer(.02).timeout
 return predicate.call()

func touch_square(room,square:String)->void:
 var rendered:Vector2=room.stage.camera.unproject_position(room.stage._point(square))
 var tap:=InputEventScreenTouch.new()
 tap.index=0;tap.pressed=true
 tap.position=rendered*room.size/Vector2(room.sub.size)
 room._gui_input(tap)
 tap.pressed=false
 room._gui_input(tap)

func _run()->void:
 game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,1)
 game.resume()
 game.sound.muted=true
 game.player.position=game.level.home_site.door
 game.level.stream_at(game.player.position,true)
 await physics_frame
 await physics_frame
 game.interact()
 if game.home_room==null:
  check(false,"home entry");quit(1);return
 var house=game.home_room
 var hidden_outdoor_clock:float=game.elapsed
 var house_pos:=Vector2.ZERO
 house.avatar=house.cell_center(house.chess_cell)+Vector2(12,31)
 house.last_clear=house.avatar
 house_pos=house.avatar
 house.interact()
 if game.chess_room==null:
  check(false,"actual E interaction enters chess from house");quit(1);return
 var room=game.chess_room
 check(game.mode=="chess" and house.suspended,"chess starts with outdoor and home movement paused")
 check(await wait_for(func():return room.phase=="menu"),"camera dive completes")
 check(room.stage.camera is Camera3D and room.sub.own_world_3d and not house.visible,"the player sits in a separate real 3D world")
 var opponents:Dictionary={}
 for level in range(5):
  room._preview_opponent(level)
  opponents[room.stage.opponent_name()]=true
 check(opponents.size()==5,"the five difficulty levels preview different beaver opponents")
 room.strength.select(0)
 room.budget.select(0)
 room.start_match()
 if not await wait_for(func():return room.phase=="game" and not room.pending):
  check(false,"engine opens a playable match: "+room.feedback.text);quit(1);return
 check(room.stage.opponent_name()=="Курортник","difficulty selects the portrait and name in the live match")
 check(room.stage.camera.position.is_equal_approx(Vector3(0,2.78,2.89)),"rail starts at the original seated eye")
 room.camera_rail.value=.5
 check(await wait_for(func():return is_equal_approx(room.current_view,.5)) and absf(room.stage.camera.position.z)>0.1,"intermediate camera height is usable")
 room.camera_rail.value=1.0
 check(await wait_for(func():return is_equal_approx(room.current_view,1.0)),"camera rail reaches the overhead endpoint")
 check((-room.stage.camera.global_basis.z).dot(Vector3.DOWN)>.99999 and is_zero_approx(room.stage.camera.position.z),"overhead camera axis is precisely normal to the board")
 check(room.identity.begins_with("Stockfish 19") and room.legal.size()==20,"actual Stockfish returns all twenty initial legal moves")
 room.select_square("e2");room.select_square("e5")
 check(room.moves.is_empty(),"illegal square never sends a move")
 touch_square(room,"e2")
 check(room.selected=="e2","touch ray selects the matching rendered square")
 touch_square(room,"e4")
 check(await wait_for(func():return room.moves.size()==2 and not room.pending),"engine really replies to human e2e4")
 check(room.moves[0]=="e2e4" and room.moves[1].length()==4,"both UCI moves live on the same board")
 room.camera_rail.value=0.0
 check(await wait_for(func():return is_equal_approx(room.current_view,0.0)) and room.stage.camera.position.is_equal_approx(Vector3(0,2.78,2.89)),"moving down restores the exact original camera position")
 room._back_to_menu()
 room.side.select(1)
 room.start_match()
 check(await wait_for(func():return room.moves.size()==1 and not room.pending),"Stockfish opens when player chooses black")
 room._back_to_menu()
 room.side.select(0)
 room.base_fen="4k3/P7/8/8/8/8/8/4K3 w - - 0 1"
 room.start_match()
 check(await wait_for(func():return room.phase=="game" and not room.pending),"promotion position loaded")
 room.select_square("a7");room.select_square("a8")
 check(room.promotion.visible and room.moves.is_empty(),"promotion requires player to pick a piece")
 room._promote("q")
 check(await wait_for(func():return not room.moves.is_empty() and room.current_fen.begins_with("Q")),"queen promotion verified by Stockfish FEN")
 room._back_to_menu()
 room.base_fen="7k/6Q1/6K1/8/8/8/8/8 b - - 0 1"
 room.start_match()
 check(await wait_for(func():return room.phase=="done") and room.end_text.text.begins_with("Мат"),"checkmate is recognized from no legal moves plus checkers")
 room.cancel()
 check(await wait_for(func():return game.chess_room==null),"exit tears down the engine and scene")
 check(game.mode=="home" and not house.suspended and house.visible and house.avatar.is_equal_approx(house_pos),"same spot and controls restored")
 check(game.elapsed==hidden_outdoor_clock and not game.simulating(),"no outdoor ticks while seated or after returning to house")
 root.remove_child(game);game.queue_free()
 await process_frame
 print("Chess home: %d checks, %d failures"%[checks,failures])
 quit(1 if failures>0 else 0)
