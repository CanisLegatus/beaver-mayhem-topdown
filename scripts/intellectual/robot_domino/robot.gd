extends RefCounted
## Deterministic teaching controller. One clock = 0.1s of simulated robot time.
const VARIANTS=["maze","line","sort","carry","avoid","autonav","custom"]
const OPS=["DRIVE","SET","ADD","SUB","MUL","DIV","MOD","AND","OR","XOR","NOT","CMP","JMP","JZ","JNZ","JG","JL","CALL","RET","PUSH","POP","LOAD","STORE","READ","WRITE","WAIT","HALT"]
const PORTS=["DIST","COLOR","BUMPER","LIGHT","X","Z","HEADING","GRIP","HOLDING","ARM","LEFT","RIGHT","SWITCH0","SWITCH1","SWITCH2","SWITCH3","LED0","LED1","LED2","LED3","IN0","IN1","IN2","IN3","IN4","IN5","IN6","IN7","OUT0","OUT1","OUT2","OUT3","OUT4","OUT5","OUT6","OUT7"]
static func terrain(variant:String)->Dictionary:
	var w=10;var h=8;var cells=[]
	for z in range(h):
		for x in range(w):
			var k="floor"
			if x==0 or z==0 or x==w-1 or z==h-1:k="wall"
			elif variant=="maze" and ((x==4 and z!=5) or (x==6 and z>2)):k="wall"
			elif variant=="avoid" and (x in [3,6] and z in [2,4,6] or x==5 and z==3):k="wall"
			elif variant=="line" and (z==2 and x>=2 and x<=7 or x==7 and z>=2 and z<=5):k="line"
			elif variant=="sort" and x==8 and z in [2,3,4]:k=["red","green","blue"][z-2]
			cells.append(k)
	var objects=[]
	if variant=="sort":
		for j in range(3):objects.append({"id":j,"color":j+2,"x":2.5,"z":float(2+j)+.5,"held":false})
	if variant=="carry":objects.append({"id":0,"color":2,"x":3.5,"z":2.5,"held":false})
	return {"w":w,"h":h,"cells":cells,"objects":objects,"exit":[8,5] if variant=="line" else [8,6]}
static func init(variant:String,seed_:int,o:Dictionary)->Dictionary:
	if not variant in VARIANTS:return {}
	var supplied_board:Variant=o.get("digital_board",{})
	if not supplied_board is Dictionary:return {}
	if not supplied_board.is_empty():
		var path="res://scripts/intellectual/electronics/digital.gd"
		if not ResourceLoader.exists(path) or not bool(load(path).validate(supplied_board)):return {}
	var map=terrain(variant)
	if variant=="custom" and o.has("terrain"):
		var t=o.terrain
		if t is Dictionary and _map_valid(t):map=t.duplicate(true)
		else:return {}
	var registers={}
	for i in range(16):registers["R"+str(i)]=0
	var mem=[];mem.resize(256);mem.fill(0)
	var io={}
	for k in PORTS:io[k]=0
	var s={"digital_board":o.get("digital_board",{}).duplicate(true),"initial_map":map.duplicate(true),"game":"programmable_robot","variant":variant,"seed":seed_,"status":"playing","turn":0,"running":false,"program":"; R0 = distance ahead\nloop: READ R0 DIST\nCMP R0 25\nJL stop\nWRITE LEFT 80\nWRITE RIGHT 80\nWAIT 2\nJMP loop\nstop: WRITE LEFT 0\nWRITE RIGHT 0\nHALT","code":[],"labels":{},"registers":registers,"memory":mem,"stack":[],"calls":[],"pc":0,"cmp":0,"wait":0,"clock":0,"instructions":0,"budget":clampi(int(o.get("instructions",3000)),100,15000),"time_budget":clampi(int(o.get("ticks",2400)),80,15000),"fault":"","halted":false,"map":map,"x":2.5 if variant=="line" else 1.5,"z":2.5 if variant in ["line","sort","carry"] else 1.5,"angle":0.0,"left_odometer":0.0,"right_odometer":0.0,"arm":0.0,"grip":-1,"io":io,"line_samples":0,"covered":[]}
	if not _compile(s,str(o.get("program",s.program))):return {}
	_sensors(s);return s
