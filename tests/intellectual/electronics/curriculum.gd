extends SceneTree
const P=preload("res://scripts/intellectual/electronics/provider.gd")
const D=preload("res://scripts/intellectual/electronics/digital.gd")
const T=preload("res://scripts/intellectual/electronics/turing.gd")
var checks=0
func _initialize()->void:call_deferred("_test")
func ck(x:bool,label:String)->void:
 assert(x,label);checks+=1
func tm(program:Array,alphabet:Array,states:Array,word:String)->Dictionary:
 var s=P.new_game("turing_machine","sandbox",20270101)
 s.alphabet=alphabet;s.states=states;s.halts=[states[-1]]
 for row in program:ck(T.add_rule(s,row[0],row[1],row[2],row[3],row[4]),"book rule")
 for i in word.length():ck(T.write(s,i,word[i]),"book input")
 ck(P.validate(s),"book sandbox")
 return T.advance(s,64)
func text_at(s:Dictionary,start:int,length:int)->String:
 var text=""
 for i in length:text+=str(s.tape.get(str(start+i),s.blank))
 return text
func _test()->void:
 var links=0
 for book in ["digital_electronics","turing_machine"]:
  var data=JSON.parse_string(FileAccess.get_file_as_string("res://assets/books/intellectual/"+book+".json"))
  for c in data.chapters:
   for p in c.pages:
    if p.has("exercise"):
     var e=p.exercise;ck(P.validate(P.new_game(e.game,e.variant,e.seed,e.options)),"printed exercise "+e.title);links+=1
    if p.has("illustration"):ck(FileAccess.file_exists(p.illustration),"diagram file")
 var s=D.cpu();var t0=0
 for row in [[35,1,3,0,0],[83,2,7,0,0],[131,3,7,5,0],[179,4,12,5,0],[227,5,12,5,12],[275,5,12,5,12]]:
  s=D.advance(s,row[0]-t0);t0=row[0]
  ck(s.nodes.pc.memo.value==row[1] and s.nodes.acc.memo.value==row[2] and s.nodes.breg.memo.value==row[3] and s.nodes.ram.memo.memory.get("5",0)==row[4],"printed CPU checkpoint "+str(row))
 s=P.new_game("digital_electronics","cpu_lab",20270101)
 for i in 6:
  var a=P.apply_action(s,{"type":"memory","id":"rom","address":i,"value":[25,52,99,16,131,240][i]});ck(a.ok,"ROM editor");s=a.state
 s=D.advance(s,300);ck(s.nodes.ram.memo.memory.get("3")==5 and s.nodes.acc.memo.value==5 and s.nodes.pc.memo.value==5,"custom ROM program")
 var delay=D.fresh();D.add(delay,"INPUT",[.1,.1],{"value":1},"a");D.add(delay,"BUFFER",[.4,.4],{"delay":5},"b");D.connect_pin(delay,"a.q","b.a")
 for row in [[1,"Z","Z"],[2,"1","Z"],[6,"1","Z"],[7,"1","1"]]:
  delay=D.advance(delay,row[0]-delay.time);ck(delay.nodes.a.outputs.q==row[1] and delay.nodes.b.outputs.q==row[2],"printed delay trace")
 var tri=D.fresh()
 for id in ["a","b","e0","e1"]:D.add(tri,"INPUT",[.1,.1],{"name":id},id)
 D.add(tri,"TRI",[.4,.4],{},"t0");D.add(tri,"TRI",[.4,.6],{},"t1");D.add(tri,"PROBE",[.8,.4],{},"p")
 for w in [["a.q","t0.a"],["b.q","t1.a"],["e0.q","t0.enable"],["e1.q","t1.enable"],["t0.q","p.a"],["t1.q","p.a"]]:ck(D.connect_pin(tri,w[0],w[1]),"tri recipe")
 for row in [[0,0,"Z"],[1,0,"0"],[0,1,"1"],[1,1,"X"]]:
  tri=D.advance(D.set_inputs(tri,{"a":0,"b":1,"e0":row[0],"e1":row[1]}),8);ck(tri.nodes.p.inputs.a==row[2],"conflict truth table")
 var nand=D.fresh();D.add(nand,"INPUT",[.1,.2],{},"a");D.add(nand,"INPUT",[.1,.4],{},"b");D.add(nand,"NAND",[.4,.3],{},"n1");D.add(nand,"NAND",[.7,.3],{},"n2")
 for w in [["a.q","n1.a"],["b.q","n1.b"],["n1.q","n2.a"],["n1.q","n2.b"]]:ck(D.connect_pin(nand,w[0],w[1]),"NAND recipe")
 for a in 2:
  for b in 2:
   nand=D.advance(D.set_inputs(nand,{"a":a,"b":b}),8);ck(nand.nodes.n2.outputs.q==str(a&b),"NAND equivalence")
 var full=D.fresh()
 for id in ["a","b","cin"]:D.add(full,"INPUT",[.1,.1],{},id)
 for row in [["XOR","p"],["AND","g"],["XOR","s"],["AND","h"],["OR","co"]]:D.add(full,row[0],[.5,.5],{},row[1])
 for w in [["a.q","p.a"],["a.q","g.a"],["b.q","p.b"],["b.q","g.b"],["p.q","s.a"],["p.q","h.a"],["cin.q","s.b"],["cin.q","h.b"],["g.q","co.a"],["h.q","co.b"]]:ck(D.connect_pin(full,w[0],w[1]),"full adder wire")
 for a in 2:
  for b in 2:
   for c in 2:
    full=D.advance(D.set_inputs(full,{"a":a,"b":b,"cin":c}),8);ck(full.nodes.s.outputs.q==str((a+b+c)%2) and full.nodes.co.outputs.q==str(int(a+b+c>=2)),"full adder truth table")
 var ram=D.fresh()
 for row in [["INPUT8","addr"],["INPUT8","data"],["INPUT","wr"],["INPUT","clk"],["RAM","ram"],["OUTPUT8","out"]]:D.add(ram,row[0],[.5,.5],{},row[1])
 ck(D.bus(ram,"addr","q","ram","a",8) and D.bus(ram,"data","q","ram","d",8) and D.bus(ram,"ram","q","out","a",8) and D.connect_pin(ram,"wr.q","ram.we") and D.connect_pin(ram,"clk.q","ram.clk"),"RAM printed wires")
 ram=D.advance(D.set_inputs(ram,{"addr":7,"data":173,"wr":1,"clk":0}),6);ram=D.advance(D.set_inputs(ram,{"clk":1}),6);ram=D.advance(D.set_inputs(ram,{"addr":8,"wr":0}),6);ck(D.read_num(ram.nodes.out.inputs,"a",8)==0,"RAM neighbor")
 ram=D.advance(D.set_inputs(ram,{"addr":7}),6);ck(D.read_num(ram.nodes.out.inputs,"a",8)==173,"RAM read")
 var inv=tm([["start","0","start","1",1],["start","1","start","0",1],["start","_","halt","_",0]],["_","0","1"],["start","halt"],"10110")
 ck(inv.state=="halt" and text_at(inv,0,5)=="01001" and inv.steps==6,"manual inversion")
 var parity=tm([["start","0","start","0",1],["start","1","odd","1",1],["odd","0","odd","0",1],["odd","1","start","1",1],["start","_","halt","0",0],["odd","_","halt","1",0]],["_","0","1"],["start","odd","halt"],"10110")
 ck(parity.state=="halt" and text_at(parity,0,6)=="101101" and parity.steps==6,"parity")
 var back=tm([["start","0","start","1",1],["start","1","start","1",1],["start","_","back","_",-1],["back","1","back","1",-1],["back","_","halt","_",1]],["_","0","1"],["start","back","halt"],"0101")
 ck(back.state=="halt" and text_at(back,0,4)=="1111" and back.head==0 and back.steps==10,"two-pass return")
 var rules=[["start","_","halt","_",0],["start","X","start","X",1],["start","0","seek","X",1],["seek","0","seek","0",1],["seek","Y","seek","Y",1],["seek","1","back","Y",-1],["back","_","start","_",1],["start","Y","tail","Y",1],["tail","Y","tail","Y",1],["tail","_","halt","_",0]]
 for sym in ["0","1","X","Y"]:rules.append(["back",sym,"back",sym,-1])
 for sample in ["0011","000111","001","011","00111",""]:
  var tt=tm(rules,["_","0","1","X","Y"],["start","seek","back","tail","halt"],sample)
  var good=sample in ["0011","000111",""];ck(tt.state=="halt" if good else tt.stopped=="missing_rule","language recognition "+sample)
 var un=T.demo("unary_add")
 for row in [[3,3,"start","111+11"],[4,4,"tail","111111"],[6,6,"tail","111111"],[7,5,"erase","111111"],[8,5,"halt","11111_"]]:
  un=T.advance(un,row[0]-un.steps);ck(un.head==row[1] and un.state==row[2] and text_at(un,0,6)==row[3],"unary printed trace")
 var bi=T.demo("binary_increment")
 for row in [[5,3,"carry","0111"],[6,2,"carry","0110"],[7,1,"carry","0100"],[8,0,"carry","0000"],[9,0,"halt","1000"]]:
  bi=T.advance(bi,row[0]-bi.steps);ck(bi.head==row[1] and bi.state==row[2] and text_at(bi,0,4)==row[3],"binary printed trace")
 print("Curriculum: ",checks," checks; ",links," exercise links; printed CPU, ALU wiring, RAM, tape traces, and manual algorithms verified")
 quit()
