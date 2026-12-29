extends RefCounted
const Digital=preload("res://scripts/intellectual/electronics/digital.gd")
const Turing=preload("res://scripts/intellectual/electronics/turing.gd")
static func games()->Array:
 return [
 {"id":"digital_electronics","title":"Цифровая электроника","variants":[{"id":"sandbox","title":"Лаборатория конструктора"},{"id":"cpu_lab","title":"Восьмибитная машина"},{"id":"course","title":"Учебные стенды"}],"players":1,"deck_sizes":[],"description":"Собирайте работающие цифровые схемы, исследуйте сигналы и строите процессор.","difficulty":5,"minutes":[10,90],"luck":0},
 {"id":"turing_machine","title":"Машина Тьюринга","variants":[{"id":"sandbox","title":"Программирование ленты"},{"id":"unary_add","title":"Сложение в унарной записи"},{"id":"binary_increment","title":"Двоичный инкремент"},{"id":"erase","title":"Стирание ленты"}],"players":1,"deck_sizes":[],"description":"Конечный автомат, неограничиваемая по длине рабочая лента и ваша таблица переходов.","difficulty":4,"minutes":[5,60],"luck":0}]
static func new_game(game:String,variant:String,seed:int,options:Dictionary={})->Dictionary:
 var s={}
 if game=="digital_electronics":
  if variant=="cpu_lab":s=Digital.cpu()
  elif variant=="course":s=Digital.lab(clampi(int(options.get("lesson",0)),0,5));s.variant=variant
  elif variant=="sandbox":s=Digital.fresh()
 elif game=="turing_machine":
  if variant not in ["sandbox","unary_add","binary_increment","erase"]:return {}
  s=Turing.demo(variant)
 if not s.is_empty():s.seed=seed
 return s
static func validate(s:Dictionary)->bool:
 if s.get("status")!="playing" or s.get("turn")!=0 or not s.get("running") is bool or int(s.get("frequency",0)) not in range(1,41):return false
 if s.get("game")=="digital_electronics":return Digital.validate(s)
 if s.get("game")=="turing_machine":return Turing.validate(s)
 return false
static func legal_actions(s:Dictionary,seat:int=0)->Array:
 if seat!=0 or not validate(s):return []
 return _legal_actions_valid(s)
static func _legal_actions_valid(s:Dictionary)->Array:
 var names=["pause","frequency","tick"]+(["input","pulse"] if s.game=="digital_electronics" else []) if s.running else ["run","step","frequency"]
 if s.game=="turing_machine":names.append("inspect_tape")
 if not s.running:
  names+=["place","remove","move","wire","bus","unwire","input","pulse","parameter","memory","probe","clear_trace","save_chip","place_chip","save_circuit","load_circuit","delete_circuit","clear","lab"] if s.game=="digital_electronics" else ["alphabet","states","rule","remove_rule","write","head","reset","undo","break_state","break_cell","save_program","load_program","delete_program","demo","set_state"]
 return names.map(func(t):return {"type":t,"parameterized":true})
static func _bad(s:Dictionary,error:String)->Dictionary:return {"ok":false,"state":s,"error":error}
static func _good(s:Dictionary)->Dictionary:return {"ok":true,"state":s,"error":""}
static func _position(v:Variant)->bool:return v is Array and v.size()==2 and (v[0] is int or v[0] is float) and (v[1] is int or v[1] is float) and is_finite(float(v[0])) and is_finite(float(v[1])) and float(v[0])>=0. and float(v[0])<=1. and float(v[1])>=0. and float(v[1])<=1.
static func _name(value:Variant)->String:return String(value).strip_edges().left(40) if value is String else ""
static func apply_action(state:Dictionary,action:Dictionary)->Dictionary:
 if not validate(state):return _bad(state,"Повреждённое состояние")
 var type:String=str(action.get("type",""));var allowed=_legal_actions_valid(state).map(func(a):return a.type)
 if type not in allowed:return _bad(state,"Действие сейчас недоступно")
 var s=state.duplicate(true)
 match type:
  "frequency":s.frequency=clampi(int(action.get("value",8)),1,40)
  "run":
   s.running=true
   if s.game=="turing_machine":s.stopped="running"
  "pause":s.running=false
  "step","tick":
   var count=clampi(int(action.get("count",1)),1,64)
   if s.game=="digital_electronics":Digital.advance_owned(s,count)
   else:Turing.advance_owned(s,count,type=="tick")
  _:
   if s.game=="digital_electronics":
    if not _digital(s,type,action):return _bad(state,"Недопустимый вывод, деталь или параметр")
   elif not _turing(s,type,action):return _bad(state,"Недопустимая команда машины")
 return _good(s) if validate(s) else _bad(state,"Состояние не прошло проверку")
