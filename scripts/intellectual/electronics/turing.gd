extends RefCounted
## Pure single-tape machine with sparse unbounded-in-both-directions tape,
## explicit transition table and reversible deterministic history.
const HISTORY_LIMIT=512
const MAX_CELLS=16384
static func fresh()->Dictionary:
 return {"schema":1,"game":"turing_machine","variant":"sandbox","status":"playing","turn":0,"alphabet":["_","0","1"],"states":["start","halt"],"blank":"_","start":"start","halts":["halt"],"state":"start","head":0,"tape":{},"rules":{},"steps":0,"history":[],"running":false,"frequency":4,"break_states":[],"break_cells":[],"stopped":"ready","programs":{},"lesson":0}
static func key(q:String,symbol:String)->String:return q+"|"+symbol
static func read(s:Dictionary)->String:return str(s.tape.get(str(s.head),s.blank))
static func write(s:Dictionary,at:int,symbol:String)->bool:
 if symbol not in s.alphabet or abs(at)>1000000:return false
 if symbol==s.blank:s.tape.erase(str(at))
 elif s.tape.has(str(at)) or s.tape.size()<MAX_CELLS:s.tape[str(at)]=symbol
 else:return false
 return true
static func add_rule(s:Dictionary,from:String,sym:String,to:String,out:String,move:int)->bool:
 if from not in s.states or from in s.halts or to not in s.states or sym not in s.alphabet or out not in s.alphabet or move not in [-1,0,1]:return false
 s.rules[key(from,sym)]={"next":to,"write":out,"move":move};return true
static func _step(s:Dictionary,breakpoints:bool)->bool:
 if s.state in s.halts:s.running=false;s.stopped="halt";return false
 if breakpoints and (s.state in s.break_states or s.head in s.break_cells):
  s.running=false;s.stopped="breakpoint";return false
 var sym=read(s);var k=key(s.state,sym)
 if not s.rules.has(k):s.running=false;s.stopped="missing_rule";return false
 var rule:Dictionary=s.rules[k]
 var old={"state":s.state,"head":s.head,"symbol":sym,"stopped":s.stopped,"steps":s.steps}
 if not write(s,int(s.head),rule.write):s.running=false;s.stopped="capacity";return false
 s.history.append(old)
 if s.history.size()>HISTORY_LIMIT:s.history.pop_front()
 s.state=rule.next;s.head=int(s.head)+int(rule.move);s.steps+=1;s.stopped="running"
 if s.state in s.halts:s.running=false;s.stopped="halt"
 return true
static func advance(state:Dictionary,count:int=1,respect_breaks:bool=false)->Dictionary:
 var s=state.duplicate(true)
 advance_owned(s,count,respect_breaks)
 return s
static func advance_owned(s:Dictionary,count:int=1,respect_breaks:bool=false)->void:
 for _j in clampi(count,1,64):
  if not _step(s,respect_breaks):break
static func undo(s:Dictionary)->bool:
 if s.history.is_empty():return false
 var old:Dictionary=s.history.pop_back()
 write(s,int(old.head),old.symbol);s.state=old.state;s.head=old.head;s.steps=old.steps;s.stopped=old.stopped;s.running=false;return true
static func program(s:Dictionary)->Dictionary:
 return {"alphabet":s.alphabet.duplicate(),"states":s.states.duplicate(),"blank":s.blank,"start":s.start,"halts":s.halts.duplicate(),"rules":s.rules.duplicate(true),"tape":s.tape.duplicate(),"head":s.head}
static func reset(s:Dictionary,keep_tape:bool=true)->void:
 s.state=s.start;s.head=0;s.history.clear();s.steps=0;s.running=false;s.stopped="ready"
 if not keep_tape:s.tape.clear()
static func load_program(s:Dictionary,p:Dictionary)->void:
 for k in ["alphabet","states","blank","start","halts","rules","tape"]:s[k]=p[k].duplicate(true) if p[k] is Array or p[k] is Dictionary else p[k]
 reset(s);s.head=int(p.get("head",0));s.break_states.clear();s.break_cells.clear()
static func validate(s:Dictionary)->bool:
 if s.get("schema")!=1 or s.get("game")!="turing_machine" or not s.get("alphabet") is Array or not s.get("states") is Array or not s.get("tape") is Dictionary or not s.get("rules") is Dictionary:return false
 if s.alphabet.size()<1 or s.alphabet.size()>16 or s.states.size()<2 or s.states.size()>32 or s.tape.size()>MAX_CELLS or s.rules.size()>s.states.size()*s.alphabet.size():return false
 if s.blank not in s.alphabet or s.state not in s.states or s.start not in s.states or not s.head is int or abs(int(s.head))>1000001:return false
 if not s.get("halts") is Array or not s.get("history") is Array or s.history.size()>HISTORY_LIMIT or not s.get("programs") is Dictionary or not s.get("break_states") is Array or not s.get("break_cells") is Array:return false
 if not s.get("steps") is int or s.steps<0 or s.programs.size()>24:return false
 for h in s.history:
  if not h is Dictionary or h.get("state") not in s.states or h.get("symbol") not in s.alphabet or not h.get("head") is int or not h.get("steps") is int or not h.get("stopped") is String:return false
 if s.has("tape_view_center") and (not s.tape_view_center is int or absi(s.tape_view_center)>1000001):return false
 for sym in s.alphabet:
  if not sym is String or sym.length()!=1 or "|" in sym:return false
 for q in s.states:
  if not q is String or q.is_empty() or q.length()>20 or "|" in q:return false
 var symbols={}
 for sym in s.alphabet:symbols[sym]=true
 if symbols.size()!=s.alphabet.size():return false
 for at in s.tape:
  if not at is String or not at.is_valid_int() or absi(int(at))>1000000 or not symbols.has(s.tape[at]) or s.tape[at]==s.blank:return false
 for q in s.halts:
  if q not in s.states:return false
 for k in s.rules:
  var parts=str(k).split("|");var r=s.rules[k]
  if parts.size()!=2 or parts[0] not in s.states or parts[0] in s.halts or parts[1] not in s.alphabet:return false
  if not r is Dictionary or r.get("next") not in s.states or r.get("write") not in s.alphabet or r.get("move") not in [-1,0,1]:return false
 return true
static func demo(name:String)->Dictionary:
 var s=fresh();s.variant=name
 if name=="unary_add":
  s.alphabet=["_","1","+"];s.states=["start","tail","erase","halt"]
  for i in 6:
   s.tape[str(i)]="+" if i==3 else "1"
  add_rule(s,"start","1","start","1",1);add_rule(s,"start","+","tail","1",1)
  add_rule(s,"tail","1","tail","1",1);add_rule(s,"tail","_","erase","_",-1)
  add_rule(s,"erase","1","halt","_",0)
 elif name=="binary_increment":
  s.states=["start","carry","halt"]
  for i in 4:s.tape[str(i)]="0" if i==0 else "1"
  for a in ["0","1"]:add_rule(s,"start",a,"start",a,1)
  add_rule(s,"start","_","carry","_",-1);add_rule(s,"carry","1","carry","0",-1)
  add_rule(s,"carry","0","halt","1",0);add_rule(s,"carry","_","halt","1",0)
 elif name=="erase":
  s.states=["start","halt"]
  for i in 5:s.tape[str(i)]=str(i%2)
  for a in ["0","1"]:add_rule(s,"start",a,"start","_",1)
  add_rule(s,"start","_","halt","_",0)
 return s
