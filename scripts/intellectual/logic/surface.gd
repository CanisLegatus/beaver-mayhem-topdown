extends Node3D
const Craft=preload("res://scripts/intellectual/logic/craft.gd")
signal action_requested(action:Dictionary)
signal commands_requested(actions:Array)
const COLORS=["#bb4138","#e8b742","#4185ab","#568447","#a86ca3","#f3e5ce","#c68140","#393b43"]
var game:=""
var variant:=""
var extent:=Vector2(.85,.60)
var camera:Camera3D
var observation:Dictionary={}
var base:Node3D
var pieces:Node3D
var ink_preview:MeshInstance3D
var targets:Array=[]
var press_at:=Vector2.ZERO
var last_at:=Vector2.ZERO
var pressed:=false
var points:Array=[]
var selected:=-1
var selected_cell:=Vector2i(-1,-1)
var clue_page:=0
var sound:AudioStreamPlayer3D
var meshes:Dictionary={}
var materials:Dictionary={}
var board_height:=.018
var held_cap:MeshInstance3D
var held_cap_y:=0.0
func setup(id:String,mode:String,dimensions:Vector2,cam:Camera3D)->void:
	game=id;variant=mode;extent=dimensions;camera=cam
	base=Node3D.new();base.name="CraftedInstrument";add_child(base)
	pieces=Node3D.new();pieces.name="WorkingParts";add_child(pieces)
	sound=AudioStreamPlayer3D.new();sound.bus=&"SFX" if AudioServer.get_bus_index("SFX")>=0 else &"Master";sound.unit_size=.6;add_child(sound)
	_build_base()
func _mat(c:String,rough:=.65,metal:=0.,tex:="")->Material:
	var key="%s:%s:%s:%s"%[c,rough,metal,tex]
	if not materials.has(key):materials[key]=Craft.material(Color(c),rough,metal,tex)
	return materials[key]
func _pos(p:Vector2,y:float=0.)->Vector3:return Vector3((p.x-.5)*extent.x,y,(p.y-.5)*extent.y)
func _mesh(parent:Node3D,m:Mesh,pos:Vector3,mat:Material)->MeshInstance3D:
	var node=MeshInstance3D.new();node.mesh=m;node.position=pos;node.material_override=mat;parent.add_child(node)
	return node
func _plate(parent:Node3D,p:Vector2,sz:Vector2,h:float,col:String,y:=0.,bevel:=.003,tex:="")->MeshInstance3D:
	var w=sz.x*extent.x;var d=sz.y*extent.y
	var key="p:%0.5f:%0.5f:%0.5f:%0.5f"%[w,d,h,bevel]
	if not meshes.has(key):meshes[key]=Craft.tray(w,d,h,bevel)
	return _mesh(parent,meshes[key],_pos(p,y),_mat(col,.78,0.,tex))
func _peg(parent:Node3D,p:Vector2,r:float,h:float,col:String,y:=0.,metal:=0.)->MeshInstance3D:
	var key="peg:%0.5f:%0.5f"%[r,h]
	if not meshes.has(key):meshes[key]=Craft.lathe([[0,0],[r*.78,0],[r,.12*h],[r,.36*h],[r*.68,.48*h],[r*.68,.83*h],[r*.92,.94*h],[r*.72,h],[0,h]],20)
	return _mesh(parent,meshes[key],_pos(p,y),_mat(col,.42,metal))
func _tag(parent:Node3D,text:String,p:Vector2,meters:float,col:="#302921",height:=.001)->Label3D:
	var l=Label3D.new();l.text=text;l.font_size=64;l.pixel_size=meters/64.;l.outline_size=0;l.modulate=Color(col);l.shaded=true
	l.rotation_degrees.x=-90.;l.position=_pos(p,height);l.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(l);return l
func _line(parent:Node3D,p:Array,c:String,width:=.0015,y:=.021)->void:
	var path=[]
	for q in p:path.append(_pos(Vector2(float(q[0]),float(q[1]))))
	if path.size()<2:return
	_mesh(parent,Craft.ink(path,width,y),Vector3.ZERO,_mat(c,.94))
func _target(p:Vector2,sz:Vector2,a:Dictionary,part:Node3D=null)->void:targets.append({"rect":Rect2(p-sz*.5,sz),"action":a,"part":part})
func _button(p:Vector2,sz:Vector2,text:String,a:Dictionary)->void:
	_plate(pieces,p,sz,.007,"#675741",board_height,.002)
	_tag(pieces,text,p,minf(extent.y*.041,.016),"#f3e2be",board_height+.0075)
	_target(p,sz,a)
