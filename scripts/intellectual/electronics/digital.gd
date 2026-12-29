extends RefCounted
## Pure, four-valued pin simulator. Each device drives named pins; all edges
## propagate through the same scheduler, including CPU, user chips and robot ports.
const MAX_NODES=192
const MAX_WIRES=1536
const TRACE_LIMIT=512
const TYPES=["INPUT","INPUT8","POWER","BUTTON","CLOCK","LED","PROBE","OUTPUT","OUTPUT8","AND","OR","NOT","XOR","NAND","NOR","XNOR","BUFFER","TRI","MUX","DEMUX","DECODER","ENCODER","RS","D_LATCH","D_FF","JK","T_FF","COUNTER8","REGISTER8","SHIFT8","RAM","ROM","ALU8","REGFILE","PC","CPU_DECODE","7SEG","MATRIX8"]
static func bits(prefix:String,n:int)->Array:
 var a=[]
 for i in n:a.append(prefix+str(i))
 return a
static func spec(t:String)->Dictionary:
 var ins=[];var outs=[]
 match t:
  "INPUT","POWER","BUTTON","CLOCK":outs=["q"]
  "INPUT8":outs=bits("q",8)
  "LED","PROBE","OUTPUT":ins=["a"]
  "OUTPUT8":ins=bits("a",8)
  "AND","OR","XOR","NAND","NOR","XNOR":ins=["a","b"];outs=["q"]
  "NOT","BUFFER":ins=["a"];outs=["q"]
  "TRI":ins=["a","enable"];outs=["q"]
  "MUX":ins=["a","b","sel"];outs=["q"]
  "DEMUX":ins=["a","sel"];outs=["q0","q1"]
  "DECODER":ins=["a0","a1","enable"];outs=bits("q",4)
  "ENCODER":ins=bits("a",4);outs=["q0","q1","valid"]
  "RS":ins=["s","r"];outs=["q","nq"]
  "D_LATCH":ins=["d","enable"];outs=["q","nq"]
  "D_FF":ins=["d","clk","reset"];outs=["q","nq"]
  "JK":ins=["j","k","clk","reset"];outs=["q","nq"]
  "T_FF":ins=["t","clk","reset"];outs=["q","nq"]
  "COUNTER8","PC":ins=["clk","reset","enable"];outs=bits("q",8)
  "REGISTER8":ins=bits("d",8)+["clk","enable","reset"];outs=bits("q",8)
  "SHIFT8":ins=["d","clk","enable","reset","dir"];outs=bits("q",8)
  "RAM":ins=bits("a",8)+bits("d",8)+["clk","we"];outs=bits("q",8)
  "ROM":ins=bits("a",8);outs=bits("q",8)
  "ALU8":ins=bits("a",8)+bits("b",8)+bits("op",3);outs=bits("q",8)+["carry","zero"]
  "REGFILE":ins=bits("ra",2)+bits("rb",2)+bits("wa",2)+bits("d",8)+["clk","we"];outs=bits("qa",8)+bits("qb",8)
  "CPU_DECODE":ins=bits("i",8);outs=bits("imm",8)+bits("op",3)+["acc_we","b_we","mem_we","pc_en","halt","load_mem","use_b","load_imm"]
  "7SEG":ins=bits("a",4);outs=bits("seg",7)
  "MATRIX8":ins=bits("row",8)+bits("col",8)
 return {"inputs":ins,"outputs":outs}
static func bit(v:Variant)->String:
 if v is String:return v if v in ["0","1","Z","X"] else "X"
 if v is bool:return "1" if v else "0"
 if v is int or v is float:return "0" if v==0 else "1" if v==1 else "X"
 return "X"