static func _fault(s:Dictionary,what:String):
	s.fault=what;s.running=false;s.io.LEFT=0;s.io.RIGHT=0
static func _compile(s:Dictionary,src:String)->bool:
	if src.length()>16000:_fault(s,"Слишком длинная программа");return false
	var code=[];var labels={};var line=0
	for raw in src.split("\n"):
		line+=1
		var text=raw.split(";")[0].strip_edges().to_upper()
		if text.is_empty():continue
		if ":" in text:
			var parts=text.split(":",true,1);var lab=parts[0].strip_edges()
			if lab.is_empty() or labels.has(lab) or lab.is_valid_int():_fault(s,"Неверная/повторная метка: строка "+str(line));return false
			labels[lab]=code.size();text=parts[1].strip_edges()
			if text.is_empty():continue
		var tokens=text.replace(","," ").replace("\t"," ").split(" ",false)
		if not tokens[0] in OPS:_fault(s,"Неизвестная команда, строка "+str(line));return false
		code.append({"op":tokens[0],"args":Array(tokens).slice(1),"line":line})
	if code.is_empty():_fault(s,"Пустая программа");return false
	s.program=src;s.code=code;s.labels=labels;s.pc=0;s.wait=0;s.calls=[];s.stack=[];s.fault="";s.halted=false;s.instructions=0;s.running=false;s.io.LEFT=0;s.io.RIGHT=0
	return true
static func _val(s:Dictionary,v:String)->Variant:
	if s.registers.has(v):return int(s.registers[v])
	if v.is_valid_int():return clampi(int(v),-2147483648,2147483647)
	return null
static func _clamp(v:int)->int:return clampi(v,-2147483648,2147483647)
static func _jump(s:Dictionary,arg:String)->bool:
	var dest=s.labels.get(arg,-1)
	if arg.is_valid_int():dest=int(arg)
	if dest<0 or dest>=s.code.size():_fault(s,"Переход за пределы программы");return false
	s.pc=int(dest);return true
static func _instruction(s:Dictionary):
	if s.halted or not s.fault.is_empty():return
	if s.pc<0 or s.pc>=s.code.size():_fault(s,"PC вне программы (нужен HALT)");return
	if s.instructions>=s.budget:_fault(s,"Исчерпан бюджет инструкций");s.status="lost";return
	var ins:Dictionary=s.code[s.pc];var op:String=ins.op;var a:Array=ins.args
	var binary=op in ["DRIVE","SET","ADD","SUB","MUL","DIV","MOD","AND","OR","XOR","CMP","LOAD","STORE","READ","WRITE"]
	var unary=op in ["NOT","JMP","JZ","JNZ","JG","JL","CALL","PUSH","POP","WAIT"]
	if a.size()!=(2 if binary else (1 if unary else 0)):_fault(s,"Число операндов, строка "+str(ins.line));return
	s.pc+=1;s.instructions+=1
	if op in ["JMP","JZ","JNZ","JG","JL","CALL"]:
		var go=op in ["JMP","CALL"] or (op=="JZ" and s.cmp==0) or (op=="JNZ" and s.cmp!=0) or (op=="JG" and s.cmp>0) or (op=="JL" and s.cmp<0)
		if go:
			if op=="CALL":
				if s.calls.size()>=64:_fault(s,"Переполнение стека вызовов");return
				s.calls.append(s.pc)
			_jump(s,a[0])
		return
	if op=="RET":
		if s.calls.is_empty():_fault(s,"RET без CALL")
		else:s.pc=s.calls.pop_back()
		return
	if op=="HALT":s.halted=true;s.running=false;s.io.LEFT=0;s.io.RIGHT=0;return
	if op=="POP":
		if s.stack.is_empty() or not s.registers.has(a[0]):_fault(s,"Ошибка POP")
		else:s.registers[a[0]]=s.stack.pop_back()
		return
	if op in ["PUSH","WAIT"]:
		var v=_val(s,a[0])
		if v==null:_fault(s,"Ошибка операнда");return
		if op=="WAIT":s.wait=clampi(v,0,500)
		elif s.stack.size()>=64:_fault(s,"Переполнение стека")
		else:s.stack.append(v)
		return
	if op=="READ":
		if not s.registers.has(a[0]) or not s.io.has(a[1]):_fault(s,"Неверный порт READ");return
		s.registers[a[0]]=int(s.io[a[1]]);return
	if op=="DRIVE":
		var l=_val(s,a[0]);var r=_val(s,a[1])
		if l==null or r==null:_fault(s,"Неверный DRIVE");return
		s.io.LEFT=clampi(l,-100,100);s.io.RIGHT=clampi(r,-100,100);return
	if op=="WRITE":
		var v=_val(s,a[1])
		if v==null or not (a[0] in ["LEFT","RIGHT","ARM","GRIP"] or a[0].begins_with("LED") or a[0].begins_with("OUT")) or not s.io.has(a[0]):_fault(s,"Недоступный порт WRITE");return
		s.io[a[0]]=clampi(v,-100,100) if a[0] in ["LEFT","RIGHT"] else clampi(v,0,100) if a[0] in ["ARM","GRIP"] else int(v!=0)
		return
	if op=="STORE":
		var addr=_val(s,a[0]);var v=_val(s,a[1])
		if addr==null or v==null or addr<0 or addr>=256:_fault(s,"Недействительный адрес STORE");return
		s.memory[addr]=v;return
	if op=="CMP":
		var x=_val(s,a[0]);var y=_val(s,a[1])
		if x==null or y==null:_fault(s,"Операнд CMP");return
		s.cmp=signi(x-y);return
	if not s.registers.has(a[0]):_fault(s,"Назначение должно быть регистром");return
	var old=int(s.registers[a[0]])
	if op=="NOT":s.registers[a[0]]=_clamp(~old);return
	var v=_val(s,a[1])
	if v==null:_fault(s,"Неизвестный операнд");return
	var out=old
	match op:
		"SET":out=v
		"ADD":out=old+v
		"SUB":out=old-v
		"MUL":out=old*v
		"DIV","MOD":
			if v==0:_fault(s,"Деление на ноль");return
			out=int(float(old)/v) if op=="DIV" else old%v
		"AND":out=old&v
		"OR":out=old|v
		"XOR":out=old^v
		"LOAD":
			if v<0 or v>=256:_fault(s,"Недействительный адрес LOAD");return
			out=s.memory[v]
	s.registers[a[0]]=_clamp(out)