func _build_base()->void:
	var wood="res://assets/intellectual/logic/wood.webp"
	if game=="sprouts" or game=="einstein":
		_plate(base,Vector2(.5,.5),Vector2(.985,.985),.012,"#e8d2ac",0.,.004,wood)
		_plate(base,Vector2(.5,.5),Vector2(.954,.937),.003,"#e2d6b3",.012,.003)
		board_height=.0153
	else:
		var color="#cdb797" if game=="mastermind" else "#333c3d" if game=="lights_out" else "#665742"
		_plate(base,Vector2(.5,.5),Vector2(.99,.99),.02,color,0.,.005,wood if game!="lights_out" else "")
		_plate(base,Vector2(.5,.5),Vector2(.96,.95),.003,"#eedbbe" if game=="mastermind" else "#273332" if game=="lights_out" else "#b8a685",.020,.003,wood if game=="mastermind" else "")
		board_height=.0233
		for x in [.034,.966]:
			for z in [.036,.964]:
				_peg(base,Vector2(x,z),.004,.003,"#b7a074",board_height,.75)
				_line(base,[[x-.005,z],[x+.005,z]],"#574b36",.00065,board_height+.0031)
func _clear_parts()->void:
	for child in pieces.get_children():pieces.remove_child(child);child.queue_free()
	targets.clear()
	ink_preview=null