static func logic(v:String)->String:return "X" if v=="Z" else v
static func inv(v:String)->String:return "1" if v=="0" else "0" if v=="1" else "X"
static func gate(t:String,a:String,b:String)->String:
 a=logic(a);b=logic(b)
 var out="X"
 match t:
  "AND","NAND":out="0" if "0" in [a,b] else "1" if a==b and a=="1" else "X"
  "OR","NOR":out="1" if "1" in [a,b] else "0" if a==b and a=="0" else "X"
  "XOR","XNOR":
   if a in ["0","1"] and b in ["0","1"]:out="0" if a==b else "1"
 return inv(out) if t in ["NAND","NOR","XNOR"] else out
static func resolve(values:Array)->String:
 var used="Z"
 for raw in values:
  var v=bit(raw)
  if v=="Z":continue
  if used=="Z":used=v
  elif used!=v:return "X"
 return used
static func read_num(pins:Dictionary,prefix:String,width:int)->int:
 var n=0
 for i in width:
  var v=logic(str(pins.get(prefix+str(i),"Z")))
  if v=="X":return -1
  if v=="1":n|=1<<i
 return n
static func write_num(result:Dictionary,prefix:String,width:int,value:int)->void:
 for i in width:result[prefix+str(i)]="X" if value<0 else str((value>>i)&1)
static func fresh()->Dictionary:
 return {"schema":1,"game":"digital_electronics","variant":"sandbox","status":"playing","turn":0,"time":0,"nodes":{},"wires":[],"next_id":1,"events":{},"trace":[],"probes":[],"running":false,"frequency":8,"chips":{},"instances":{},"saves":{},"lesson":0}
static func node(t:String,id:String,pos:Array,params:Dictionary={})->Dictionary:
 var outputs={}
 for pin in spec(t).outputs:outputs[pin]="Z"
 return {"id":id,"type":t,"pos":pos.duplicate(),"params":params.duplicate(true),"outputs":outputs,"inputs":{},"memo":{},"delay":clampi(int(params.get("delay",1)),1,20)}
static func add(s:Dictionary,t:String,pos:Array,params:Dictionary={},id:String="")->String:
 if t not in TYPES or s.nodes.size()>=MAX_NODES:return ""
 if id=="":id="n"+str(s.next_id);s.next_id+=1
 if s.nodes.has(id):return ""
 s.nodes[id]=node(t,id,pos,params);return id
static func split_pin(p:String)->Array:return p.rsplit(".",true,1)
static func endpoint(s:Dictionary,p:String)->String:
 if s.instances.has(p.get_slice(".",0)):
  var aliases:Dictionary=s.instances[p.get_slice(".",0)].get("ports",{})
  return str(aliases.get(p.substr(p.find(".")+1),""))
 return p
static func pin_ok(s:Dictionary,p:String,output:bool)->bool:
 var a=split_pin(p)
 return a.size()==2 and s.nodes.has(a[0]) and a[1] in spec(s.nodes[a[0]].type)["outputs" if output else "inputs"]
static func connect_pin(s:Dictionary,source:String,target:String)->bool:
 source=endpoint(s,source);target=endpoint(s,target)
 if s.wires.size()>=MAX_WIRES or not pin_ok(s,source,true) or not pin_ok(s,target,false):return false
 for w in s.wires:
  if w==[source,target]:return false
 s.wires.append([source,target]);return true
static func bus(s:Dictionary,source:String,sp:String,target:String,tp:String,count:int)->bool:
 if count<1 or count>64:return false
 var before=s.wires.duplicate(true)
 for i in count:
  if not connect_pin(s,source+"."+sp+str(i),target+"."+tp+str(i)):
   s.wires=before;return false
 return true
static func input_map(s:Dictionary)->Dictionary:
 var map={}
 for w in s.wires:
  var a=split_pin(w[0])
  if not map.has(w[1]):map[w[1]]=[]
  map[w[1]].append(s.nodes[a[0]].outputs.get(a[1],"Z"))
 var ins={}
 for id in s.nodes:
  var n:Dictionary=s.nodes[id];var r={}
  for p in spec(n.type).inputs:r[p]=resolve(map.get(id+"."+p,[]))
  ins[id]=r
 return ins