static func _map_valid(m:Dictionary)->bool:
	if int(m.get("w",0)) not in range(4,25) or int(m.get("h",0)) not in range(4,25):return false
	if not m.get("cells") is Array or m.cells.size()!=int(m.w)*int(m.h) or not m.get("exit") is Array or m.exit.size()!=2 or not m.get("objects") is Array:return false
	if m.exit[0]<0 or m.exit[1]<0 or m.exit[0]>=m.w or m.exit[1]>=m.h:return false
	for c in m.cells:
		if c not in ["floor","wall","line","red","green","blue"]:return false
	for j in range(m.objects.size()):
		var o=m.objects[j]
		if not o is Dictionary or o.get("id",-1)!=j or not o.get("color",0) in [2,3,4] or not o.has("x") or not o.has("z") or not o.has("held") or o.x<0 or o.z<0 or o.x>=m.w or o.z>=m.h:return false
	return true
static func cell(s:Dictionary,x:float,z:float)->String:
	var ix=floori(x);var iz=floori(z)
	if ix<0 or iz<0 or ix>=s.map.w or iz>=s.map.h:return "wall"
	return str(s.map.cells[iz*int(s.map.w)+ix])
static func _blocked(s:Dictionary,x:float,z:float)->bool:
	for a in [Vector2(-.24,-.24),Vector2(.24,-.24),Vector2(-.24,.24),Vector2(.24,.24)]:
		if cell(s,x+a.x,z+a.y)=="wall":return true
	return false
static func _sensors(s:Dictionary):
	var forward=Vector2(cos(float(s.angle)),sin(float(s.angle)))
	var pos=Vector2(s.x,s.z);var d=0.0
	for j in range(1,81):
		d=j*.05;var p=pos+forward*d
		if cell(s,p.x,p.y)=="wall":break
	s.io.DIST=roundi(d*100);s.io.X=roundi(s.x*100);s.io.Z=roundi(s.z*100);s.io.HEADING=posmod(roundi(rad_to_deg(float(s.angle))),360)
	var probe=pos+forward*.25;var kind=cell(s,probe.x,probe.y)
	s.io.COLOR={"floor":0,"line":1,"red":2,"green":3,"blue":4}.get(kind,0)
	s.io.HOLDING=int(s.grip>=0)
	s.io.LIGHT=20 if kind=="line" else 80 if kind=="floor" else 45
