extends RefCounted
## Mirrors the engine position for rendering. Chinese area, positional superko,
## no suicide. GTP still confirms every move and decides the official score.
const COLS := "ABCDEFGHJKLMNOPQRST"
var width:int
var points:=PackedByteArray()
var previous:Dictionary={}
var captures:Array[int]=[0,0,0]
var turn:=1
var consecutive_passes:=0
var recent:=Vector2i(-1,-1)

func _init(n:=9)->void:
 width=n
 points.resize(n*n)
 previous[points.hex_encode()]=true

func inside(p:Vector2i)->bool:
 return p.x>=0 and p.y>=0 and p.x<width and p.y<width

func coordinate(p:Vector2i)->String:
 return COLS[p.x]+str(width-p.y) if inside(p) else "pass"

func point_from(s:String)->Vector2i:
 if s.length()<2 or not s.substr(1).is_valid_int():return Vector2i(-1,-1)
 var point:=Vector2i(COLS.find(s[0].to_upper()),width-int(s.substr(1)))
 return point if inside(point) else Vector2i(-1,-1)

func at(p:Vector2i)->int:
 return points[p.x+p.y*width] if inside(p) else 0

func _neighbors(i:int)->Array[int]:
 var result:Array[int]=[]
 var x:=i%width
 if x>0:result.append(i-1)
 if x+1<width:result.append(i+1)
 if i>=width:result.append(i-width)
 if i+width<points.size():result.append(i+width)
 return result

func _group(board:PackedByteArray,i:int)->Dictionary:
 var members:Array[int]=[i]
 var seen:Dictionary={i:true}
 var color:=board[i]
 var air:=false
 var cursor:=0
 while cursor<members.size():
  for n in _neighbors(members[cursor]):
   if board[n]==0:air=true
   elif board[n]==color and not seen.has(n):
    seen[n]=true
    members.append(n)
  cursor+=1
 return {"members":members,"air":air}

func candidate(p:Vector2i)->Dictionary:
 if not inside(p) or at(p)!=0:return {}
 var board:=points.duplicate()
 var i:=p.x+p.y*width
 board[i]=turn
 var count:=0
 for n in _neighbors(i):
  if board[n]!=3-turn:continue
  var rival:=_group(board,n)
  if rival.air:continue
  for removed:int in rival.members:
   board[removed]=0
   count+=1
 if not _group(board,i).air or previous.has(board.hex_encode()):return {}
 return {"board":board,"captures":count}

func play(p:Vector2i)->bool:
 var result:=candidate(p)
 if result.is_empty():return false
 points=result.board
 previous[points.hex_encode()]=true
 captures[turn]+=result.captures
 consecutive_passes=0
 recent=p
 turn=3-turn
 return true

func pass_turn()->void:
 consecutive_passes+=1
 recent=Vector2i(-1,-1)
 turn=3-turn