static func edge(n:Dictionary,i:Dictionary)->bool:
 var v:String=i.get("clk","Z");var old:String=n.memo.get("clk","0")
 n.memo.clk=v
 return v=="1" and old=="0"
static func known(v:String)->bool:return v in ["0","1"]
static func qval(n:Dictionary)->String:return str(n.memo.get("q","0"))
static func eval_node(n:Dictionary,i:Dictionary,time:int)->Dictionary:
 var r={};var t:String=n.type;var params:Dictionary=n.params
 var a:String=i.get("a","Z");var b:String=i.get("b","Z")
 match t:
  "POWER","INPUT","BUTTON":r.q="1" if t=="BUTTON" and int(params.get("pulse_until",0))>time else bit(params.get("value",1 if t=="POWER" else 0))
  "INPUT8":write_num(r,"q",8,int(params.get("value",0)))
  "CLOCK":r.q=str((time/maxi(2,int(params.get("half_period",12))))%2) if bool(params.get("enabled",true)) else "0"
  "AND","OR","XOR","NAND","NOR","XNOR":r.q=gate(t,a,b)
  "NOT":r.q=inv(a)
  "BUFFER":r.q=a
  "TRI":
   var en:String=i.enable
   r.q=a if en=="1" else "Z" if en=="0" else "X"
  "MUX":r.q=a if i.sel=="0" else b if i.sel=="1" else a if a==b else "X"
  "DEMUX":
   r.q0=a if i.sel=="0" else "0" if i.sel=="1" else "X";r.q1=a if i.sel=="1" else "0" if i.sel=="0" else "X"
  "DECODER":
   var v=read_num(i,"a",2)
   for k in 4:r["q"+str(k)]="0" if i.enable=="0" else "X" if v<0 or i.enable!="1" else str(int(k==v))
  "ENCODER":
   var v=-1;var cnt=0;var bad=false
   for k in 4:
    var x:String=i["a"+str(k)]
    if not known(x):bad=true
    elif x=="1":v=k;cnt+=1
   write_num(r,"q",2,v if cnt==1 and not bad else -1);r.valid="X" if bad else str(int(cnt==1))
  "RS","D_LATCH","D_FF","JK","T_FF":
   var q=qval(n)
   if t=="RS":
    if i.s=="1" and i.r=="0":q="1"
    elif i.r=="1" and i.s=="0":q="0"
    elif i.s!="0" or i.r!="0":q="X"
   elif t=="D_LATCH":
    if i.enable=="1":q=logic(i.d)
    elif i.enable!="0":q="X" if i.d!=q else q
   else:
    var rising=edge(n,i)
    if i.reset=="1":q="0"
    elif rising:
     match t:
      "D_FF":q=logic(i.d)
      "JK":
       if i.j=="1" and i.k=="1":q=inv(q)
       elif i.j=="1" and i.k=="0":q="1"
       elif i.j=="0" and i.k=="1":q="0"
       elif i.j!="0" or i.k!="0":q="X"
      "T_FF":q=inv(q) if i.t=="1" else q if i.t=="0" else "X"
   n.memo.q=q;r.q=q;r.nq=inv(q)
  "COUNTER8","PC","REGISTER8","SHIFT8":
   var v=int(n.memo.get("value",0));var rising=edge(n,i)
   if i.reset=="1":v=0
   elif rising and i.enable=="1":
    match t:
     "COUNTER8","PC":v=(v+1)&255 if v>=0 else -1
     "REGISTER8":v=read_num(i,"d",8)
     "SHIFT8":
      if not known(i.d) or not known(i.dir) or v<0:v=-1
      elif i.dir=="0":v=((v<<1)|int(i.d))&255
      else:v=(v>>1)|(int(i.d)<<7)
   elif rising and i.enable!="0":v=-1
   n.memo.value=v;write_num(r,"q",8,v)
  "ROM","RAM":
   var adr=read_num(i,"a",8)
   var m:Dictionary=n.memo.get("memory",params.get("memory",{})).duplicate()
   if t=="RAM":
    var rising=edge(n,i)
    if rising and i.we=="1" and adr>=0:m[str(adr)]=read_num(i,"d",8)
   n.memo.memory=m
   var v=int(m.get(str(adr),0)) if adr>=0 else -1
   write_num(r,"q",8,v)
  "REGFILE":
   var m:Array=n.memo.get("registers",[0,0,0,0]).duplicate()
   var ra=read_num(i,"ra",2);var rb=read_num(i,"rb",2);var wa=read_num(i,"wa",2)
   if edge(n,i) and i.we=="1" and wa>=0:m[wa]=read_num(i,"d",8)
   n.memo.registers=m
   write_num(r,"qa",8,int(m[ra]) if ra>=0 else -1);write_num(r,"qb",8,int(m[rb]) if rb>=0 else -1)
  "ALU8":
   var x=read_num(i,"a",8);var y=read_num(i,"b",8);var op=read_num(i,"op",3)
   var v=-1;var c="X"
   if x>=0 and y>=0 and op>=0:
    match op:
     0:v=x+y
     1:v=x-y
     2:v=x&y
     3:v=x|y
     4:v=x^y
     5:v=~x&255
     6:v=x<<1
     7:v=x>>1
    c=str(int(v<0 or v>255));v&=255
   write_num(r,"q",8,v);r.carry=c;r.zero="X" if v<0 else str(int(v==0))
  "CPU_DECODE":
   var instruction=read_num(i,"i",8);var opcode=instruction>>4 if instruction>=0 else -1
   write_num(r,"imm",8,instruction&15 if instruction>=0 else -1)
   write_num(r,"op",3,{2:0,3:1,4:2,5:4,6:0,8:0,9:0}.get(opcode,0) if opcode>=0 else -1)
   for p in ["acc_we","b_we","mem_we","pc_en","halt","load_mem","use_b","load_imm"]:
    var yes={"acc_we":opcode in [1,2,3,4,5,8,9],"b_we":opcode==7,"mem_we":opcode==6,"pc_en":opcode!=15,"halt":opcode==15,"load_mem":opcode==8,"use_b":opcode==9,"load_imm":opcode==1}[p]
    r[p]="X" if opcode<0 else str(int(yes))
   # Separate immediate-load gating pin follows opcode bit through wired logic.
  "7SEG":
   var v=read_num(i,"a",4)
   var patterns=[63,6,91,79,102,109,125,7,127,111,119,124,57,94,121,113]
   write_num(r,"seg",7,patterns[v] if v>=0 else -1)
 return r