func show_view(v:Dictionary,animate:=false)->void:
	var old=observation
	observation=v.duplicate(true);_clear_parts()
	match game:
		"mastermind":_mastermind()
		"lights_out":_lights()
		"sprouts":_sprouts()
		"ricochet":_ricochet()
		"einstein":_einstein()
	commands_requested.emit(v.get("actions",[]).filter(func(a):return a.get("type","") in ["submit"]))
	if animate and not old.is_empty() and int(v.get("moves",0))!=int(old.get("moves",0)):
		if game=="ricochet" and old.has("robots"):
			for node in pieces.get_children():
				if not node.has_meta("robot"):continue
				var j=int(node.get_meta("robot"));var before=int(old.robots[j]);var after=int(v.robots[j])
				if before==after:continue
				var n=int(v.n);var step=minf(extent.x*.91/n,extent.y*.85/n)
				var target:Vector3=node.position
				node.position+=Vector3((before%n-after%n)*step,0,(floori(before/float(n))-floori(after/float(n)))*step)
				create_tween().tween_property(node,"position",target,clampf(node.position.distance_to(target)/1.8,.12,.43)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_play_sound()
func _play_sound()->void:
	var file="res://assets/audio/jobs/guard/card_slap_1.ogg"
	if game=="lights_out":file="res://assets/audio/jobs/guard/foley/button_1.ogg"
	elif game in ["mastermind","ricochet"]:file="res://assets/audio/jobs/guard/foley/drawer_contact.ogg"
	if ResourceLoader.exists(file):
		sound.stream=load(file);sound.volume_db=-15.;sound.play()
func _label(text:String,p:Vector2,scale:=.034,col:="#392f24")->void:_tag(pieces,text,p,minf(extent.y*scale,.024),col,board_height+.001)
func _mastermind()->void:
	var n=int(observation.n);var limit=int(observation.limit);var k=int(observation.colors)
	var hist:Array=observation.history
	var top=.12;var step=.68/float(limit)
	var r=minf(extent.x*.037,extent.y*step*.32)
	_label("MASTER MIND  •  "+str(n)+" × "+str(k),Vector2(.5,.055),.042,"#f7e1b5")
	for row in limit:
		var y=top+step*(row+.5)
		_label(str(row+1),Vector2(.10,y),.026,"#e8cda3")
		for j in n:
			var p=Vector2(.22+float(j)*.48/float(maxi(1,n-1)),y)
			_peg(pieces,p,r*1.07,.0025,"#33271d",board_height)
			_peg(pieces,p,r*.80,.0015,"#624a35",board_height+.0025)
			var color=-1
			if row<hist.size():color=int(hist[row].code[j])
			elif row==hist.size() and j<observation.draft.size():color=int(observation.draft[j])
			if color>=0:_peg(pieces,p,r*.87,.009,COLORS[color],board_height+.004)
		for j in n:
			var p=Vector2(.79+float(j%3)*.035,y+(.016 if j>=3 else -.016))
			var c="#5b402c"
			if row<hist.size():
				if j<int(hist[row].exact):c="#1c1c1b"
				elif j<int(hist[row].exact)+int(hist[row].color):c="#f3e6cf"
			_peg(pieces,p,r*.32,.005,c,board_height)
	# Secret is hidden behind a real bevelled lid: the renderer never gets
	# concealed code values. A revealed result uses physical colored pegs.
	_plate(pieces,Vector2(.50,.825),Vector2(.57,.050),.008,"#42352a",board_height)
	for x in [.255,.745]:_plate(pieces,Vector2(x,.804),Vector2(.032,.016),.009,"#ac8651",board_height,.0008)
	if observation.secret.is_empty():_tag(pieces,"КОД ЗАКРЫТ",Vector2(.50,.825),.012,"#d1b995",board_height+.0085)
	else:
		for j in n:_peg(pieces,Vector2(.28+j*.44/maxi(n-1,1),.825),r*.75,.009,COLORS[int(observation.secret[j])],board_height+.008)
	for j in k:
		var p=Vector2(.12+.59*j/float(maxi(1,k-1)),.915)
		_peg(pieces,p,r*1.15,.016,COLORS[j],board_height)
		_target(p,Vector2(.075,.115),{"type":"peg","color":j})
	_button(Vector2(.82,.91),Vector2(.09,.10),"←",{"type":"back"})
	_button(Vector2(.925,.91),Vector2(.10,.10),"OK",{"type":"submit"})
func _lights()->void:
	var n=int(observation.n)
	var step=minf(extent.x*.83/n,extent.y*.75/n)
	var sx=step/extent.x;var sy=step/extent.y
	_label("LIGHTS OUT",Vector2(.5,.068),.042,"#c0c6a4")
	_plate(pieces,Vector2(.135,.28),Vector2(.17,.13),.002,"#2b3633",board_height,.001)
	_tag(pieces,"BM • 05",Vector2(.135,.258),.014,"#c5c6a8",board_height+.0025)
	_tag(pieces,"LOGIC UNIT",Vector2(.135,.306),.009,"#b7bda0",board_height+.0025)
	_peg(pieces,Vector2(.865,.265),.008,.004,"#79ae57",board_height)
	_label("СЕТЬ",Vector2(.865,.308),.022,"#c0c6a4")
	_label("GF(2)",Vector2(.865,.48),.032,"#b7bda0")
	for i in n*n:
		var p=Vector2(.5+((i%n)-(n-1)*.5)*sx,.48+(floori(i/float(n))-(n-1)*.5)*sy)
		_plate(pieces,p,Vector2(sx*.94,sy*.94),.005,"#424b49",board_height,.002)
		var lit=bool(observation.lit[i])
		var cap=_plate(pieces,p,Vector2(sx*.82,sy*.82),.009,"#e8c548" if lit else "#27302a",board_height+.005,.004)
		if lit:
			var mat=cap.material_override.duplicate() as StandardMaterial3D;mat.emission_enabled=true;mat.emission=Color("#e5b92b");mat.emission_energy_multiplier=.45;cap.material_override=mat
		_target(p,Vector2(sx,sy),{"type":"press","cell":i},cap)
	_label("ХОДЫ %03d   ·   МИНИМУМ %02d"%[int(observation.moves),int(observation.optimal)],Vector2(.5,.93),.034,"#c1d4b8")
func _sprouts()->void:
	_label("РОСТКИ   •   НЕ ПЕРЕСЕКАЙ ЛИНИИ",Vector2(.5,.052),.028)
	_line(pieces,[[.085,.11],[.085,.91]],"#b97c75",.00065,board_height+.0008)
	_label("Ход "+str(observation.get("moves",0)),Vector2(.11,.955),.024,"#53624c")
	for i in 12:_line(pieces,[[.045,.09+i*.07],[.955,.09+i*.07]],"#b8b8a0",.00048,board_height+.0001)
	for e in observation.edges:
		_line(pieces,e.points,"#343c39",.0022,board_height+.001)
	for i in observation.spots.size():
		var p=Vector2(float(observation.spots[i][0]),float(observation.spots[i][1]))
		_peg(pieces,p,.0042,.0025,"#26352e",board_height)
		_label(str(3-int(observation.degree[i])),p+Vector2(.015,-.020),.025,"#48634e")
func _ricochet()->void:
	var n=int(observation.n);var step=minf(extent.x*.91/n,extent.y*.85/n)
	var sx=step/extent.x;var sy=step/extent.y
	_label("РИКОШЕТ   •   "+str(observation.moves)+" / "+str(observation.optimal),Vector2(.5,.045),.032)
	for i in n*n:
		var p=Vector2(.5+((i%n)-(n-1)*.5)*sx,.51+(floori(i/float(n))-(n-1)*.5)*sy)
		_plate(pieces,p,Vector2(sx*.985,sy*.985),.0025,"#d4ba91" if (i%n+floori(i/float(n)))%2==0 else "#bc9a73",board_height,.0008)
		if i==int(observation.target):
			_peg(pieces,p,step*.31,.003,COLORS[int(observation.target_robot)],board_height+.0025)
			_peg(pieces,p,step*.18,.002,"#eee2bb",board_height+.0055)
		var w=int(observation.walls[i])
		for d in 4:
			if ((w>>d)&1)==0:continue
			if d==0 and i>=n:continue
			if d==3 and i%n>0:continue
			var q=p+Vector2([0.,sx*.5,0.,-sx*.5][d],[-sy*.5,0.,sy*.5,0.][d])
			_plate(pieces,q,Vector2(sx if d%2==0 else sx*.09,sy*.09 if d%2==0 else sy),.016,"#554736",board_height+.003,.0016)
		for j in 4:
			if int(observation.robots[j])==i:
				var robot=_peg(pieces,p,step*.28,step*.46,COLORS[j],board_height+.003);robot.set_meta("robot",j)
				_tag(pieces,str(j+1),p,minf(step*.21,.014),"#372d24",board_height+.003+step*.46+.001)
		_target(p,Vector2(sx,sy),{"type":"robot_cell","cell":i})
func _einstein()->void:
	var n=int(observation.n);var k=int(observation.categories)
	var left=.06;var width=.60;var top=.16;var dx=width/(n+1);var dy=.58/k
	_label("ЗАГАДКА ЭЙНШТЕЙНА",Vector2(.34,.055),.043)
	for h in n:_label(str(h+1),Vector2(left+dx*(h+1.5),top-.052),.030)
	for c in k:
		_label(String(observation.category_titles[c]),Vector2(left+dx*.5,top+dy*(c+.5)),.025)
		for h in n:
			var p=Vector2(left+dx*(h+1.5),top+dy*(c+.5))
			var active=selected_cell==Vector2i(c,h)
			_plate(pieces,p,Vector2(dx*.95,dy*.92),.0014,"#ccb36f" if active else "#e2d5b3",board_height)
			var value=int(observation.grid[c][h])
			if value>=0:
				_plate(pieces,p,Vector2(dx*.87,dy*.77),.004,COLORS[value],board_height+.0015,.002)
				_tag(pieces,String(observation.values[c][value]),p,.013,"#f9edcf" if value!=1 else "#3d2e23",board_height+.006)
			else:
				var dots=""
				for a in n:
					if ((int(observation.notes[c][h])>>a)&1)!=0:dots+=str(a+1)+" "
				_tag(pieces,dots.strip_edges(),p,.014,"#52432b",board_height+.0025)
			_target(p,Vector2(dx,dy),{"type":"select","category":c,"house":h})
	var category=selected_cell.x if selected_cell.x>=0 else 0
	for i in n:
		var p=Vector2(left+width*(i+.5)/n,.83)
		_plate(pieces,p,Vector2(width*.88/n,.08),.004,COLORS[i],board_height,.002)
		_tag(pieces,String(observation.values[category][i]),p,.013,"#f9edcf" if i!=1 else "#3d2e23",board_height+.0045)
		_target(p,Vector2(width/n,.10),{"type":"value","value":i})
	_button(Vector2(.17,.94),Vector2(.22,.075),"СТЕРЕТЬ",{"type":"erase"})
	_button(Vector2(.47,.94),Vector2(.31,.075),"ПРОВЕРИТЬ",{"type":"submit"})
	_plate(pieces,Vector2(.817,.48),Vector2(.325,.88),.003,"#f3e8cd",board_height,.002)
	var clues:Array=observation.clues
	var per=3
	clue_page=clampi(clue_page,0,maxi(0,ceili(clues.size()/float(per))-1))
	_tag(pieces,"УЛИКИ  "+str(clue_page+1)+"/"+str(ceili(clues.size()/float(per))),Vector2(.817,.097),.014,"#4c3a29",board_height+.0035)
	for j in per:
		var i=clue_page*per+j
		if i>=clues.size():break
		var text=String(clues[i].text)
		var line="";var lines=""
		for word in text.split(" "):
			if line.length()+word.length()>17:lines+=line+"\n";line=""
			line+=(" " if not line.is_empty() else "")+word
		lines+=line
		_tag(pieces,str(i+1)+". "+lines,Vector2(.817,.21+j*.22),.015,"#342c20",board_height+.0035)
	_button(Vector2(.74,.91),Vector2(.11,.075),"←",{"type":"clue","delta":-1})
	_button(Vector2(.895,.91),Vector2(.11,.075),"→",{"type":"clue","delta":1})
func _point(px:Vector2)->Vector2:
	if not is_instance_valid(camera):return Vector2(-1,-1)
	var origin=to_local(camera.project_ray_origin(px))
	var direction=global_transform.basis.inverse()*camera.project_ray_normal(px)
	if absf(direction.y)<.00001:return Vector2(-1,-1)
	var t=(board_height-origin.y)/direction.y
	if t<0:return Vector2(-1,-1)
	var v=origin+direction*t
	return Vector2(v.x/extent.x+.5,v.z/extent.y+.5)
func _in(p:Vector2)->bool:return Rect2(0,0,1,1).has_point(p)
func _closest(p:Vector2)->int:
	var i=-1;var dist=.044
	for j in observation.get("spots",[]).size():
		var q=observation.spots[j];var d=p.distance_to(Vector2(q[0],q[1]))
		if d<dist:i=j;dist=d
	return i
func pointer_press(px:Vector2)->bool:
	var p=_point(px)
	if not _in(p) or observation.get("status","")!="playing" or int(observation.get("turn",0))!=0:return false
	pressed=true;press_at=p;last_at=p;points=[]
	if game=="ricochet":selected=-1
	if game=="lights_out":
		for item in targets:
			if item.rect.has_point(p) and is_instance_valid(item.part):
				held_cap=item.part;held_cap_y=held_cap.position.y
				create_tween().tween_property(held_cap,"position:y",held_cap_y-.003,.055)
				break
	if game=="sprouts":
		selected=_closest(p)
		if selected>=0:points.append(observation.spots[selected].duplicate())
	return true
func pointer_drag(px:Vector2,_delta:Vector2)->bool:
	if not pressed:return false
	var p=_point(px)
	if not _in(p):return true
	last_at=p
	if game=="sprouts" and selected>=0 and points.size()<270:
		var q=points.back()
		if p.distance_to(Vector2(q[0],q[1]))>.012:
			points.append([p.x,p.y])
			if is_instance_valid(ink_preview):ink_preview.queue_free()
			var curve=[]
			for x in points:curve.append(_pos(Vector2(x[0],x[1])))
			ink_preview=_mesh(pieces,Craft.ink(curve,.0022,board_height+.002),Vector3.ZERO,_mat("#596a58"))
	return true
func pointer_release(px:Vector2,duration_ms:int)->bool:
	if not pressed:return false
	pressed=false
	if is_instance_valid(held_cap):
		create_tween().tween_property(held_cap,"position:y",held_cap_y,.06)
		held_cap=null
	var p=_point(px)
	if game=="sprouts" and is_instance_valid(ink_preview):ink_preview.queue_free();ink_preview=null
	if not _in(p):points=[];selected=-1;return true
	if game=="sprouts":
		var finish=_closest(p)
		if selected>=0 and finish>=0:
			points.append(observation.spots[finish].duplicate())
			if points.size()>=2:action_requested.emit({"type":"curve","a":selected,"b":finish,"points":points.duplicate(true)})
		selected=-1;points=[]
		return true
	if game=="ricochet":
		var delta=(p-press_at)*extent
		for t in targets:
			if not t.rect.has_point(press_at):continue
			var robot=observation.robots.find(int(t.action.cell))
			if robot>=0:selected=robot
		if selected>=0 and delta.length()>.015:
			var dir=1 if delta.x>0 else 3
			if absf(delta.y)>absf(delta.x):dir=2 if delta.y>0 else 0
			action_requested.emit({"type":"slide","robot":selected,"direction":dir})
		return true
	for t in targets:
		if not t.rect.has_point(p):continue
		var a:Dictionary=t.action.duplicate(true)
		if game=="einstein":
			match a.type:
				"select":selected_cell=Vector2i(a.category,a.house);show_view(observation);return true
				"clue":clue_page+=int(a.delta);show_view(observation);return true
				"value":
					if selected_cell.x<0:return true
					a={"type":"note" if duration_ms>=400 else "assign","category":selected_cell.x,"house":selected_cell.y,"value":a.value}
				"erase":
					if selected_cell.x<0:return true
					a={"type":"assign","category":selected_cell.x,"house":selected_cell.y,"value":-1}
		_play_sound();action_requested.emit(a);break
	return true

