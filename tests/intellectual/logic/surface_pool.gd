extends SceneTree
const P=preload("res://scripts/intellectual/logic/provider.gd")
const S=preload("res://scripts/intellectual/logic/surface.gd")
var world:Node3D
var cam:Camera3D
var surface:Node3D
var checks=0
var bad=[]
func ck(b:bool,m:String)->void:
	checks+=1
	if not b:bad.append(m)
func mount(id:String,v:String,seed:int)->Dictionary:
	if is_instance_valid(surface):world.remove_child(surface);surface.queue_free()
	var s=P.new_game(id,v,seed)
	surface=S.new();world.add_child(surface);surface.setup(id,v,Vector2(.94,.66),cam)
	surface.show_view(P.view(s,0),false)
	return s
func _initialize()->void:_run.call_deferred()
func _run()->void:
	world=Node3D.new();root.add_child(world)
	cam=Camera3D.new();world.add_child(cam);cam.position=Vector3(0,.84,.075);cam.look_at(Vector3.ZERO);cam.current=true
	var s=mount("lights_out","7x7",6)
	var caps=surface.light_caps.duplicate()
	var made=int(surface.created_parts)
	for j in 40:
		var old=s
		s=P.apply_action(s,{"type":"press","cell":j%49}).state
		surface.show_view(P.view(s,0),true)
		var changed=int(old.board)^int(s.board)
		for i in 49:
			ck(surface.light_caps[i]==caps[i],"Lights physical cap identity")
			ck(surface.light_caps[i].material_override==surface._light_material(((int(s.board)>>i)&1)!=0),"Lights actual material correct")
		ck(surface.created_parts==made,"Lights no node allocations after mount")
	var same=P.view(s,0)
	for i in 40:surface.show_view(same,true)
	ck(surface.created_parts==made,"unchanged view no allocations")
	s=mount("mastermind","code6",23);made=surface.created_parts
	var pegs=surface.mastermind_pegs.duplicate()
	for j in 6:
		s=P.apply_action(s,{"type":"peg","color":j}).state
		surface.show_view(P.view(s,0),true)
		ck(surface.mastermind_pegs[j]==pegs[j] and pegs[j].visible,"Mastermind existing peg reveals")
	s=P.apply_action(s,{"type":"submit"}).state;surface.show_view(P.view(s,0),true)
	ck(surface.created_parts==made and surface.mastermind_feedback.size()==72,"Mastermind no rebuild on submitted row")
	for j in 6:
		ck(surface.mastermind_pegs[j].material_override==surface._mat(surface.COLORS[j],.42),"Mastermind exact placed color")
	s=mount("ricochet","12x12",17);made=surface.created_parts
	var robots=surface.robot_nodes.duplicate();var label_nodes=surface.robot_labels.duplicate()
	var step=minf(surface.extent.x*.91/12.,surface.extent.y*.85/12.)
	for j in 4:
		var box:AABB=robots[j].mesh.get_aabb()
		ck(box.size.x<step*.7 and box.size.z<step*.7 and box.size.y<step*.46,"Robot mesh fits physical cell")
		ck(robots[j].mesh.get_surface_count()==5 and robots[j].material_override==null,"Robot model preserves enamel/rubber/metal/lenses")
	for j in 12:
		if s.status!="playing":break
		var actions=P.legal_actions(s,0)
		if actions.is_empty():break
		s=P.apply_action(s,actions[j%actions.size()]).state
		surface.show_view(P.view(s,0),true)
		await process_frame
	await create_timer(.48).timeout
	for j in 4:
		var pos=surface._rr_pos(P.view(s,0),int(s.robots[j]))
		ck(surface.robot_nodes[j]==robots[j] and surface.robot_labels[j]==label_nodes[j],"Robot identity after rapid retarget")
		ck(robots[j].position.distance_to(surface._pos(pos,robots[j].position.y))<.001,"Robot stops on authoritative cell after tween interruption")
		ck(label_nodes[j].position.distance_to(surface._pos(pos,label_nodes[j].position.y))<.001,"Robot physical number follows body")
	ck(surface.created_parts==made,"Ricochet no mesh allocation on movement")
	s=mount("einstein","hard",3);made=surface.created_parts
	var grids=surface.ei_bg.duplicate();var tiles=surface.ei_tiles.duplicate();var labels=surface.ei_labels.duplicate();var icons=surface.ei_icons.duplicate();var tabs=surface.ei_tabs.duplicate()
	for i in icons.size():ck(not icons[i].visible and not tabs[i].visible,"Unassigned cells empty")
	for i in 5:
		s=P.apply_action(s,{"type":"assign","category":0,"house":i,"value":i}).state
		surface.show_view(P.view(s,0),true)
		ck(surface.ei_tiles[i]==tiles[i] and tiles[i].visible,"Einstein existing tile")
		ck(icons[i].visible and tabs[i].visible and icons[i]==surface.ei_icons[i],"Physical card emblem and tab visible with stable identity")
		ck(icons[i].position.y>tiles[i].position.y+tiles[i].mesh.get_aabb().size.y,"Raised emblem above actual card")
	surface.selected_cell=Vector2i(1,2);surface.clue_page=1;surface.show_view(P.view(s,0),false,true)
	ck(surface.ei_palette_icons[0].mesh==surface._icon_mesh(1),"Palette updates visible category model")
	ck(surface.ei_bg==grids and surface.ei_labels==labels and surface.created_parts==made,"Einstein local selection/page only updates in place")
	s=mount("sprouts","normal",7)
	var first=s.duplicate(true)
	var a=P.ai_action(P.view(s,0),1);s=P.apply_action(s,a).state
	surface.show_view(P.view(s,0),true)
	var edges=surface.sprout_edges.duplicate();made=surface.created_parts
	for i in 20:
		surface.show_view(P.view(first,0),false)
		ck(not edges[0].visible,"Sprouts hides instead of freeing previous ink")
		surface.show_view(P.view(s,0),false)
		ck(edges[0].visible and surface.sprout_edges[0]==edges[0],"Sprouts actual ink reused")
	ck(surface.created_parts==made,"Sprouts cached geometry on repeated view")
	surface.set_focus(false);surface.set_focus(true)
	ck(surface.created_parts==made,"focus switch does not rebuild")
	print("Pool QA ",checks," failures ",bad.size())
	if not bad.is_empty():printerr(bad.slice(0,20))
	quit(0 if bad.is_empty() else 1)