static func _tick(s:Dictionary)->void:
 s.time+=1
 for p in s.events.keys():
  var event:Dictionary=s.events[p]
  if int(event.at)<=int(s.time):
   var a=split_pin(p)
   if s.nodes.has(a[0]):s.nodes[a[0]].outputs[a[1]]=event.value
   s.events.erase(p)
 var all=input_map(s)
 for id in s.nodes:
  var n:Dictionary=s.nodes[id];var i:Dictionary=all[id]
  n.inputs=i
  var desired:Dictionary=eval_node(n,i,int(s.time))
  for pin in desired:
   var p=id+"."+pin;var val=bit(desired[pin])
   if n.outputs.get(pin,"Z")==val:s.events.erase(p)
   elif not s.events.has(p) or s.events[p].value!=val:s.events[p]={"at":int(s.time)+int(n.delay),"value":val}
 if not s.probes.is_empty():
  var sample={}
  for p in s.probes:
   var a=split_pin(p)
   if a.size()==2 and s.nodes.has(a[0]):
    sample[p]=s.nodes[a[0]].outputs.get(a[1],s.nodes[a[0]].inputs.get(a[1],"Z"))
  s.trace.append({"t":s.time,"pins":sample})
  if s.trace.size()>TRACE_LIMIT:s.trace.pop_front()