static func _physics(s:Dictionary):
	var lo=float(s.io.LEFT)/100.*.12;var ro=float(s.io.RIGHT)/100.*.12
	var yaw=(ro-lo)/.44
	var move=(ro+lo)*.5
	var mid=float(s.angle)+yaw*.5
	var x=float(s.x)+move*cos(mid);var z=float(s.z)+move*sin(mid)
	s.angle=wrapf(float(s.angle)+yaw,-PI,PI)
	s.io.BUMPER=0
	if _blocked(s,x,z):s.io.BUMPER=1
	else:s.x=x;s.z=z;s.left_odometer+=lo;s.right_odometer+=ro
	s.arm=move_toward(float(s.arm),float(s.io.ARM)/100.,.12)
	var grip_p=Vector2(s.x,s.z)+Vector2(cos(s.angle),sin(s.angle))*.48
	if s.grip<0 and int(s.io.GRIP)>50 and s.arm<.35:
		for o in s.map.objects:
			if Vector2(o.x,o.z).distance_to(grip_p)<.36 and not o.held:o.held=true;s.grip=o.id;break
	for o in s.map.objects:
		if o.id==s.grip:
			o.x=grip_p.x;o.z=grip_p.y
			if s.io.GRIP<=50:o.held=false;s.grip=-1
	_sensors(s)
	var c=cell(s,s.x,s.z);var key=Vector2i(floori(s.x),floori(s.z))
	var key_s=str(key.x)+":"+str(key.y)
	if not s.covered.has(key_s):s.covered.append(key_s)
	if c=="line":s.line_samples+=1
	var at_exit=floori(s.x)==s.map.exit[0] and floori(s.z)==s.map.exit[1]
	var complete=at_exit
	if s.variant=="line":complete=at_exit and s.line_samples>=15
	if s.variant=="sort":
		complete=true
		for o in s.map.objects:
			if o.held or {"red":2,"green":3,"blue":4}.get(cell(s,o.x,o.z),-1)!=o.color:complete=false
	if s.variant=="carry":
		complete=false
		for o in s.map.objects:
			if not o.held and floori(o.x)==s.map.exit[0] and floori(o.z)==s.map.exit[1]:complete=true
	if complete:s.running=false;s.io.LEFT=0;s.io.RIGHT=0;s.status="won";s.winning_seats=[0]
static func tick(s:Dictionary,one:bool=false):
	if s.status!="playing" or s.halted or not s.fault.is_empty():return
	if s.clock>=s.time_budget:_fault(s,"Время исчерпано");s.status="lost";return
	s.clock+=1
	if s.wait>0:s.wait-=1
	else:_instruction(s)
	if s.fault.is_empty():
		_physics(s)
		_clock_board(s)
	if one:s.running=false
static func legal(s:Dictionary,i:int)->Array:
	if i!=0:return []
	var a=[{"id":"reset","type":"reset","label":"Сбросить полигон"},{"id":"program","type":"program","label":"Загрузить исходный текст","parameter":"text","text":s.program}]
	if s.status=="playing":
		a.append({"id":"pause","type":"pause","label":"Пауза"} if s.running else {"id":"run","type":"run","label":"Запуск"})
		if not s.running:a.append({"id":"step","type":"step","label":"Один такт"})
		for j in range(4):a.append({"id":"switch"+str(j),"type":"switch","index":j,"label":"Переключатель "+str(j)})
		if s.variant=="custom" and not s.running:a.append({"id":"edit_cell","type":"edit_cell","label":"Модуль полигона","parameters":["x","z","kind"]})
	return a