static func _digital(s:Dictionary,t:String,a:Dictionary)->bool:
 var id=str(a.get("id",""))
 match t:
  "place":
   var kind=str(a.get("kind",""));var pos:Variant=a.get("pos",[])
   if not _position(pos) or kind not in Digital.TYPES:return false
   return Digital.add(s,kind,pos,{},"")!=""
  "remove":return Digital.delete_node(s,id)
  "move":
   if not _position(a.get("pos",[])):return false
   if s.nodes.has(id):s.nodes[id].pos=a.pos
   elif s.instances.has(id):
    s.instances[id].pos=a.pos
    for key in s.nodes:
     if key.begins_with(id+"_"):s.nodes[key].pos=a.pos
   else:return false
  "wire":return Digital.connect_pin(s,str(a.get("from","")),str(a.get("to","")))
  "bus":return Digital.bus(s,str(a.get("source","")),str(a.get("out","q")),str(a.get("target","")),str(a.get("in","a")),int(a.get("count",8)))
  "unwire":
   var pair=[Digital.endpoint(s,str(a.get("from",""))),Digital.endpoint(s,str(a.get("to","")))]
   if pair not in s.wires:return false
   s.wires.erase(pair)
  "input":
   if not s.nodes.has(id) or s.nodes[id].type not in ["INPUT","INPUT8","POWER","BUTTON"]:return false
   s.nodes[id].params.value=clampi(int(a.get("value",0)),0,255) if s.nodes[id].type=="INPUT8" else Digital.bit(a.get("value",0))
  "pulse":
   if not s.nodes.has(id) or s.nodes[id].type!="BUTTON":return false
   s.nodes[id].params.pulse_until=int(s.time)+clampi(int(a.get("count",2)),2,120)
  "parameter":
   if not s.nodes.has(id):return false
   var n:Dictionary=s.nodes[id];var key=str(a.get("key",""))
   if key=="name":
    var name=_name(a.get("value",""))
    if name.is_empty():return false
    n.params.name=name
   elif key=="delay":n.delay=clampi(int(a.get("value",1)),1,20)
   elif key=="half_period" and n.type=="CLOCK":n.params.half_period=clampi(int(a.get("value",8)),2,100)
   elif key=="enabled" and n.type=="CLOCK":n.params.enabled=bool(a.get("value",true))
   else:return false
  "memory":
   if not s.nodes.has(id) or s.nodes[id].type not in ["ROM","RAM"]:return false
   var address=int(a.get("address",-1));var v=int(a.get("value",-1))
   if address not in range(256) or v not in range(256):return false
   var n:Dictionary=s.nodes[id];var mem:Dictionary=n.memo.get("memory",n.params.get("memory",{})).duplicate()
   mem[str(address)]=v;n.memo.memory=mem;n.params.memory=mem.duplicate()
  "probe":
   var p=str(a.get("pin",""))
   if not Digital.pin_ok(s,p,true) and not Digital.pin_ok(s,p,false):return false
   if p in s.probes:s.probes.erase(p)
   elif s.probes.size()<12:s.probes.append(p)
   else:return false
  "clear_trace":s.trace.clear()
  "save_chip":
   if var_to_bytes(s.chips).size()+var_to_bytes(s.nodes).size()+var_to_bytes(s.wires).size()>768*1024:return false
   return Digital.define_chip(s,_name(a.get("name","")))
  "place_chip":
   if not _position(a.get("pos",[])):return false
   return Digital.place_chip(s,_name(a.get("name","")),a.pos)!=""
  "save_circuit":
   var name=_name(a.get("name",""))
   if name.is_empty() or s.saves.size()>=12 and not s.saves.has(name):return false
   var snap=s.duplicate(true);snap.saves={}
   if var_to_bytes(s.saves).size()+var_to_bytes(snap).size()>2*1024*1024:return false
   s.saves[name]=snap
  "load_circuit":
   var name=_name(a.get("name",""))
   if not s.saves.has(name):return false
   var saved:Dictionary=s.saves[name].duplicate(true);var shelf=s.saves.duplicate(true);s.clear();s.merge(saved);s.saves=shelf;s.running=false
  "delete_circuit":
   if not s.saves.erase(_name(a.get("name",""))):return false
  "clear","lab":
   var shelf=s.saves.duplicate(true);var chips=s.chips.duplicate(true);var seed=s.get("seed",0);var variant=s.variant
   var next=Digital.fresh() if t=="clear" else Digital.lab(clampi(int(a.get("index",0)),0,5))
   s.clear();s.merge(next);s.saves=shelf;s.chips=chips;s.seed=seed;s.variant=variant
  _:return false
 return true
