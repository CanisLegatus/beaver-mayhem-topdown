extends Node
## Optional USI/UCI native engine subprocess. Internal legal rules stay
## authoritative. A revision tag accompanies every signal; no hidden state,
## unverified move, shell command or synchronous process wait.
signal engine_ready(identity:String)
signal answered(tag:String,action:Dictionary,diagnostic:Dictionary)
signal failed(tag:String,reason:String)
const AndroidNativeEngine=preload("res://scripts/systems/android_native_engine.gd")
const MAX_READ:=32768
const START_TIMEOUT:=16000
const MAX_BUFFER:=65536
const SUPPORTED=["shogi","xiangqi"]
var _game:=""
var _flavor:=""
var _identity:=""
var _pid:=-1
var _io:FileAccess
var _stderr:FileAccess
var _buffer:=PackedByteArray()
var _errors:=""
var _deadline:=0
var _phase:="closed"
var _pending:Dictionary={}
var _parsed:Dictionary={}
var _option_names:Dictionary={}
var _net:=""

static func _binary(file:String)->String:
	if OS.has_feature("android"):
		return AndroidNativeEngine.resolve("strategy_"+file)
	var ending:=".exe" if OS.has_feature("windows") else ""
	var candidates:=[OS.get_executable_path().get_base_dir().path_join(file+ending)]
	if OS.is_debug_build() or FileAccess.file_exists("res://project.godot"):
		candidates.push_front(OS.get_environment("BEAVER_"+file.to_upper()+"_BIN"))
		candidates.append(ProjectSettings.globalize_path("res://builds/strategy/"+file+ending))
	for candidate in candidates:
		if candidate.is_absolute_path() and FileAccess.file_exists(candidate):return candidate
	return ""

static func installed_path(game:String)->String:
	if game=="shogi":return _binary("yaneuraou")
	if game=="xiangqi":
		# Production uses fully open Fairy-Stockfish by default.
		var fairy:=_binary("fairy_stockfish")
		return fairy if not fairy.is_empty() else _binary("pikafish")
	return ""

static func sfen(v:Dictionary)->String:
	var ranks:Array[String]=[]
	for y in range(9):
		var line:="";var blanks:=0
		for x in range(9):
			var p=v.board[y*9+x]
			if p==null:blanks+=1;continue
			if blanks>0:line+=str(blanks);blanks=0
			var letter:=String(p.base)
			if int(p.side)==1:letter=letter.to_lower()
			if p.promoted:letter="+"+letter
			line+=letter
		if blanks>0:line+=str(blanks)
		ranks.append(line)
	var hand:=""
	for side in [0,1]:
		for role in ["R","B","G","S","N","L","P"]:
			var n:=int(v.hands[side].get(role,0))
			if n<=0:continue
			hand+=(str(n) if n>1 else "")+(role if side==0 else role.to_lower())
	return "/".join(ranks)+" "+("b" if int(v.turn)==0 else "w")+" "+("-" if hand.is_empty() else hand)+" "+str(v.history.size()+1)

static func fen(v:Dictionary)->String:
	var ranks:Array[String]=[]
	var map={"R":"r","H":"n","E":"b","A":"a","K":"k","T":"c","P":"p"}
	for y in range(10):
		var line:="";var blanks:=0
		for x in range(9):
			var p=v.board[y*9+x]
			if p==null:blanks+=1;continue
			if blanks>0:line+=str(blanks);blanks=0
			var letter:String=map[p.role]
			line+=letter.to_upper() if int(p.side)==0 else letter
		if blanks>0:line+=str(blanks)
		ranks.append(line)
	return "/".join(ranks)+" "+("w" if int(v.turn)==0 else "b")+" - - 0 "+str(v.history.size()/2+1)

static func _square(index:int,game:String,flavor:="")->String:
	var x:=index%9;var y:=index/9
	if game=="shogi":return str(9-x)+char(97+y)
	return char(97+x)+str((10 if flavor=="fairy_stockfish" else 9)-y)

static func move_text(a:Dictionary,game:String,flavor:="")->String:
	if a.get("type","") not in ["move","drop"]:return ""
	if a.has("drop"):
		if game!="shogi":return ""
		return String(a.drop)+"*"+_square(int(a.to),game,flavor)
	return _square(int(a.from),game,flavor)+_square(int(a.to),game,flavor)+("+" if a.get("promote",false) else "")

static func resolve_move(v:Dictionary,move:String,flavor:="")->Dictionary:
	# Treat only a provider-legal action as acceptable; protocol data is never
	# applied directly to board state even if the native engine says bestmove.
	for a in v.get("actions",[]):
		if move_text(a,v.game,flavor)==move and not move.is_empty():return a
	return {}

func available(game:String)->bool:
	return game in SUPPORTED and not installed_path(game).is_empty()

func request(v:Dictionary,tag:String,milliseconds:int=400,net_path:="")->bool:
	var game:=String(v.get("game",""))
	if not game in SUPPORTED or v.get("actions",[]).is_empty() or not _pending.is_empty():return false
	if _game!=game or _phase=="closed":
		stop()
		if not _start(game,net_path):
			failed.emit(tag,"Специализированный движок не установлен или отсутствует допустимая NNUE-модель.")
			return false
	_pending={"tag":tag,"view":v.duplicate(true),"time":clampi(milliseconds,100,3000)}
	if _phase=="idle":_search()
	return true