## Batch-local graph: no hidden state in saves, no cross-worker mutable cache.
## Build once from the immutable validated topology, then run only due events
## and nodes whose inputs changed. A fresh batch evaluates all nodes once,
## including edits between calls and restores from older versions.
static func advance(state:Dictionary,ticks:int=1)->Dictionary:
 var s=state.duplicate(true)
 advance_owned(s,ticks)
 return s

static func advance_owned(s:Dictionary,ticks:int=1)->void:
 var nodes:Dictionary=s.nodes
 var specs={};var input_links={};var fanout={};var timed={};var due={};var probes={}
 for id in nodes:
  var n:Dictionary=nodes[id]
  if not specs.has(n.type):specs[n.type]=spec(n.type)
  var links={}
  for pin in specs[n.type].inputs:links[pin]=[]
  input_links[id]=links
  if n.type in ["CLOCK","BUTTON"]:timed[id]=true
 for w in s.wires:
  var src=split_pin(w[0]);var dst=split_pin(w[1])
  input_links[dst[0]][dst[1]].append([nodes[src[0]].outputs,src[1]])
  if not fanout.has(w[0]):fanout[w[0]]={}
  fanout[w[0]][dst[0]]=true
 for p in s.events:
  var at=maxi(int(s.time)+1,int(s.events[p].at))
  if not due.has(at):due[at]=[]
  due[at].append(p)
 for p in s.probes:
  var a=split_pin(p)
  if a.size()==2 and nodes.has(a[0]):probes[p]=[nodes[a[0]],a[1]]
 var first=true
 for _j in clampi(ticks,1,10000):
  s.time+=1
  var time:int=s.time
  var dirty=timed.duplicate()
  if first:
   for id in nodes:dirty[id]=true
   first=false
  for p in due.get(time,[]):
   # Inertial delays can replace/cancel pending transitions. Stale queue
   # entries intentionally remain until their due time and are ignored.
   if not s.events.has(p) or int(s.events[p].at)>time:continue
   var a=split_pin(p);var val:String=s.events[p].value
   if nodes.has(a[0]) and nodes[a[0]].outputs.get(a[1],"Z")!=val:
    nodes[a[0]].outputs[a[1]]=val
    for id in fanout.get(p,{}):dirty[id]=true
   s.events.erase(p)
  due.erase(time)
  for id in dirty:
   var n:Dictionary=nodes[id];var i={}
   for pin in input_links[id]:
    var result="Z"
    for link in input_links[id][pin]:
     var value:String=link[0].get(link[1],"Z")
     if value=="Z":continue
     if result=="Z":result=value
     elif result!=value:result="X";break
    i[pin]=result
   n.inputs=i
   var desired=eval_node(n,i,time)
   for pin in desired:
    var p=id+"."+pin;var val=bit(desired[pin])
    if n.outputs.get(pin,"Z")==val:s.events.erase(p)
    elif not s.events.has(p) or s.events[p].value!=val:
     var at=time+int(n.delay)
     s.events[p]={"at":at,"value":val}
     if not due.has(at):due[at]=[]
     due[at].append(p)
  if not s.probes.is_empty():
   var sample={}
   for p in probes:
    var link:Array=probes[p]
    sample[p]=link[0].outputs.get(link[1],link[0].inputs.get(link[1],"Z"))
   s.trace.append({"t":time,"pins":sample})
   if s.trace.size()>TRACE_LIMIT:s.trace.pop_front()
static func set_inputs(state:Dictionary,values:Dictionary)->Dictionary:
 var s=state.duplicate(true)
 for id in s.nodes:
  var n:Dictionary=s.nodes[id];var name=String(n.params.get("name",id))
  if values.has(name) and n.type in ["INPUT","INPUT8","BUTTON","POWER"]:
   n.params.value=clampi(int(values[name]),0,255) if n.type=="INPUT8" else bit(values[name])
 return s
static func port_values(s:Dictionary)->Dictionary:
 var out={}
 for id in s.nodes:
  var n:Dictionary=s.nodes[id];var name=String(n.params.get("name",id))
  if n.type=="OUTPUT":out[name]=n.inputs.get("a","Z")
  elif n.type=="OUTPUT8":
   var arr=[]
   for i in 8:arr.append(n.inputs.get("a"+str(i),"Z"))
   out[name]=arr
 return out
