extends SceneTree
const ActivityAwait=preload("res://tests/activity_await.gd")

const Game=preload("res://scripts/game.gd")
const Position=preload("res://scripts/go/position.gd")
var failed:=0
var count:=0

func _initialize()->void:
 call_deferred("_run")

func check(ok:bool,description:String)->void:
 count+=1
 if not ok:failed+=1;printerr("FAIL go: "+description)

func wait_for(fn:Callable,limit:=15000)->bool:
 var start:=Time.get_ticks_msec()
 while not fn.call():
  if Time.get_ticks_msec()-start>=limit:return false
  await process_frame
 return true

func _run()->void:
 var p:=Position.new(9)
 for s:String in ["B3","C3","C2","A1","D3","A8","C4"]:
  check(p.play(p.point_from(s)),"legal mirror move "+s)
 check(p.at(p.point_from("C3"))==0 and p.captures[1]==1,"capture and local stone removal")
 check(p.candidate(p.point_from("C3")).is_empty(),"suicide restricted")
 check(p.point_from("I1")==Vector2i(-1,-1),"GTP skips I")
 var game=Game.new();root.add_child(game);await process_frame
 game.start_level(42,1);game.resume();game.sound.muted=true
 game.player.position=game.level.home_site.door
 game.level.stream_at(game.player.position,true)
 await physics_frame;await physics_frame
 game.interact()
 if game.home_room==null:check(false,"enter real house");quit(1);return
 var home=game.home_room
 var seat:Vector2=home.go_interaction_point()
 check(seat!=Vector2.INF and home.go_room_title()=="ГОСТИНАЯ","default owned Go table in the living room")
 home.avatar=seat
 check(home._go_near(),"table interaction beside furniture")
 home.enter_editor();home._tap(home.go_item.cell);home._stash_item();home.leave_editor()
 check(home.go_item.is_empty() and not home._go_near(),"stashed table exposes no Go action")
 home.select_item("go_table");home._tap(Vector2i(12,6));home.leave_editor()
 check(home.go_item.cell==Vector2i(12,6) and home.go_interaction_point()!=seat,"Go interaction follows the moved table")
 home.avatar=home.go_interaction_point()
 check(home._go_near(),"moved furniture has a valid reachable seat")
 home.interact()
 await ActivityAwait.mounted(game,"go_room")
 if game.go_room==null:check(false,"real table opens Go");quit(1);return
 var room=game.go_room
 check(not game.simulating(),"world paused")
 check(await wait_for(func():return room.phase=="menu"),"entrance camera dive completed")
 game.money=0;room.start_match()
 check(room.phase=="menu" and room.engine==null,"insufficient funds never starts a process")
 game.money=220
 for size_index in [0,1,2]:
  room.board_choice.select(size_index)
  room.rank_choice.select([0,16,29][size_index])
  room.side_choice.select([0,1,0][size_index])
  room.stake.value=room._minimum()
  room.start_match()
  check(room.phase=="opening","validated stake starts native handshake")
  check(await wait_for(func():return room.phase in ["turn","menu"]),"%d board comes up"%[9,13,19][size_index])
  if room.phase!="turn":
   check(false,room.feedback.text)
   quit(1)
   return
  check(room.held==room._minimum() and game.money==220-room.held,"native handshake before debit")
  check(room.board.width==[9,13,19][size_index] and room.board.points.count(1)==(1 if room.player==2 else 0) and room.board.points.count(2)==0,"no handicap and genuine opening response as white")
  room.height_rail.value=1
  room.zoom.value=1
  var p0:Vector2i=room.board.point_from("E5")
  var screen:Vector2=room.stage.camera.unproject_position(room.stage.stone_position(p0))
  check(room.stage.pick(screen)==p0,"true overhead, zoomed ray hit and correct side")
  if room.board.at(p0)!=0:p0=room.board.point_from("D4")
  room.play_go(p0)
  check(await wait_for(func():return room.phase in ["turn","menu"]),"KataGo legal response to real player move")
  if room.phase!="turn":check(false,room.feedback.text);quit(1);return
  check(room.board.at(p0)==room.player and room.board.points.count(3-room.player)>=1,"state reflects native response")
  var live_moves:int=room.record.moves.size()
  var board_before:PackedByteArray=room.board.points.duplicate()
  var bank_before:int=game.money
  room._open_review()
  check(room.review_index==live_moves and room.review_panel.visible,"review begins at actual position")
  room._show_review(0)
  check(room.stage.stones.is_empty() and not room.review_status.text.is_empty(),"review jumps back to initial board")
  check(room.review_back.size.y>=48 and room.review_next.size.y>=48 and room.pass_button.size.y>=48 and room.height_rail.size.x>=48 and room.board_choice.size.y>=48,"history tap areas match the main mobile HUD")
  var shoot:=InputEventScreenTouch.new()
  shoot.position=room.stage.camera.unproject_position(room.stage.stone_position(p0))*room.size/Vector2(room.sub.size)
  shoot.pressed=true;room._gui_input(shoot)
  shoot.pressed=false;room._gui_input(shoot)
  room.play_go(Vector2i(-1,-1))
  check(room.record.moves.size()==live_moves and room.board.points==board_before and game.money==bank_before,
   "touch and pass in review never reach KataGo or change the wager")
  room._review_step(1)
  check(room.stage.stones.size()==1,"replay first engine-accepted stone")
  room._export_review()
  var exported:=false
  for filename:String in DirAccess.get_files_at("user://go-games"):
   if FileAccess.get_file_as_string("user://go-games".path_join(filename)).begins_with(
    "(;FF[4]GM[1]CA[UTF-8]AP[Beaver Mayhem]SZ[%d]"%room.board.width):
    exported=true
  check(exported,"current match exports a local UTF-8 SGF")
  room.cancel()
  check(room.review_index<0 and room.phase=="turn" and room.stage.stones.size()==live_moves,
   "back closes review and restores the actual board")
  room._void("Тест прерывания движка")
  check(game.money==220,"void refunds exactly once")
 room.cancel()
 await process_frame;await process_frame
 check(game.mode=="home" and game.go_room==null and home.visible and not game.simulating(),"return to house resumes local controls only")
 game.queue_free()
 await process_frame;await process_frame
 print("go_home %d checks, %d failures"%[count,failed])
 quit(1 if failed else 0)
