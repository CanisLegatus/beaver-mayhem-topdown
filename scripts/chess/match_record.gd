extends RefCounted
## A presentation-only chronicle. The engine is authoritative for legality and positions.
const FILES:="abcdefgh"
var rows:Array[Dictionary]=[]
var initial:=""
var custom:=false
var result:="*"
var local_date:="????.??.??"

func begin(fen:String,uses_setup:bool=false)->void:
 rows.clear();initial=fen;custom=uses_setup;result="*"
 local_date=Time.get_date_string_from_system().replace("-",".")

func append(move:String,stem:String,fen:String,check:bool,mate:bool)->void:
 var prev:=initial if rows.is_empty() else str(rows[-1].fen)
 var suffix:="#" if check and mate else "+" if check else ""
 rows.append({"move":move,"san":stem+suffix,"fen":fen,"color":prev.get_slice(" ",1),"number":maxi(1,prev.get_slice(" ",5).to_int())})

static func board(fen:String)->Dictionary:
 var result_:Dictionary={}
 var ranks:=fen.get_slice(" ",0).split("/")
 for y in mini(ranks.size(),8):
  var x:=0
  for value in ranks[y]:
   if value.is_valid_int():x+=value.to_int()
   elif x<8:result_[FILES[x]+str(8-y)]=value;x+=1
 return result_

static func san_before_move(fen:String,move:String,legal:Array[String])->String:
 if move.length()<4:return move
 var b:=board(fen)
 var source:=move.substr(0,2);var dest:=move.substr(2,2)
 var piece:String=b.get(source,"")
 if piece.is_empty():return move
 var kind:=piece.to_lower()
 if kind=="k" and absi(FILES.find(dest[0])-FILES.find(source[0]))==2:return "O-O" if dest[0]=="g" else "O-O-O"
 var capture:=b.has(dest) or (kind=="p" and source[0]!=dest[0])
 var san:="" if kind=="p" else kind.to_upper()
 if kind=="p":
  if capture:san+=source[0]
 else:
  var rivals:=0;var same_file:=false;var same_rank:=false
  for option in legal:
   var other:=option.substr(0,2)
   if option.substr(2,2)!=dest or other==source or b.get(other,"")!=piece:continue
   rivals+=1;same_file=same_file or other[0]==source[0];same_rank=same_rank or other[1]==source[1]
  if rivals>0:san+=source[0] if not same_file else source[1] if not same_rank else source
 return san+("x" if capture else "")+dest+("="+move[4].to_upper() if move.length()==5 else "")

func _tag_text(value:String)->String:
 return value.replace("\\","\\\\").replace("\"","\\\"").replace("\n"," ").replace("\r"," ")

func as_pgn(white:String,black:String)->String:
 var tags:=["[Event \"Beaver Mayhem · Family Life\"]","[Site \"Local\"]","[Date \"%s\"]"%local_date,"[Round \"-\"]","[White \"%s\"]"%_tag_text(white),"[Black \"%s\"]"%_tag_text(black),"[Result \"%s\"]"%result]
 if custom:tags.append("[SetUp \"1\"]");tags.append("[FEN \"%s\"]"%initial)
 var pieces:=PackedStringArray()
 for i in rows.size():
  var line:Dictionary=rows[i]
  if line.color=="w":pieces.append(str(line.number)+".")
  elif i==0:pieces.append(str(line.number)+"...")
  pieces.append(str(line.san))
 pieces.append(result)
 var text:=PackedStringArray()
 var segment:=""
 for part in pieces:
  if segment.length()+part.length()>75:text.append(segment);segment=""
  segment+=(" " if not segment.is_empty() else "")+part
 if not segment.is_empty():text.append(segment)
 return "\n".join(tags)+"\n\n"+"\n".join(text)+"\n"
