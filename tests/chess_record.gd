extends SceneTree

const Record=preload("res://scripts/chess/match_record.gd")
var checks:=0
var failures:=0
func _check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL chess record: ",label)

func _initialize()->void:
 var initial:="rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
 var e4:="rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1"
 var e5:="rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2"
 var y:="4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 18"
 _check(Record.san_before_move(initial,"e2e4",["e2e4"])=="e4","pawn advance omits P")
 _check(Record.san_before_move(y,"e5d6",["e5d6"])=="exd6","en passant names the capture on an empty destination")
 _check(Record.san_before_move("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1","e1g1",["e1g1","e1c1"])=="O-O","short castling")
 _check(Record.san_before_move("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1","e1c1",["e1g1","e1c1"])=="O-O-O","long castling")
 _check(Record.san_before_move("1r2k3/P7/8/8/8/8/8/4K3 w - - 0 1","a7b8n",["a7b8n"])=="axb8=N","capture underpromotion")
 _check(Record.san_before_move("4k3/8/8/8/8/8/8/1N2KN2 w - - 0 1","b1d2",["b1d2","f1d2"])=="Nbd2","same-rank file disambiguation")
 _check(Record.san_before_move("4k3/8/8/8/R7/8/8/R3K3 w - - 0 1","a1a2",["a1a2","a4a2"])=="R1a2","same-file rank disambiguation")
 var record:=Record.new()
 record.begin(initial)
 record.append("e2e4","e4",e4,false,false)
 record.append("e7e5","e5",e5,false,false)
 _check(record.as_pgn("Игрок","Бобр").contains("1. e4 e5 *"),"normal PGN numbers and unfinished result")
 _check(not record.as_pgn("Игрок","Бобр").contains("[SetUp"),"ordinary start does not imply a custom setup")
 record.begin(y.replace(" w "," b "),true)
 record.append("e8e7","Ke7",y,true,true)
 record.result="0-1"
 var pgn:=record.as_pgn("Играющий \"Бобр\"","Соперник")
 _check(pgn.contains("[SetUp \"1\"]") and pgn.contains("[FEN"),"custom starting position is embedded in PGN")
 _check(pgn.contains("18... Ke7# 0-1") and pgn.contains("[Result \"0-1\"]"),"black start, mate suffix and recorded result")
 _check(pgn.contains('Играющий \\"Бобр\\"'),"quoted tag names escape correctly")
 print("Chess record: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