func _start(game:String,net_path:String)->bool:
	var binary:=""
	_flavor="yaneuraou" if game=="shogi" else "fairy_stockfish"
	if game=="shogi":binary=_binary(_flavor)
	else:
		_net=net_path
		if _net.is_empty():_net=OS.get_environment("BEAVER_PIKAFISH_NET")
		# Opt-in personal Pikafish test path; no redistribution of NC weights.
		if not _net.is_empty() and _net.is_absolute_path() and not _net.contains("\n") and not _net.contains("\r") and FileAccess.file_exists(_net):
			binary=_binary("pikafish")
			if not binary.is_empty():_flavor="pikafish"
		if binary.is_empty():binary=_binary("fairy_stockfish")
		if _flavor=="fairy_stockfish":_net=""
	if binary.is_empty():return false
	var child:=OS.execute_with_pipe(binary,[],false)
	if child.is_empty():return false
	_pid=int(child.pid);_io=child.stdio;_stderr=child.stderr
	_game=game;_phase="hello";_deadline=Time.get_ticks_msec()+START_TIMEOUT
	set_process(true)
	return _send("usi" if game=="shogi" else "uci")

func _send(command:String)->bool:
	if _io==null:return false
	return _io.store_buffer((command+"\n").to_utf8_buffer())

func _configure()->void:
	var commands:Array[String]=[]
	for name in ["Threads","USI_Hash","Hash"]:
		if _option_names.has(name):commands.append("setoption name "+name+" value "+("1" if name=="Threads" else "32"))
	for name in ["USI_Ponder","Ponder","OwnBook"]:
		if _option_names.has(name):commands.append("setoption name "+name+" value false")
	if _flavor=="fairy_stockfish":
		commands.append("setoption name UCI_Variant value xiangqi")
		commands.append("setoption name Use NNUE value false")
	elif _flavor=="pikafish":commands.append("setoption name EvalFile value "+_net)
	commands.append("isready")
	_phase="ready";_deadline=Time.get_ticks_msec()+START_TIMEOUT
	if not _send("\n".join(commands)):_fail("Ошибка конфигурации")

func _search()->void:
	if _pending.is_empty():return
	var v:Dictionary=_pending.view
	var position:="position sfen "+sfen(v) if _game=="shogi" else "position fen "+fen(v)
	# Known history can be encoded in future requests from startpos; current
	# snapshot is exact and own adjudicator controls all repetition endings.
	_phase="search";_deadline=Time.get_ticks_msec()+int(_pending.time)+7000
	_parsed={}
	if not _send(position+"\ngo movetime "+str(_pending.time)):_fail("Ошибка запуска поиска")

func _read(stream:FileAccess)->PackedByteArray:
	if stream==null:return PackedByteArray()
	var n:=mini(MAX_READ,stream.get_length())
	return stream.get_buffer(n) if n>0 else PackedByteArray()

func _process(_delta:float)->void:
	if _pid<0:return
	_errors=(_errors+_read(_stderr).get_string_from_utf8()).right(1024)
	_buffer.append_array(_read(_io))
	var i:=0
	while i<_buffer.size():
		if _buffer[i]!=10:i+=1;continue
		var line:=_buffer.slice(0,i).get_string_from_utf8().strip_edges()
		_buffer=_buffer.slice(i+1);i=0
		_line(line)
		if _pid<0:return
	if _buffer.size()>MAX_BUFFER:_fail("Слишком длинный ответ движка")
	elif not OS.is_process_running(_pid):_fail("Движок завершился: "+_errors)
	elif _deadline>0 and Time.get_ticks_msec()>=_deadline:_fail("Движок не ответил вовремя")

func _line(line:String)->void:
	if line.begins_with("id name "):_identity=line.substr(8)
	if line.begins_with("option name "):
		var cut:=line.find(" type ")
		if cut>12:_option_names[line.substr(12,cut-12)]=true
	if _phase=="hello" and line in ["usiok","uciok"]:_configure();return
	if _phase=="ready" and line=="readyok":
		_phase="idle";_deadline=0;engine_ready.emit(_identity);_search();return
	if _phase!="search":return
	if line.begins_with("info "):
		var words:=line.split(" ",false)
		for key in ["depth","nodes","nps","time"]:
			var j:=words.find(key)
			if j>=0 and j+1<words.size():_parsed[key]=int(words[j+1])
		var score:=words.find("score")
		if score>=0 and score+2<words.size():_parsed["score_type"]=words[score+1];_parsed["score"]=int(words[score+2])
		var j:=words.find("pv")
		if j>=0:_parsed["pv"]=Array(words.slice(j+1))
		return
	if line.begins_with("bestmove "):
		var words:=line.split(" ",false)
		if words.size()<2:_fail("Пустой ответ bestmove");return
		var v:Dictionary=_pending.view
		var action:=resolve_move(v,words[1],_flavor)
		var tag:=String(_pending.tag)
		if action.is_empty() and words[1]=="win" and _game=="shogi":
			for candidate in v.actions:
				if candidate.id=="declare_impasse":action=candidate;break
		if action.is_empty():_fail("Неподтверждённый локальными правилами ход: "+words[1]);return
		_pending.clear();_phase="idle";_deadline=0
		_parsed["engine"]=_identity
		answered.emit(tag,action,_parsed.duplicate(true))

func _fail(reason:String)->void:
	var tag:=String(_pending.get("tag",""))
	stop();failed.emit(tag,reason)

func stop()->void:
	set_process(false)
	if _pid>0 and OS.is_process_running(_pid):OS.kill(_pid)
	_pid=-1
	if _io!=null:_io.close()
	if _stderr!=null:_stderr.close()
	_io=null;_stderr=null;_buffer.clear();_pending.clear();_option_names.clear()
	_deadline=0;_phase="closed";_game="";_errors="";_identity=""

func _exit_tree()->void:stop()
