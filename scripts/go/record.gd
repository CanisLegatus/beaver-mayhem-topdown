extends RefCounted
## Only engine-accepted moves enter the record. Review positions are separate
## from the live rule mirror: jumping in history never rewinds the GTP session.
const Position=preload("res://scripts/go/position.gd")
const ALPHABET:="abcdefghijklmnopqrs"
const PASS:=Vector2i(-1,-1)
var width:int
var moves:Array[Dictionary]=[]
var _positions:Array[Dictionary]=[]
var result:=""
var date:String

func _init(initial:Position)->void:
 width=initial.width
 date=Time.get_date_string_from_system()
 _append_snapshot(initial)

func append_move(color:int,point:Vector2i,position:Position)->void:
 moves.append({"color":color,"point":point,"coordinate":position.coordinate(point)})
 _append_snapshot(position)

func _append_snapshot(position:Position)->void:
 _positions.append({
  "points":position.points.duplicate(),"captures":position.captures.duplicate(),
  "turn":position.turn,"recent":position.recent,"passes":position.consecutive_passes
 })

func view_at(index:int)->Position:
 var snap:=_positions[clampi(index,0,moves.size())]
 var copy:=Position.new(width)
 copy.points=snap.points.duplicate()
 copy.captures.assign(snap.captures)
 copy.turn=snap.turn
 copy.recent=snap.recent
 copy.consecutive_passes=snap.passes
 return copy

func describe(index:int)->String:
 if index<=0:return "Начальная позиция"
 var step:=moves[mini(index,moves.size())-1]
 var selected:String=step.coordinate
 return "%s · %s"%["Чёрные" if step.color==1 else "Белые","пас" if selected=="pass" else selected]

func _escape(value:String)->String:
 return value.replace("\\","\\\\").replace("]","\\]").replace("\r"," ").replace("\n"," ")

func sgf(black_name:String,white_name:String)->String:
 var out:="(;FF[4]GM[1]CA[UTF-8]AP[Beaver Mayhem]SZ[%d]RU[Chinese]KM[7.5]DT[%s]PB[%s]PW[%s]"%[width,date,_escape(black_name),_escape(white_name)]
 if not result.is_empty():out+="RE[%s]"%_escape(result)
 for move in moves:
  var point:Vector2i=move.point
  var coord:="" if point==PASS else ALPHABET[point.x]+ALPHABET[point.y]
  out+=";%s[%s]"%["B" if move.color==1 else "W",coord]
 return out+")\n"
