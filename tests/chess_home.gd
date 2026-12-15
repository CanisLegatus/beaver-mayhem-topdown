extends SceneTree
const ActivityAwait=preload("res://tests/activity_await.gd")
const Catalog=preload("res://scripts/home/catalog.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const Layout=preload("res://scripts/home/state.gd")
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
 var stations:Dictionary={}
 for row in house.state.placed:
  if Catalog.GAME_TABLES.has(row.id):stations[Layout.room_index(row.cell)]=true
 check(stations.size()==5 and house.chess_room_title()=="КАБИНЕТ","five movable tables start in distinct rooms")
 var office_seat:Vector2=house.chess_interaction_point()
 house.enter_editor()
 house._tap(house.chess_item.cell)
 house._rotate_item()
 house._tap(Vector2i(12,6))
 house.leave_editor()
 check(house.chess_item.cell==Vector2i(12,6) and house.chess_item.rot==1 and house.chess_room_title()=="ГОСТИНАЯ","rotate and move chess to a different room in the actual editor")
 house.avatar=office_seat
 check(not house._chess_near(),"old room no longer opens the game")
 house.enter_editor()
 house._tap(house.chess_item.cell)
 house._stash_item()
 house.leave_editor()
 check(house.chess_item.is_empty() and not house._chess_near() and house.state.stock.get("chess_table")==1,"stashing removes the board and its action")
 var saved=Layout.new()
 saved.restore(house.state.snapshot())
 check(saved.stock.get("chess_table")==1 and not saved.placed.any(func(e):return e.id=="chess_table"),"save reload does not respawn a stashed table")
 house.select_item("chess_table")
 house._tap(Vector2i(12,6))
 house.leave_editor()
 check(house.chess_item.cell==Vector2i(12,6) and not house.state.stock.has("chess_table"),"restore the board from ordinary owned furniture stock")
 var moved=Layout.new()
 moved.restore(house.state.snapshot())
 check(moved.snapshot()==house.state.snapshot(),"table placement round trips with other furniture")
 house.avatar=house.chess_interaction_point()
 house.last_clear=house.avatar
 house_pos=house.avatar
 house.interact()
 await ActivityAwait.mounted(game,"chess_room")
 if game.chess_room==null:
  check(false,"actual E interaction enters chess from house");quit(1);return
 var room=game.chess_room
 check(game.mode=="chess" and house.suspended,"chess starts with outdoor and home movement paused")
 check(await wait_for(func():return room.phase=="menu"),"camera dive completes")
 var lobby:Rect2=room.get_global_rect()
 for control:Control in [room.side,room.elo_picker,room.budget,room.time_control,room.stake_picker,room.start_button]:
  check(minf(control.size.x,control.size.y)>=48.0 and lobby.encloses(control.get_global_rect()),"setup control has a 48-unit visible target")

 check(room.engine==null,"sitting at the board opens settings without spawning Stockfish")
 check(room.engine==null,"viewing the room and settings starts no chess process")
 check(room.stage.camera is Camera3D and room.sub.own_world_3d and not house.visible,"the player sits in a separate real 3D world")
 check(int(room.elo_picker.value)==1320 and room.elo_picker.max_value==3190 and room.elo_picker.step==10.0,"numeric Elo starts at actual Stockfish minimum")
 check(room.start_button.disabled and int(game.money)==0,"a poor player cannot start a wager")
 room.start_match()
 check(room.engine==null and room.phase=="menu","start is guarded, not just the button")
 game.money=500
 var opponents:Dictionary={}
 var floors:Array[int]=[]
 for value in [1320,1600,1900,2200,3190]:
  room.elo_picker.value=value
  opponents[room.stage.opponent_name()]=true
  floors.append(int(room.stake_picker.min_value))
 check(opponents.size()==5 and floors==[5,20,50,100,200],"all five Elo brackets preview rival and separate minimum stake")
 room.elo_picker.value=1330
 room.stake_picker.value=15
 room.budget.select(0)
 room.start_match()
 if not await wait_for(func():return room.phase=="game" and not room.pending):
  check(false,"engine opens a playable match: "+room.feedback.text);quit(1);return
 check(room.stage.opponent_name()=="Курортник" and room.configured_elo==1330,"precise Elo selects the portrait in the live match")
 check(int(game.money)==485 and room.held_stake==15,"wallet debits exactly the selected wager once after real engine start")
 check(room.stage.camera.position.is_equal_approx(Vector3(0,2.78,2.89)),"rail starts at the original seated eye")
 room.camera_rail.value=.5
 check(await wait_for(func():return is_equal_approx(room.current_view,.5)) and absf(room.stage.camera.position.z)>0.1,"intermediate camera height is usable")
 room.camera_rail.value=1.0
 check(await wait_for(func():return is_equal_approx(room.current_view,1.0)),"camera rail reaches the overhead endpoint")
 check((-room.stage.camera.global_basis.z).dot(Vector3.DOWN)>.99999 and is_zero_approx(room.stage.camera.position.z),"overhead camera axis is precisely normal to the board")
 check(room.identity.begins_with("Stockfish 19") and room.legal.size()==20,"actual Stockfish returns all twenty initial legal moves")
 room._request_hint()
 check(await wait_for(func():return not room.hint_waiting and not room.pending)
  and room.state_label.text.begins_with("Подсказка") and room.moves.is_empty(),"genuine hint highlights a legal move without playing it")
 room.select_square("e2");room.select_square("e5")
 check(room.moves.is_empty(),"illegal square never sends a move")
 touch_square(room,"e2")
 check(room.selected=="e2","touch ray selects the matching rendered square")
 touch_square(room,"e4")
 check(await wait_for(func():return room.moves.size()==2 and not room.pending),"engine really replies to human e2e4")
 check(room.moves[0]=="e2e4" and room.moves[1].length()==4,"both UCI moves live on the same board")
 check(room.record.rows.size()==2 and room.record.rows[0].san=="e4" and room.record.rows[0].move=="e2e4","record stores SAN for real confirmed moves")
 room._toggle_history();room._review(0)
 check(room.stage.refs.has("e2") and not room.stage.refs.has("e4") and room.replay_index==0,"read-only replay restores starting 3D board")
 var live_fen:String=room.current_fen
 var real_balance:int=game.money
 touch_square(room,"d2");touch_square(room,"d4")
 check(room.current_fen==live_fen and game.money==real_balance and room.moves.size()==2,"review input cannot move pieces or charge a second stake")
 room._step_review(1)
 check(room.replay_index==1 and room.stage.refs.has("e4") and room.stage._last_move_key=="e2e4","review one ply updates the 3D pieces and last-move marker")
 room._flip_board()
 check(not room.stage.white_side and room.colors=="white" and room.replay_index==1,"flip changes camera-relative coordinates without changing player color or replay")
 var pgn:String=room.record.as_pgn("White","Black")
 check(pgn.contains("[Result \"*\"]") and pgn.contains("1. e4") and pgn.ends_with("*\n"),"standard PGN exports confirmed moves and result")
 room._toggle_history()
 check(room.replay_index==-1 and room.current_fen==live_fen and room.held_stake==15,"return to live preserves position and stake")
 room._flip_board()
 room.camera_rail.value=0.0
 check(await wait_for(func():return is_equal_approx(room.current_view,0.0)) and room.stage.camera.position.is_equal_approx(Vector3(0,2.78,2.89)),"moving down restores the exact original camera position")
 var running_pid:int=room.engine._pid
 room._concede()
 check(room.engine==null and await wait_for(func():return not DirAccess.dir_exists_absolute("/proc/%d"%running_pid)),"finishing the game stops the actual Stockfish process")
 check(room.phase=="done" and room.held_stake==0 and int(game.money)==485,"resignation keeps only the original debit")
 room._back_to_menu()
 room.side.select(1)
 room.start_match()
 check(await wait_for(func():return room.moves.size()==1 and not room.pending),"Stockfish opens when player chooses black")
 room._concede();room._back_to_menu()
 room.side.select(0)
 room.base_fen="4k3/P7/8/8/8/8/8/4K3 w - - 0 1"
 room.start_match()
 check(await wait_for(func():return room.phase=="game" and not room.pending),"promotion position loaded")
 room.select_square("a7");room.select_square("a8")
 check(room.promotion.visible and room.moves.is_empty(),"promotion requires player to pick a piece")
 room._promote("q")
 check(await wait_for(func():return not room.moves.is_empty() and room.current_fen.begins_with("Q")),"queen promotion verified by Stockfish FEN")
 room._concede();room._back_to_menu()
 var before_win:=int(game.money)
 var winning_stake:=int(room.stake_picker.value)
 room.base_fen="7k/6Q1/6K1/8/8/8/8/8 b - - 0 1"
 room.start_match()
 check(await wait_for(func():return room.phase=="done") and room.end_text.text.begins_with("Мат"),"checkmate is recognized from no legal moves plus checkers")
 check(room.engine==null,"finished match stops and releases its engine")
 check(int(game.money)==before_win+winning_stake,"winning pays out both halves of the bank")
 var before_draw:=int(game.money)
 room._back_to_menu()
 room.base_fen="7k/5Q2/6K1/8/8/8/8/8 b - - 0 1"
 room.start_match()
 check(await wait_for(func():return room.phase=="done") and room.end_text.text.begins_with("Ничья") and int(game.money)==before_draw,"stalemate refunds exactly the wager")
 room._back_to_menu();room.base_fen=""
 room.start_match()
 check(await wait_for(func():return room.phase=="game" and not room.pending),"separate match for interruption tests")
 room._engine_failed("Тест прерывания")
 check(int(game.money)==before_draw and room.phase=="menu","engine failure refunds only once")
 room.start_match()
 check(await wait_for(func():return room.phase=="game" and not room.pending),"separate match for exit tests")
 var forfeited:int=room.held_stake
 room.cancel()
 check(room.exit_prompt.visible and game.chess_room==room and room.held_stake==forfeited and forfeited>0,"leaving asks before treating it as loss")
 room.exit_prompt.confirmed.emit()
 check(await wait_for(func():return game.chess_room==null),"exit tears down the engine and scene")
 check(int(game.money)==before_draw-forfeited,"confirmed exit forfeits the wager exactly once")
 check(game.mode=="home" and not house.suspended and house.visible and house.avatar.is_equal_approx(house_pos),"same spot and controls restored")
 check(game.elapsed==hidden_outdoor_clock and not game.simulating(),"no outdoor ticks while seated or after returning to house")
 root.remove_child(game);game.queue_free()
 await process_frame
 print("Chess home: %d checks, %d failures"%[checks,failures])
 quit(1 if failures>0 else 0)