# Explicitly saved reusable chips: flatten a snapshot of selected circuit to
# stable unique device IDs, substitute boundary input/output buffers.
static func define_chip(s:Dictionary,name:String)->bool:
 if name.is_empty() or name.length()>40 or s.chips.size()>=24 and not s.chips.has(name):return false
 if s.nodes.is_empty():return false
 s.chips[name]={"nodes":s.nodes.duplicate(true),"wires":s.wires.duplicate(true)}
 return true
static func place_chip(s:Dictionary,name:String,pos:Array)->String:
 if not s.chips.has(name):return ""
 var chip:Dictionary=s.chips[name]
 var needed=0
 for n in chip.nodes.values():needed+=8 if n.type in ["INPUT8","OUTPUT8"] else 1
 if s.nodes.size()+needed>MAX_NODES or s.wires.size()+chip.wires.size()>MAX_WIRES:return ""
 var group="chip"+str(s.next_id);s.next_id+=1
 var aliases={};var con={}
 for id in chip.nodes:
  var n:Dictionary=chip.nodes[id];var t:String=n.type;var base=group+"_"+id
  var label=String(n.params.get("name",id))
  if t in ["INPUT8","OUTPUT8"]:
   for bit_id in 8:
    var dst=base+"_"+str(bit_id)
    add(s,"BUFFER",pos,{},dst)
    if t=="INPUT8":con[id+".q"+str(bit_id)]=dst+".q";aliases[label+str(bit_id)]=dst+".a"
    else:con[id+".a"+str(bit_id)]=dst+".a";aliases[label+str(bit_id)]=dst+".q"
   continue
  var kind="BUFFER" if t in ["INPUT","OUTPUT"] else t
  add(s,kind,pos,n.params,base)
  if t=="INPUT":aliases[label]=base+".a"
  if t=="OUTPUT":aliases[label]=base+".q"
  if t=="OUTPUT":con[id+".a"]=base+".a"
  else:
   for p in spec(t).inputs:con[id+"."+p]=base+"."+p
   for p in spec(t).outputs:con[id+"."+p]=base+"."+p
 for w in chip.wires:
  if con.has(w[0]) and con.has(w[1]):connect_pin(s,con[w[0]],con[w[1]])
 s.instances[group]={"chip":name,"pos":pos,"ports":aliases}
 return group
static func delete_node(s:Dictionary,id:String)->bool:
 var removed=[]
 if s.instances.has(id):
  for key in s.nodes:
   if key.begins_with(id+"_"):removed.append(key)
  s.instances.erase(id)
 elif s.nodes.has(id):removed=[id]
 else:return false
 for key in removed:s.nodes.erase(key)
 s.wires=s.wires.filter(func(w):return split_pin(w[0])[0] not in removed and split_pin(w[1])[0] not in removed)
 for p in s.events.keys():
  if split_pin(p)[0] in removed:s.events.erase(p)
 s.probes=s.probes.filter(func(p):return split_pin(p)[0] not in removed)
 return true
