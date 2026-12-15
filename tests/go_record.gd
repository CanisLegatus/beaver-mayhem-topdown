extends SceneTree

const Position=preload("res://scripts/go/position.gd")
const Record=preload("res://scripts/go/record.gd")
var checks:=0
var failures:=0

func _initialize()->void:
 call_deferred("_run")

func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL go_record: "+message)

func _run()->void:
 for size_go in [9,13,19]:
  var pos:=Position.new(size_go)
  var record:=Record.new(pos)
  for move:String in ["B3","C3","C2","A1","D3","A8","C4"]:
   var point:=pos.point_from(move)
   var color:=pos.turn
   check(pos.play(point),"fixture move "+move)
   record.append_move(color,point,pos)
  var occupied:=pos.point_from("C3")
  check(record.view_at(2).at(occupied)==2 and record.view_at(6).captures[1]==0,
   "review shows White's stone before capture")
  var final:=record.view_at(7)
  check(final.at(occupied)==0 and final.captures[1]==1 and final.recent==pos.point_from("C4"),
   "review shows Black's capture and marks last move")
  final.points.fill(2);final.captures[1]=100
  check(record.view_at(7).captures[1]==1 and pos.at(occupied)==0,"review never mutates snapshot or live position")
  var color:=pos.turn
  pos.pass_turn()
  record.append_move(color,Record.PASS,pos)
  check(record.describe(8)=="Белые · пас" and record.view_at(8).recent==Record.PASS,
   "pass gets its own node and does not highlight stale stone")
  record.result="B+4.5"
  var sgf:=record.sgf("Бобр] \\","KataGo")
  check(sgf.begins_with("(;FF[4]GM[1]CA[UTF-8]AP[Beaver Mayhem]SZ[%d]RU[Chinese]KM[7.5]"%size_go), "valid UTF-8 game header")
  check(sgf.contains("PB[Бобр\\] \\\\]PW[KataGo]RE[B+4.5]"),"escaped metadata and native result")
  check(sgf.contains(";B[b%s];W[c%s]"%[Record.ALPHABET[size_go-3],Record.ALPHABET[size_go-3]]) and sgf.ends_with(";W[])\n"),
   "SGF y-axis starts at top and pass is encoded as empty point")
 print("go_record %d checks, %d failures"%[checks,failures])
 quit(1 if failures>0 else 0)
