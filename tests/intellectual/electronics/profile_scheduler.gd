extends SceneTree
const D=preload("res://scripts/intellectual/electronics/digital.gd")
const P=preload("res://scripts/intellectual/electronics/provider.gd")
func _initialize()->void:call_deferred("_test")
func ref(s:Dictionary,count:int)->Dictionary:
 var r=s.duplicate(true)
 for i in count:D._tick(r)
 return r
func same(s:Dictionary,count:int,label:String)->Dictionary:
 var before=ref(s,count);var after=D.advance(s,count)
 assert(before==after,"Divergence: "+label+" tick "+str(s.time))
 return after
func random_net(seed:int)->Dictionary:
 var rng=RandomNumberGenerator.new();rng.seed=seed
 var s=D.fresh()
 for i in 8:D.add(s,"CLOCK" if i%2==0 else "INPUT",[.1,.1],{"half_period":2+rng.randi_range(0,4),"value":i%3,"delay":rng.randi_range(1,8)},"s"+str(i))
 var gates=["NOT","BUFFER","AND","NOR","XOR","TRI","MUX","RS","D_LATCH","D_FF","JK","T_FF","COUNTER8","REGISTER8","SHIFT8","RAM","ROM","ALU8","REGFILE","7SEG","DEMUX","ENCODER","DECODER"]
 for i in 24:D.add(s,gates[i%gates.size()],[.5,.5],{"delay":rng.randi_range(1,20)},"g"+str(i))
 var all_out=[]
 for id in s.nodes:
  for pin in D.spec(s.nodes[id].type).outputs:all_out.append(id+"."+pin)
 for id in s.nodes:
  for pin in D.spec(s.nodes[id].type).inputs:
   for _k in rng.randi_range(0,2):D.connect_pin(s,all_out[rng.randi_range(0,all_out.size()-1)],id+"."+pin)
 for i in 12:s.probes.append(all_out[i])
 return s
func stats(vals:Array)->Dictionary:
 vals.sort();return {"n":vals.size(),"p50_ms":float(vals[ceili(vals.size()*.5)-1])/1000.,"p95_ms":float(vals[ceili(vals.size()*.95)-1])/1000.,"p99_ms":float(vals[ceili(vals.size()*.99)-1])/1000.,"max_ms":float(vals[-1])/1000.}
func bench(s:Dictionary,provider:Script,count:int)->Dictionary:
 var ts=[]
 for i in 110:
  var t=Time.get_ticks_usec()
  var res=provider.apply_action(s,{"type":"step","count":count});assert(res.ok);s=res.state
  if i>=10:ts.append(Time.get_ticks_usec()-t)
 return stats(ts)
func _test()->void:
 var cpu=D.cpu();var orig=cpu.duplicate(true)
 for _i in 8:cpu=same(cpu,64,"CPU")
 assert(cpu.nodes.ram.memo.memory.get("5",-1)==12)
 assert(D.advance(orig,512)==cpu)
 var count=0
 for seed in range(12):
  var circuit=random_net(seed)
  for n in [1,2,17,64,127,11]:
   circuit=same(circuit,n,"seed "+str(seed));count+=1
   circuit.nodes.s1.params.value="X" if n%2 else "Z"
 var ablated=D.cpu();ablated.wires=ablated.wires.filter(func(w):return w!=["decode.mem_we","ram.we"]);ablated=same(ablated,512,"CPU wire ablation")
 assert(ablated.nodes.ram.memo.memory.get("5",-1)!=12)
 print("Deterministic equality: ",count+9," comparisons; CPU 512 ticks, ablated wire, seeded feedback/conflicts/delay/clock/saved state")
 var old_path=OS.get_environment("ELECTRONICS_BASELINE_PROVIDER");var old=load(old_path) if old_path else null
 for label in ["CPU64","dense-feedback64"]:
  var state=D.cpu() if label=="CPU64" else random_net(4)
  if old!=null:print("BEFORE ",label," ",JSON.stringify(bench(state.duplicate(true),old,64)))
  print("AFTER ",label," ",JSON.stringify(bench(state.duplicate(true),P,64)))
 quit()