static func validate(s:Dictionary)->bool:
 if s.get("schema")!=1 or s.get("game")!="digital_electronics" or not s.get("nodes") is Dictionary or not s.get("wires") is Array or s.nodes.size()>MAX_NODES or s.wires.size()>MAX_WIRES:return false
 if not s.get("time") is int or int(s.time)<0 or not s.get("trace") is Array or s.trace.size()>TRACE_LIMIT:return false
 if not s.get("events") is Dictionary or s.events.size()>MAX_WIRES or not s.get("chips") is Dictionary or not s.get("instances") is Dictionary or not s.get("saves") is Dictionary or not s.get("probes") is Array or s.probes.size()>12:return false
 if not s.get("next_id") is int or s.next_id<1 or s.chips.size()>24 or s.saves.size()>12:return false
 var pin_specs={};var by_type={}
 for id in s.nodes:
  var n=s.nodes[id]
  if not n is Dictionary or n.get("type") not in TYPES or not n.get("outputs") is Dictionary or not n.get("params") is Dictionary or not n.get("memo") is Dictionary:return false
  if not n.get("pos") is Array or n.pos.size()!=2 or not n.get("delay") is int or n.delay<1 or n.delay>20 or not n.get("inputs") is Dictionary:return false
  if not by_type.has(n.type):by_type[n.type]=spec(n.type)
  pin_specs[id]=by_type[n.type]
  if n.outputs.size()!=pin_specs[id].outputs.size():return false
  for coord in n.pos:
   if not (coord is float or coord is int) or not is_finite(float(coord)) or float(coord)<0. or float(coord)>1.:return false
  for pin in n.outputs:
   if pin not in pin_specs[id].outputs or n.outputs[pin] not in ["0","1","X","Z"]:return false
 for p in s.events:
  var ev=s.events[p]
  if not p is String or not ev is Dictionary or not ev.get("at") is int or int(ev.at)<int(s.time) or ev.get("value") not in ["0","1","X","Z"]:return false
  var a=split_pin(p)
  if a.size()!=2 or not pin_specs.has(a[0]) or a[1] not in pin_specs[a[0]].outputs:return false
 for w in s.wires:
  if not w is Array or w.size()!=2 or not w[0] is String or not w[1] is String:return false
  var a=split_pin(w[0]);var b=split_pin(w[1])
  if a.size()!=2 or b.size()!=2 or not pin_specs.has(a[0]) or not pin_specs.has(b[0]) or a[1] not in pin_specs[a[0]].outputs or b[1] not in pin_specs[b[0]].inputs:return false
 return true

## This fixture is a real one-cycle datapath. Every bit is a wire. No instruction interpreter.
static func cpu()->Dictionary:
 var s=fresh();s.variant="cpu_lab"
 add(s,"CLOCK",[.06,.08],{"half_period":24},"clock")
 add(s,"POWER",[.06,.18],{"value":0,"name":"GND"},"ground")
 add(s,"PC",[.23,.08],{},"pc")
 add(s,"ROM",[.43,.08],{"memory":{"0":19,"1":36,"2":117,"3":144,"4":101,"5":240}},"rom")
 add(s,"CPU_DECODE",[.64,.08],{},"decode")
 add(s,"ALU8",[.64,.44],{},"alu")
 add(s,"REGISTER8",[.42,.77],{},"acc")
 add(s,"REGISTER8",[.16,.77],{},"breg")
 add(s,"RAM",[.82,.77],{},"ram")
 add(s,"OUTPUT8",[.42,.91],{"name":"ACC"},"acc_probe")
 add(s,"OUTPUT8",[.82,.91],{"name":"RAM"},"ram_probe")
 add(s,"LED",[.91,.12],{},"halt_led")
 connect_pin(s,"clock.q","pc.clk");connect_pin(s,"ground.q","pc.reset");connect_pin(s,"decode.pc_en","pc.enable")
 bus(s,"pc","q","rom","a",8);bus(s,"rom","q","decode","i",8)
 for reg in ["acc","breg"]:
  connect_pin(s,"clock.q",reg+".clk");connect_pin(s,"ground.q",reg+".reset")
 connect_pin(s,"decode.acc_we","acc.enable");connect_pin(s,"decode.b_we","breg.enable")
 connect_pin(s,"clock.q","ram.clk");connect_pin(s,"decode.mem_we","ram.we")
 connect_pin(s,"decode.halt","halt_led.a")
 bus(s,"decode","imm","ram","a",8);bus(s,"acc","q","ram","d",8)
 bus(s,"decode","imm","breg","d",8);bus(s,"acc","q","alu","a",8)
 bus(s,"decode","op","alu","op",3);bus(s,"acc","q","acc_probe","a",8);bus(s,"ram","q","ram_probe","a",8)
 for i in 8:
  var k=str(i);var op_mux="opmux"+k;var imm_mux="imux"+k;var mem_mux="mmux"+k
  add(s,"MUX",[.12+.10*i,.29],{},op_mux);add(s,"MUX",[.12+.10*i,.56],{},imm_mux);add(s,"MUX",[.12+.10*i,.65],{},mem_mux)
  connect_pin(s,"decode.imm"+k,op_mux+".a");connect_pin(s,"breg.q"+k,op_mux+".b");connect_pin(s,"decode.use_b",op_mux+".sel");connect_pin(s,op_mux+".q","alu.b"+k)
  connect_pin(s,"alu.q"+k,imm_mux+".a");connect_pin(s,"decode.imm"+k,imm_mux+".b");connect_pin(s,"decode.load_imm",imm_mux+".sel")
  connect_pin(s,imm_mux+".q",mem_mux+".a");connect_pin(s,"ram.q"+k,mem_mux+".b");connect_pin(s,"decode.load_mem",mem_mux+".sel");connect_pin(s,mem_mux+".q","acc.d"+k)
 s.probes=["clock.q","pc.q0","pc.q1","decode.acc_we","decode.mem_we","decode.halt","acc.q0","acc.q1"]
 return s