static func _turing(s:Dictionary,t:String,a:Dictionary)->bool:
 match t:
  "inspect_tape":
   if bool(a.get("follow",false)):s.erase("tape_view_center")
   else:s.tape_view_center=clampi(int(a.get("center",s.head)),-1000001,1000001)
  "alphabet":
   var alphabet:Variant=a.get("symbols",[]);var blank=str(a.get("blank","_"))
   if not alphabet is Array or blank not in alphabet :return false
   var seen={}
   for sym in alphabet:
    if not sym is String or sym.length()!=1 or "|" in sym or seen.has(sym):return false
    seen[sym]=true
   for v in s.tape.values():
    if v not in alphabet:return false
   if not s.rules.is_empty() and (s.alphabet!=alphabet or s.blank!=blank):return false
   s.alphabet=alphabet.duplicate();s.blank=blank
  "states":
   var states:Variant=a.get("states",[]);var start=str(a.get("start",""));var halts:Variant=a.get("halts",[])
   if not states is Array or not halts is Array or start not in states or halts.is_empty() or start in halts:return false
   var seen={}
   for q in states:
    if not q is String or q.is_empty() or q.length()>20 or "|" in q or seen.has(q):return false
    seen[q]=true
   if not s.rules.is_empty() and (s.states!=states or s.halts!=halts):return false
   s.states=states.duplicate();s.start=start;s.halts=halts.duplicate();s.state=start;s.history.clear()
  "rule":return Turing.add_rule(s,str(a.get("state","")),str(a.get("read","")),str(a.get("next","")),str(a.get("write","")),int(a.get("move",0)))
  "remove_rule":return s.rules.erase(Turing.key(str(a.get("state","")),str(a.get("read",""))))
  "write":
   s.history.clear();return Turing.write(s,int(a.get("cell",s.head)),str(a.get("symbol",s.blank)))
  "head":
   var at=int(a.get("cell",s.head))
   if abs(at)>1000000:return false
   s.head=at;s.history.clear()
  "set_state":
   var q=str(a.get("state",""))
   if q not in s.states:return false
   s.state=q;s.history.clear();s.stopped="ready"
  "reset":Turing.reset(s,bool(a.get("keep_tape",true)))
  "undo":return Turing.undo(s)
  "break_state":
   var q=str(a.get("state",""))
   if q not in s.states:return false
   if q in s.break_states:s.break_states.erase(q)
   else:s.break_states.append(q)
  "break_cell":
   var at=int(a.get("cell",s.head))
   if abs(at)>1000000:return false
   if at in s.break_cells:s.break_cells.erase(at)
   else:s.break_cells.append(at)
  "save_program":
   var name=_name(a.get("name",""))
   if name.is_empty() or s.programs.size()>=24 and not s.programs.has(name):return false
   s.programs[name]=Turing.program(s)
  "load_program":
   var name=_name(a.get("name",""))
   if not s.programs.has(name):return false
   Turing.load_program(s,s.programs[name])
  "delete_program":return s.programs.erase(_name(a.get("name","")))
  "demo":
   var name=str(a.get("name",""))
   if name not in ["sandbox","unary_add","binary_increment","erase"]:return false
   var saved=s.programs.duplicate(true);var seed=s.get("seed",0);var variant=s.variant
   var fresh=Turing.demo(name);s.clear();s.merge(fresh);s.programs=saved;s.seed=seed;s.variant=variant
  _:return false
 return true
static func view(s:Dictionary,seat:int=0)->Dictionary:
 if seat!=0 or not validate(s):return {}
 return view_validated(s,seat)
static func view_validated(s:Dictionary,seat:int=0)->Dictionary:
 if seat!=0:return {}
 var v={}
 # Never send whole stored file snapshots or a 16K-cell sparse tape to the
 # renderer. The canonical state remains complete for saves and undo.
 for k in s:
  if k in ["saves","chips","programs"]:
   v[k]={}
   for name in s[k]:v[k][name]=true
  elif k=="tape":
   v.tape={}
   var center=int(s.get("tape_view_center",s.head))
   for i in range(-3,4):
    var cell=str(center+i)
    if s.tape.has(cell):v.tape[cell]=s.tape[cell]
   v.tape_size=s.tape.size()
  elif k=="history":v.history=s.history.slice(maxi(0,s.history.size()-9)).duplicate(true)
  elif k=="trace":v.trace=s.trace.slice(maxi(0,s.trace.size()-96)).duplicate(true)
  elif k=="events":continue
  else:v[k]=s[k].duplicate(true) if s[k] is Dictionary or s[k] is Array else s[k]
 v.actions=_legal_actions_valid(s);v.tick_interval=1.0/float(s.frequency);v.tick_batch=1
 if s.game=="digital_electronics":
  v.types=Digital.TYPES.duplicate();v.pin_specs={}
  var shape=[]
  for id in s.nodes:
   var n:Dictionary=s.nodes[id];shape.append([id,n.type,n.pos,n.params.get("name","")])
  v.topology_key=hash([shape,s.wires,s.instances])
  for t in Digital.TYPES:v.pin_specs[t]=Digital.spec(t)
 else:v.read=Turing.read(s)
 return v
