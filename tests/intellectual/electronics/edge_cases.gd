extends SceneTree
const D=preload("res://scripts/intellectual/electronics/digital.gd")
const T=preload("res://scripts/intellectual/electronics/turing.gd")
const P=preload("res://scripts/intellectual/electronics/provider.gd")
var checks:=0
func _initialize()->void:call_deferred("_test")
func ck(value:bool,name:String)->void:
 checks+=1
 if not value:printerr("FAIL ",name);quit(1);assert(value,name)
func node(kind:String)->Dictionary:return D.node(kind,"n",[0.,0.])
func evaluate(kind:String,ins:Dictionary)->Dictionary:return D.eval_node(node(kind),ins,0)
func bv(prefix:String,n:int,value:int)->Dictionary:
 var r={};D.write_num(r,prefix,n,value);return r
func update(s:Dictionary,a:Dictionary)->Dictionary:
 var r=P.apply_action(s,a);ck(r.ok,str(a));return r.state
func _test()->void:
 for a in 2:
  for b in 2:
   for op in ["AND","OR","XOR","NAND","NOR","XNOR"]:
    var expected={"AND":a&b,"OR":a|b,"XOR":a^b,"NAND":1-(a&b),"NOR":1-(a|b),"XNOR":1-(a^b)}[op]
    ck(evaluate(op,{"a":str(a),"b":str(b)}).q==str(expected),op)
 ck(evaluate("NOT",{"a":"Z"}).q=="X","floating NOT")
 ck(evaluate("AND",{"a":"X","b":"0"}).q=="0","known controlling AND")
 ck(evaluate("TRI",{"a":"1","enable":"0"}).q=="Z","tri off")
 ck(evaluate("MUX",{"a":"0","b":"1","sel":"1"}).q=="1","mux")
 ck(evaluate("DEMUX",{"a":"1","sel":"0"})=={"q0":"1","q1":"0"},"demux")
 for v in 4:
  var r=bv("a",2,v);r.enable="1";var out=evaluate("DECODER",r)
  for k in 4:ck(out["q"+str(k)]==str(int(k==v)),"decoder")
  var n=bv("a",4,1<<v);var encoded=evaluate("ENCODER",n)
  ck(D.read_num(encoded,"q",2)==v and encoded.valid=="1","encoder")
 ck(evaluate("7SEG",bv("a",4,8)).values().count("1")==7,"seven segments")
 var rs=node("RS")
 ck(D.eval_node(rs,{"s":"1","r":"0"},0).q=="1","RS set")
 ck(D.eval_node(rs,{"s":"0","r":"0"},1).q=="1","RS holds")
 ck(D.eval_node(rs,{"s":"1","r":"1"},2).q=="X","RS conflict")
 var latch=node("D_LATCH");ck(D.eval_node(latch,{"d":"1","enable":"1"},0).q=="1","D latch")
 ck(D.eval_node(latch,{"d":"0","enable":"0"},1).q=="1","latch holds")
 for type in ["D_FF","JK","T_FF"]:
  var n=node(type);var i={"clk":"0","reset":"0","d":"1","j":"1","k":"1","t":"1"}
  ck(D.eval_node(n,i,0).q=="0","FF initial")
  i.clk="1";ck(D.eval_node(n,i,1).q=="1","FF rising")
  i.d="0";ck(D.eval_node(n,i,2).q=="1","FF no second edge")
  i.reset="1";ck(D.eval_node(n,i,3).q=="0","FF reset")
 var sh=node("SHIFT8");var i={"d":"1","dir":"0","enable":"1","clk":"0","reset":"0"}
 D.eval_node(sh,i,0);i.clk="1";ck(D.read_num(D.eval_node(sh,i,1),"q",8)==1,"shift input")
 i.clk="0";D.eval_node(sh,i,2);i.clk="1";ck(D.read_num(D.eval_node(sh,i,3),"q",8)==3,"shift next")
 var f=node("REGFILE");var r=bv("ra",2,3);r.merge(bv("rb",2,1));r.merge(bv("wa",2,3));r.merge(bv("d",8,178));r.clk="0";r.we="1";D.eval_node(f,r,0);r.clk="1";var out=D.eval_node(f,r,1)
 ck(D.read_num(out,"qa",8)==178 and D.read_num(out,"qb",8)==0,"dual read file")
 var al=bv("a",8,255);al.merge(bv("b",8,1));al.merge(bv("op",3,0));var sum=evaluate("ALU8",al);ck(D.read_num(sum,"q",8)==0 and sum.carry=="1" and sum.zero=="1","byte overflow")
 var s=D.fresh();D.add(s,"INPUT",[.1,.1],{"value":1},"hi");D.add(s,"INPUT",[.1,.5],{"value":0},"lo");D.add(s,"PROBE",[.7,.3],{},"p");D.connect_pin(s,"hi.q","p.a");D.connect_pin(s,"lo.q","p.a");s=D.advance(s,5);ck(s.nodes.p.inputs.a=="X","physical conflicting net")
 var delay=D.fresh();D.add(delay,"INPUT",[.1,.1],{"value":1},"a");D.add(delay,"BUFFER",[.4,.4],{"delay":5},"b");D.connect_pin(delay,"a.q","b.a");delay=D.advance(delay,3);ck(delay.nodes.b.outputs.q!="1","propagation not instantaneous");delay=D.advance(delay,8);ck(delay.nodes.b.outputs.q=="1","propagation arrives")
 var feedback=D.fresh();D.add(feedback,"NOT",[.5,.5],{},"n");D.connect_pin(feedback,"n.q","n.a");feedback=D.advance(feedback,12);ck(feedback.nodes.n.outputs.q=="X","feedback unknown, not invented")
 var cpu=P.new_game("digital_electronics","cpu_lab",8);cpu=update(cpu,{"type":"step","count":64});cpu=update(cpu,{"type":"save_circuit","name":"checkpoint"})
 var copy=bytes_to_var(var_to_bytes(cpu));ck(P.validate(copy),"byte save restore")
 cpu=update(cpu,{"type":"clear"});ck(cpu.nodes.is_empty(),"clear")
 cpu=update(cpu,{"type":"load_circuit","name":"checkpoint"});ck(cpu.time==64 and cpu.nodes.has("rom"),"actual circuit reload")
 # Disconnection must affect a CPU result; this is not an hidden interpreter.
 var broken=D.cpu();broken.wires=broken.wires.filter(func(w):return not (w[0]=="decode.mem_we" and w[1]=="ram.we"));broken=D.advance(broken,350);ck(broken.nodes.ram.memo.memory.get("5",-1)!=12,"wire ablation prevents write")
 var tm=P.new_game("turing_machine","binary_increment",9);tm=update(tm,{"type":"break_state","state":"carry"});tm=update(tm,{"type":"run"});tm=update(tm,{"type":"tick","count":64});ck(tm.stopped=="breakpoint" and not tm.running and tm.state=="carry","break stops before rule")
 tm=update(tm,{"type":"step","count":1});ck(tm.steps>5,"manual step through breakpoint")
 tm=update(tm,{"type":"save_program","name":"test"});var saved=bytes_to_var(var_to_bytes(tm));ck(P.validate(saved),"TM restore")
 tm=update(tm,{"type":"demo","name":"erase"});tm=update(tm,{"type":"load_program","name":"test"});ck(tm.states.has("carry") and tm.state=="start","load actual rules")
 var user=P.new_game("turing_machine","sandbox",12);user=update(user,{"type":"alphabet","symbols":["_","a"],"blank":"_"});user=update(user,{"type":"states","states":["start","stop"],"start":"start","halts":["stop"]});user=update(user,{"type":"rule","state":"start","read":"_","next":"stop","write":"a","move":-1});user=update(user,{"type":"head","cell":-900});user=update(user,{"type":"step"});ck(user.tape["-900"]=="a" and user.head==-901,"sparse tape both directions")
 print("Electronics & Turing extended ",checks," checks passed")
 quit()
