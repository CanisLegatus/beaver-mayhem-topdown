extends SceneTree
const P=preload("res://scripts/intellectual/electronics/provider.gd")
const S=preload("res://scripts/intellectual/electronics/surface.gd")
var state:Dictionary
var actions:Array=[]
func _initialize()->void:call_deferred("_test")
func _apply(a:Dictionary)->void:
 actions.append(a)
 var r=P.apply_action(state,a)
 if r.ok:state=r.state
func _pixel(bench:Node3D,uv:Vector2)->Vector2:return bench.camera.unproject_position(bench.to_global(bench._world(uv,.041)))
func _tap(bench:Node3D,uv:Vector2,ms:int=100)->void:
 var px=_pixel(bench,uv)
 assert(bench.pointer_press(px))
 assert(bench.pointer_release(px,ms))
 bench.show_view(P.view(state))
func _test()->void:
 root.size=Vector2i(1280,720)
 var scene=Node3D.new();root.add_child(scene)
 var cam=Camera3D.new();scene.add_child(cam);cam.position=Vector3(0,1.05,.48);cam.look_at(Vector3.ZERO);cam.current=true
 var bench=S.new();scene.add_child(bench);bench.setup("digital_electronics","sandbox",Vector2(.94,.63),cam)
 bench.action_requested.connect(_apply)
 state=P.new_game("digital_electronics","sandbox",1)
 bench.show_view(P.view(state))
 await process_frame
 _tap(bench,Vector2(.849,.105));_tap(bench,Vector2(.23,.36))
 assert(state.nodes.size()==1)
 _tap(bench,Vector2(.849,.105+5*.055));_tap(bench,Vector2(.58,.42))
 assert(state.nodes.size()==2)
 # Direct signal sockets from the actual board model.
 var ids=state.nodes.keys()
 var output=bench.pins[ids[0]+".q"];var input=bench.pins[ids[1]+".a"]
 _tap(bench,bench._uv(output));_tap(bench,bench._uv(input))
 assert(state.wires.size()==1)
 var r=P.apply_action(state,{"type":"input","id":ids[0],"value":1});assert(r.ok)
 state=P.apply_action(r.state,{"type":"step","count":8}).state;bench.show_view(P.view(state))
 assert(state.nodes[ids[1]].inputs.a=="1")
 assert(bench.indicators[ids[1]][0].material_override==bench.surface_mat["1"])
 # The wire mesh and part nodes survive a simulated step.
 var mesh=bench.lines.multimesh;var node_ids=bench.parts.get_children().map(func(n):return n.get_instance_id())
 state=P.apply_action(state,{"type":"step","count":8}).state;bench.show_view(P.view(state))
 assert(bench.lines.multimesh==mesh and node_ids==bench.parts.get_children().map(func(n):return n.get_instance_id()))
 state=P.new_game("digital_electronics","cpu_lab",1)
 state.probes += ["acc.q2","acc.q3","acc.q4","acc.q5"]
 bench.tab="trace";state=P.apply_action(state,{"type":"step","count":64}).state;bench.show_view(P.view(state))
 var traces=bench._trace_batch.multimesh
 assert(traces.instance_count==576 and bench._trace_cache.keys().max()>=528)
 state=P.apply_action(state,{"type":"step","count":64}).state;bench.show_view(P.view(state));assert(bench._trace_batch.multimesh==traces)
 for i in 12:state.saves[str(i)]={}
 bench.tab="files";bench.show_view(P.view(state));_tap(bench,Vector2(.849,.72))
 assert(bench.file_page==1 and bench.panel_hits.any(func(h):return h.action.get("name")=="11"))
 bench.queue_free();await process_frame
 bench=S.new();scene.add_child(bench);bench.setup("turing_machine","binary_increment",Vector2(.94,.63),cam);bench.action_requested.connect(_apply)
 state=P.new_game("turing_machine","binary_increment",2);bench.show_view(P.view(state));await process_frame
 _tap(bench,Vector2(.256,.92));assert(state.steps==1 and state.head==1)
 var tape_id=bench._tape_group.get_instance_id();var head_id=bench._tape_head.get_instance_id()
 _tap(bench,Vector2(.256,.92));assert(bench._tape_group.get_instance_id()==tape_id and bench._tape_head.get_instance_id()==head_id)
 var prior=state.tape.duplicate();_tap(bench,Vector2(.083,.32));assert(prior!=state.tape)
 bench.tab="tape";bench.show_view(P.view(state));_tap(bench,Vector2(.849,.19));assert(state.tape_view_center==state.head+4 and bench.tape_center==state.tape_view_center)
 _tap(bench,Vector2(.849,.255));assert(not state.has("tape_view_center") and bench.tape_center==state.head)
 for i in 24:state.programs[str(i)]={}
 bench.tab="files";bench.show_view(P.view(state));_tap(bench,Vector2(.849,.80));_tap(bench,Vector2(.849,.80))
 assert(bench.file_page==2 and bench.panel_hits.any(func(h):return h.action.get("name")=="23"))
 print("Physical surface: pointer placement, wire sockets, LED signal, tape write and real step controls passed")
 quit()