static func apply(s0:Dictionary,req:Dictionary)->Dictionary:
	var s=s0.duplicate(true);var id=str(req.get("id",""));var kind=str(req.get("type",""))
	var ok=false
	for a in legal(s,0):
		if a.id==id and a.type==kind:ok=true;break
	if kind=="tick" and s.running and s.status=="playing":
		for j in range(clampi(int(req.get("count",1)),1,64)):
			if not s.running:break
			tick(s)
		ok=true
	elif ok:
		match kind:
			"program":
				if not req.get("text") is String or not _compile(s,req.text):ok=false
			"reset":
				var saved_program:String=s.program
				var reset_map:Dictionary=s.initial_map.duplicate(true);var board:Dictionary=s.digital_board.duplicate(true)
				if s.variant=="custom":reset_map.cells=s.map.cells.duplicate()
				s=init(s.variant,s.seed,{"terrain":reset_map,"ticks":s.time_budget,"instructions":s.budget,"digital_board":board});_compile(s,saved_program)
			"run":
				if s.halted or not s.fault.is_empty():ok=false
				else:s.running=true
			"pause":s.running=false
			"step":tick(s,true)
			"switch":
				var j=int(id.trim_prefix("switch"));s.io["SWITCH"+str(j)]=1-int(s.io["SWITCH"+str(j)])
			"edit_cell":
				var x=int(req.get("x",-1));var z=int(req.get("z",-1));var k=str(req.get("kind",""))
				if s.running or x<0 or z<0 or x>=s.map.w or z>=s.map.h or not k in ["floor","wall","line","red","green","blue"] or (k=="wall" and Vector2(s.x,s.z).distance_to(Vector2(x+.5,z+.5))<.8):ok=false
				else:s.map.cells[z*s.map.w+x]=k;_sensors(s)
	if not ok:return {"ok":false,"state":s0,"error":s.fault if not s.fault.is_empty() else "Недопустимая команда"}
	return {"ok":true,"state":s,"error":""}
static func view(s:Dictionary)->Dictionary:
	var o=s.duplicate(true);o.debug_line=int(s.code[s.pc].line)-1 if s.pc>=0 and s.pc<s.code.size() else -1;o.erase("seed");o.erase("code");o.erase("labels");o.erase("initial_map");o.erase("digital_board");o.actions=legal(s,0);o.tick_interval=.10;o.tick_batch=1;o.message="PC "+str(s.pc)+" · "+("Остановка" if s.halted else s.fault if not s.fault.is_empty() else "Такт "+str(s.clock));return o
static func valid(s:Dictionary)->bool:
	return s.get("variant") in VARIANTS and s.memory.size()==256 and s.registers.size()==16 and _map_valid(s.map) and s.pc>=0 and s.clock>=0 and s.grip>=-1 and s.grip<s.map.objects.size() and not _blocked(s,s.x,s.z)
# Optional public circuit co-simulation. Every robot tick corresponds to one
# deterministic digital tick. Bytes map to little-endian IN0...IN7 and OUT0...OUT7
# by stable named input/output nodes. No real hardware and no secret state.
static func _clock_board(s:Dictionary)->void:
	if s.digital_board.is_empty():return
	var path="res://scripts/intellectual/electronics/digital.gd"
	if not ResourceLoader.exists(path):return
	var e=load(path)
	if not e.has_method("set_inputs") or not e.has_method("advance") or not e.has_method("port_values") or not e.validate(s.digital_board):return
	var ports=port_values(s);var pin_names={}
	for k in ports:pin_names[k]=ports[k]
	var out_byte=0
	for j in range(8):out_byte|=(int(s.io["OUT"+str(j)])&1)<<j
	pin_names["OUT"]=out_byte
	var board=e.set_inputs(s.digital_board,pin_names)
	board=e.advance(board,1);s.digital_board=board
	var result=e.port_values(board)
	var next=set_external_inputs(s,result)
	s.io=next.io
static func port_values(s:Dictionary)->Dictionary:
	var out={}
	for k in s.io:
		if k.begins_with("OUT") or k in ["DIST","COLOR","BUMPER","LIGHT","X","Z","HEADING"]:out[k]=s.io[k]
	return out
static func _bit(v:Variant)->int:
	return int(v) if v is bool else int(str(v)=="1")
static func set_external_inputs(state:Dictionary,values:Dictionary)->Dictionary:
	var s=state.duplicate(true)
	for j in range(8):
		var k="IN"+str(j)
		if values.has(k):s.io[k]=_bit(values[k])
		elif values.get("IN") is Array and values.IN.size()>j:s.io[k]=_bit(values.IN[j])
	return s