static func lab(index:int)->Dictionary:
 if index>=5:return cpu()
 var s=fresh();s.lesson=index
 if index==0:
  add(s,"INPUT",[.20,.25],{"name":"A"},"a");add(s,"LED",[.65,.25],{},"lamp");connect_pin(s,"a.q","lamp.a")
 elif index==1:
  add(s,"INPUT",[.10,.20],{"name":"A"},"a");add(s,"INPUT",[.10,.60],{"name":"B"},"b");add(s,"AND",[.48,.20],{},"and");add(s,"XOR",[.48,.60],{},"xor")
  add(s,"LED",[.83,.20],{},"carry");add(s,"LED",[.83,.60],{},"sum")
  for id in ["and","xor"]:connect_pin(s,"a.q",id+".a");connect_pin(s,"b.q",id+".b")
  connect_pin(s,"and.q","carry.a");connect_pin(s,"xor.q","sum.a")
 elif index==2:
  add(s,"CLOCK",[.12,.25],{"half_period":4},"clk");add(s,"POWER",[.12,.65],{"value":1},"one");add(s,"POWER",[.12,.83],{"value":0},"zero");add(s,"T_FF",[.52,.40],{},"ff");add(s,"LED",[.8,.4],{},"lamp")
  connect_pin(s,"clk.q","ff.clk");connect_pin(s,"one.q","ff.t");connect_pin(s,"zero.q","ff.reset");connect_pin(s,"ff.q","lamp.a");s.probes=["clk.q","ff.q"]
 elif index==3:
  add(s,"INPUT8",[.10,.25],{"name":"A","value":15},"a");add(s,"INPUT8",[.10,.65],{"name":"B","value":3},"b");add(s,"POWER",[.10,.87],{"value":0},"zero");add(s,"ALU8",[.50,.50],{},"alu");add(s,"OUTPUT8",[.85,.5],{"name":"SUM"},"out")
  bus(s,"a","q","alu","a",8);bus(s,"b","q","alu","b",8);bus(s,"alu","q","out","a",8)
  for k in 3:connect_pin(s,"zero.q","alu.op"+str(k))
 else:
  add(s,"CLOCK",[.15,.20],{"half_period":9},"clk");add(s,"INPUT8",[.15,.5],{"value":3},"data");add(s,"INPUT",[.15,.8],{"value":1},"we");add(s,"POWER",[.4,.8],{"value":0},"zero");add(s,"REGISTER8",[.55,.5],{},"reg");add(s,"OUTPUT8",[.85,.5],{"name":"REG"},"out")
  connect_pin(s,"clk.q","reg.clk");connect_pin(s,"we.q","reg.enable");connect_pin(s,"zero.q","reg.reset");bus(s,"data","q","reg","d",8);bus(s,"reg","q","out","a",8)
 return s
