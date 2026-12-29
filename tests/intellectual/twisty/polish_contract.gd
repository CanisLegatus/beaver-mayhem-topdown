extends SceneTree
const P=preload("res://scripts/intellectual/twisty/provider.gd")
const G=preload("res://scripts/intellectual/twisty/geometry.gd")
const Surface=preload("res://scripts/intellectual/twisty/surface.gd")
const Work=preload("res://scripts/intellectual/shared/work.gd")
var checks:=0
var bad:=0
func ck(ok:bool,msg:String):
	checks+=1
	if not ok:bad+=1;printerr(msg)
static func digest(p:Script)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	for info in p.games():
		for v in info.variants:
			for seed in 12:
				var s=p.new_game(info.id,v.id,seed)
				h.update(JSON.stringify(s).to_utf8_buffer())
				for i in 8:
					if s.status!="playing":break
					var a=p.legal_actions(s)[i%p.legal_actions(s).size()]
					var r=p.apply_action(s,a)
					h.update(JSON.stringify(r).to_utf8_buffer())
					s=r.state
	return h.finish().hex_encode()
func _initialize():call_deferred("_start")
func _start():
	var digest_value:=digest(P)
	print("state contract digest ",digest_value)
	ck(digest_value=="9ca9041027a5d87d06a760f85ded9cf35e0839c7fd21ed50c52552c1bda8aca6","old/new deterministic rule contract")
	var mesh:=G.cubie([2,2,2],3,false)
	ck(mesh.get_surface_count()==1 and mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()>300,"raised rounded sticker geometry, one surface")
	ck(G.plastic().roughness_texture!=null,"real PBR roughness texture")
	var wedge:=G.wedge(2,true,-PI*5./12.)
	ck(wedge.get_aabb().end.y>.348,"raised real Square-1 insert")
	var root3d:=Node3D.new();root.add_child(root3d)
	var cam:=Camera3D.new();root3d.add_child(cam);cam.position=Vector3(0,.8,.9);cam.look_at(Vector3(0,.16,0));cam.current=true
	var surf:=Surface.new();root3d.add_child(surf);surf.setup("rubik","3x3",Vector2(.6,.5),cam)
	var s=P.new_game("rubik","3x3",12)
	for i in 5:s=P.apply_action(s,P.legal_actions(s)[i]).state
	surf.show_view(P.view(s));surf.set_session_metrics(17.2,5,{"best_seconds":52.4})
	await process_frame
	ck("00:17.2" in surf._status.text and "005" in surf._status.text and "B 00:52.4" in surf._status.text,"physical timer reflects actual host metrics")
	var p:=cam.unproject_position(surf._status_plate.global_position)
	surf.pointer_press(p);surf.pointer_release(p,100)
	ck(surf._history_page==1 and "H2/2" in surf._status.text,"physical history page via ray hit")
	ck(s.moves==5,"history tap not a puzzle move")
	var lab:=Surface.new();root3d.add_child(lab);lab.setup("hypercube4","3x3x3x3",Vector2(.78,.56),cam)
	var hs=P.new_game("hypercube4","3x3x3x3",8);var hv=P.view(hs)
	lab.show_view(hv)
	var initial_count:=lab.holder.get_node("Instrument").get_child_count()
	for j in 6:
		lab.projected=j%2==0;lab.show_view(hv)
		await process_frame
	ck(lab.holder.get_node("Instrument").get_child_count()==initial_count,"stable 4D physical instrument reuse, no repeated mesh nodes")
	var creates:Array[int]=[];var applies:Array[int]=[]
	for i in 35:
		var t:=Time.get_ticks_usec()
		var result:=Work.create(P,"rubik","7x7",i,{"scramble_length":50})
		var create_us:=Time.get_ticks_usec()-t
		if not result.ok:ck(false,"benchmark create failed");break
		var a=P.legal_actions(result.state)[i%42];t=Time.get_ticks_usec()
		var r:=Work.apply(P,result.state,a,0)
		var apply_us:=Time.get_ticks_usec()-t
		if not r.ok:ck(false,"benchmark apply failed");break
		if i>=5:creates.append(create_us);applies.append(apply_us)
	creates.sort();applies.sort()
	if creates.size()==30:print("Rubik7 Work P50/P95 create/apply us ",[creates[15],creates[28],applies[15],applies[28]])
	root3d.queue_free();await process_frame
	print("polish: ",checks-bad,"/",checks)
	quit(1 if bad else 0)
