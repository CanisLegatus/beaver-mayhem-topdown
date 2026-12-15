extends SceneTree
## Exercises the actual engine-facing rooms on desktop and the same incremental
## model installer shipped on Android, without needing APK-packaged assets.
const Chess=preload("res://scripts/chess/room.gd")
const Go=preload("res://scripts/go/room.gd")
const Cache=preload("res://scripts/go/model_cache.gd")

class AudioStub extends RefCounted:
 var muted:=true
 func play_sfx(_cue:String)->void:pass

class HouseStub extends Control:
 func chess_room_title()->String:return "КАБИНЕТ"

class Host extends Control:
 var money:=500
 var home_room:=HouseStub.new()
 var sound:=AudioStub.new()
 var loading:Control
 var finishes:=0
 func _ready()->void:add_child(home_room)
 func begin_loading(_detail:String)->Control:
  loading=Control.new()
  add_child(loading)
  return loading
 func end_loading(token:Control)->void:
  assert(token==loading)
  loading=null
  token.queue_free()
  finishes+=1

var checks:=0
var failures:=0

func _initialize()->void:
 call_deferred("_run")

func check(truth:bool,message:String)->void:
 checks+=1
 if not truth:
  failures+=1
  printerr("FAIL engine_loading: ",message)

func wait_for(predicate:Callable)->bool:
 var deadline:=Time.get_ticks_msec()+20000
 while not predicate.call() and Time.get_ticks_msec()<deadline:
  await create_timer(.02).timeout
 return predicate.call()

func model_cache()->void:
 var base:="user://cache-fixture-%d"%Time.get_ticks_usec()
 var src:=base.path_join("src")
 var dst:=base.path_join("dst")
 DirAccess.make_dir_recursive_absolute(src)
 var file:=FileAccess.open(src.path_join("model.bin"),FileAccess.WRITE)
 var payload:=PackedByteArray()
 payload.resize(3*Cache.Installer.CHUNK+199)
 payload.fill(89)
 file.store_buffer(payload)
 file.close()
 var expected:={"model.bin":FileAccess.get_sha256(src.path_join("model.bin"))}
 var interrupt:=Cache.Installer.new(dst,src,expected)
 check(not interrupt.advance(),"first preparation step copies at most one chunk")
 check(not FileAccess.file_exists(dst.path_join("model.bin")),"partial model is unpublished")
 var concurrent:=Cache.Installer.new(dst,src,expected)
 check(not concurrent.advance() and DirAccess.get_files_at(dst).size()==2,"concurrent preparation owns separate temporary files")
 interrupt.cancel()
 check(interrupt.advance() and interrupt.result.is_empty() and DirAccess.get_files_at(dst).size()==1,"cancellation removes only its own partial file")
 var steps:=1
 while not concurrent.advance():steps+=1
 check(steps>=5 and FileAccess.get_sha256(dst.path_join("model.bin"))==expected["model.bin"],"verified copy is published after multiple steps")
 var warm:=Cache.Installer.new(dst,src,expected)
 steps=0
 while not warm.advance():steps+=1
 check(steps>=5 and not warm.result.is_empty() and DirAccess.get_files_at(dst).size()==1,"warm cache is verified incrementally without recopying")
 file=FileAccess.open(dst.path_join("model.bin"),FileAccess.WRITE)
 file.store_8(0)
 file.close()
 var repaired:=Cache.Installer.new(dst,src,expected)
 while not repaired.advance():pass
 check(not repaired.result.is_empty() and FileAccess.get_sha256(dst.path_join("model.bin"))==expected["model.bin"],"mismatched cache gets repaired atomically")
 var bad:=Cache.Installer.new(dst,src,{"model.bin":"incorrect"})
 while not bad.advance():pass
 check(bad.result.is_empty() and DirAccess.get_files_at(dst).size()==1,"digest rejection never publishes its temporary file")

func _run()->void:
 model_cache()
 var host:=Host.new()
 root.add_child(host)
 var chess:=Chess.new()
 chess.setup(host,Vector2.ZERO)
 host.add_child(chess)
 check(await wait_for(func():return chess.phase=="menu"),"chess options ready")
 chess.side.select(1)
 chess.stake_picker.value=5
 chess.start_match()
 check(host.loading!=null and chess.engine==null and host.money==500,"chess overlay precedes Stockfish and wallet debit")
 check(await wait_for(func():return not chess.pending or chess.phase=="menu") and chess.moves.size()==1,"native Stockfish opens as white")
 check(host.loading==null and host.finishes==1 and chess.held_stake>0,"chess overlay ends on playable position, after Black receives opening move")
 chess._engine_failed("Fixture failure")
 check(host.money==500 and chess.phase=="menu","engine failure still refunds")
 chess.start_match()
 chess.cancel()
 await process_frame
 await process_frame
 await process_frame
 check(host.loading==null and chess.phase=="closed" and chess.engine==null and host.money==500,"early chess cancellation does not resurrect engine or debit")
 chess.queue_free()

 var go:=Go.new()
 go.setup(host,Vector2.ZERO)
 host.add_child(go)
 check(await wait_for(func():return go.phase=="menu"),"Go options ready")
 go.side_choice.select(1)
 go.stake.value=go._minimum()
 go.start_match()
 check(host.loading!=null and go.engine==null and host.money==500,"Go overlay precedes KataGo and wallet debit")
 check(await wait_for(func():return go.phase in ["turn","menu"]) and go.phase=="turn" and go.board.points.count(1)==1,"native KataGo opens as black")
 check(host.loading==null and host.finishes==3 and go.held>0,"Go overlay ends on playable position after opening stone")
 go._void("Fixture failure")
 check(host.money==500 and go.phase=="menu","Go failure still refunds")
 go.start_match()
 go.cancel()
 await process_frame
 await process_frame
 await process_frame
 check(host.loading==null and go.phase=="closed" and go.engine==null and host.money==500,"early Go cancellation does not resurrect engine or debit")
 go.queue_free()
 host.queue_free()
 await process_frame
 print("engine_loading %d checks, %d failures"%[checks,failures])
 quit(1 if failures>0 else 0)
