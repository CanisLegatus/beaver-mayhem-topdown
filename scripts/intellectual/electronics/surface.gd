extends Node3D
## Physical bench: chamfered components, brass sockets, wired nets and paper tape.
## Clicks/touches always become checked provider actions; this presentation
## neither owns the simulation clock nor calculates a CPU result.
signal action_requested(action:Dictionary)
const D=preload("res://scripts/intellectual/electronics/digital.gd")
const P=preload("res://scripts/intellectual/electronics/provider.gd")
var game=""
var variant=""
var extent:=Vector2(.94,.63)
var camera:Camera3D
var observation:Dictionary={}
var base:Node3D
var parts:Node3D
var controls:Node3D
var lines:MultiMeshInstance3D
var _wire_segments:Dictionary={}
var _wire_signal_cache:Dictionary={}
var _wire_signal_pins:Dictionary={}
var _trace_cache:Dictionary={}
var _wire_unit:ArrayMesh
var _trace_batch:MultiMeshInstance3D
var _trace_stamp:int=-1
var _pin_readouts:Dictionary={}
var _history_labels:Array=[]
var _state_caption:Label3D
var _tape_group:Node3D
var _tape_digits:Array=[]
var _tape_indices:Array=[]
var _tape_breaks:Array=[]
var _tape_head:Node3D
var _tape_readouts:Array=[]
var _last_cells:Array=[]
var _last_tape_caption:Array=[]
var hits:Array=[]
var panel_hits:Array=[]
var pins:Dictionary={}
var indicators:Dictionary={}
var _indicator_signals:Dictionary={}
var labels:Dictionary={}
var node_roots:Dictionary={}
var surface_mat:Dictionary={}
var _mesh_cache:Dictionary={}
var _tape_motion:Tween
var _shown_center=0
var _had_tape=false
var links_page=0
var selected=""
var source_pin=""
var pending_kind=""
var tab="parts"
var palette_page=0
var pin_page=0
var file_page=0
var pressed={}
var start:=Vector2.ZERO
var dragged=false
var topology=""
var last_panel=""
var last_wire=""
var edit:Dictionary={}
var draft_rule:Dictionary={}
var tape_center=0
var tape_follow=true
var turing_tab="table"
var tm_page=0
var sound:AudioStreamPlayer3D
var _recorded_switches:Array[AudioStream]=[]
var _last_sound_ms:=0
var _sound_index:=0
var wire_bus=false
var _return_tab=""
func setup(id:String,var_id:String,dim:Vector2,cam:Camera3D)->void:
 game=id;variant=var_id;extent=Vector2(maxf(.35,dim.x),maxf(.25,dim.y));camera=cam
 base=Node3D.new();add_child(base);parts=Node3D.new();add_child(parts);controls=Node3D.new();add_child(controls)
 _materials();_chassis()
 lines=MultiMeshInstance3D.new();lines.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parts.add_child(lines)
 sound=AudioStreamPlayer3D.new();sound.unit_size=.4;sound.max_distance=2.;add_child(sound)
 for path in ["res://assets/audio/jobs/guard/foley/button_1.ogg","res://assets/audio/jobs/guard/foley/button_2.ogg"]:
  if ResourceLoader.exists(path):_recorded_switches.append(load(path))
 sound.volume_db=-18.
func _materials()->void:
 var colors={"wood":"4d3927","rim":"65513c","pcb":"204b42","silk":"d4cfab","chip":"222a2b","brass":"b58b45","socket":"463e2b","key":"21353c","active":"79582f","paper":"d4c393","ink":"26383c","panel":"172829","0":"6c7d7a","1":"339951","X":"b36a2d","Z":"62558a","red":"b64e42","grid":"36564a","wire0":"385365","wire1":"419657","wireX":"b86c32","wireZ":"72608e","rail":"9b9583","steel":"535c58","belt":"ac916a"}
 for k in colors:
  var m=StandardMaterial3D.new();m.albedo_color=Color("#"+colors[k]);m.roughness=.82
  if k=="brass" or k=="rail" or k=="steel":m.metallic=.52;m.roughness=.48
  if k in ["1","X","Z"]:m.emission_enabled=true;m.emission=Color("#"+colors[k]);m.emission_energy_multiplier=.20
  if k=="pcb" or k=="wood":
   var path="res://assets/intellectual/electronics/"+("substrate.svg" if k=="pcb" else "walnut.svg")
   if ResourceLoader.exists(path):m.albedo_color=Color.WHITE;m.albedo_texture=load(path);m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
  surface_mat[k]=m
func _shape(w:float,h:float,d:float,r:float)->ArrayMesh:
 # Machined corner rounds and true beveled shell (not engine primitives).
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(-1);var rings=[]
 var chamfer=minf(minf(w,d)*.05,h*.25)
 for layer in [Vector2(0.,chamfer),Vector2(chamfer,0.),Vector2(h-chamfer,0.),Vector2(h,chamfer)]:
  var poly=[]
  for k in 4:
   var sx=1. if k in [0,1] else -1.;var sz=1. if k in [1,2] else -1.
   var hub=Vector2(sx*(w*.5-r),sz*(d*.5-r))
   for j in 4:
    var angle=(-90.+k*90.+30.*j)*PI/180.
    var p=hub+Vector2(cos(angle),sin(angle))*(r-layer.y)
    poly.append(Vector3(p.x,layer.x,p.y))
  rings.append(poly)
 for i in 16:
  var j=(i+1)%16
  for k in 3:
   var quad=[rings[k][i],rings[k+1][i],rings[k+1][j],rings[k][j]]
   for idx in [0,1,2,0,2,3]:
    var pt:Vector3=quad[idx];st.set_uv(Vector2(pt.x/w+.5,pt.z/d+.5));st.add_vertex(pt)
  for p in [Vector3(0,h,0),rings[3][i],rings[3][j],Vector3.ZERO,rings[0][j],rings[0][i]]:
   st.set_uv(Vector2(p.x/w+.5,p.z/d+.5));st.add_vertex(p)
 st.generate_normals();return st.commit()
func _body(parent:Node3D,at:Vector3,w:float,h:float,d:float,mat:String)->MeshInstance3D:
 var key=Vector3(snappedf(w,.00001),snappedf(h,.00001),snappedf(d,.00001))
 if not _mesh_cache.has(key):_mesh_cache[key]=_shape(w,h,d,minf(w,d)*.09)
 var m=MeshInstance3D.new();m.mesh=_mesh_cache[key];m.material_override=surface_mat[mat];m.position=at;parent.add_child(m);return m
func _label(parent:Node3D,at:Vector3,txt:String,width:float,ink:Color=Color("#e2d3ac"),height:float=-1.)->Label3D:
 # Actual font metrics constrain both dimensions of engraved keycaps.
 var l=Label3D.new();l.text=txt;l.position=at;l.rotation.x=-PI*.5;l.font_size=48
 var font=ThemeDB.fallback_font
 var measured=font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,48)
 var allowed=extent.y*.023 if height<=0. else height
 l.pixel_size=maxf(.000035,minf(width/maxf(10.,measured.x),allowed/maxf(1.,font.get_height(48))))
 l.modulate=ink;l.outline_size=0;l.no_depth_test=false;l.double_sided=false;parent.add_child(l);return l
func _world(uv:Vector2,height:float=.022)->Vector3:return Vector3((uv.x-.5)*extent.x,height,(uv.y-.5)*extent.y)
func _uv(p:Vector3)->Vector2:return Vector2(p.x/extent.x+.5,p.z/extent.y+.5)
func _rect(cx:float,cy:float,w:float,h:float)->Rect2:return Rect2(cx-w*.5,cy-h*.5,w,h)
func _chassis()->void:
 _body(base,Vector3(0,-.02,0),extent.x,.028,extent.y,"wood")
 _body(base,Vector3(0,.008,0),extent.x*.973,.010,extent.y*.956,"rim")
 _body(base,_world(Vector2(.364,.43),.018),extent.x*.695,.009,extent.y*.795,"pcb" if game=="digital_electronics" else "steel")
 _body(base,_world(Vector2(.846,.49),.018),extent.x*.245,.009,extent.y*.90,"panel")
 for uv in [Vector2(.058,.058),Vector2(.942,.058),Vector2(.058,.942),Vector2(.942,.942)]:
  _body(base,_world(uv,.03),extent.x*.019,.004,extent.y*.027,"brass")
  _body(base,_world(uv,.0341),extent.x*.012,.0007,extent.y*.003,"socket")
  _body(base,_world(uv,.0341),extent.x*.002,.0008,extent.y*.017,"socket")
 _label(base,_world(Vector2(.36,.035),.031),"BEAVER LAB  /  "+("DIGITAL LOGIC" if game=="digital_electronics" else "TURING / TAPE COMPUTER"),extent.x*.61,Color("#e2d3ac"),extent.y*.032)
 # Printed grid coordinates on the circuit substrate.
 if game=="digital_electronics":
  for i in range(1,10):
   _body(base,_world(Vector2(.03+i*.066,.43),.0275),extent.x*.0012,.0007,extent.y*.75,"grid")
  for i in range(1,9):
   _body(base,_world(Vector2(.37,.055+i*.092),.0275),extent.x*.68,.0007,extent.y*.0015,"grid")
func _clear(node:Node3D)->void:
 for c in node.get_children():node.remove_child(c);c.queue_free()
func _button(parent:Node3D,rect:Rect2,title:String,action:Dictionary,active:bool=false)->Label3D:
 var center=rect.get_center()
 _body(parent,_world(center,.0285),extent.x*rect.size.x*.97,.0055,extent.y*rect.size.y*.96,"socket")
 _body(parent,_world(center,.033),extent.x*rect.size.x*.91,.010,extent.y*rect.size.y*.84,"active" if active else "key")
 var label=_label(parent,_world(center,.0445),title,extent.x*rect.size.x*.82,Color("#f0dfb8"),extent.y*rect.size.y*.61)
 panel_hits.append({"rect":rect,"action":action})
 return label
func _lathe(parent:Node3D,at:Vector3,profile:Array,mat:String,axis:Vector3=Vector3.UP)->MeshInstance3D:
 # Authored radial geometry for the mechanical tape feed reels and guide shafts.
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(-1)
 for i in range(profile.size()-1):
  var a:Vector2=profile[i];var b:Vector2=profile[i+1]
  for k in 24:
   var u=TAU*float(k)/24.;var v=TAU*float(k+1)/24.
   var p0=Vector3(cos(u)*a.x,a.y,sin(u)*a.x);var p1=Vector3(cos(u)*b.x,b.y,sin(u)*b.x)
   var p2=Vector3(cos(v)*b.x,b.y,sin(v)*b.x);var p3=Vector3(cos(v)*a.x,a.y,sin(v)*a.x)
   for pt in [p0,p1,p2,p0,p2,p3]:st.add_vertex(pt)
 st.generate_normals()
 var model=MeshInstance3D.new();model.mesh=st.commit();model.material_override=surface_mat[mat];model.position=at
 if axis!=Vector3.UP:model.basis=Basis(Quaternion(Vector3.UP,axis))
 parent.add_child(model);return model
func _spool(parent:Node3D,uv:Vector2)->void:
 var r=extent.y*.049;var y=.03
 var profile=[Vector2(0,0),Vector2(r*.90,0),Vector2(r,.002),Vector2(r,.004),Vector2(r*.38,.005),Vector2(r*.38,.021),Vector2(r,.022),Vector2(r,.025),Vector2(r*.88,.028),Vector2(0,.028)]
 _lathe(parent,_world(uv,y),profile,"rail")
 var paper=[Vector2(r*.40,.006),Vector2(r*.75,.0065),Vector2(r*.75,.020),Vector2(r*.40,.0205),Vector2(r*.40,.006)]
 _lathe(parent,_world(uv,y),paper,"belt")
 var hub=[Vector2(0,0),Vector2(r*.24,0),Vector2(r*.29,.003),Vector2(r*.29,.007),Vector2(0,.008)]
 _lathe(parent,_world(uv,y+.028),hub,"brass")
func _text(parent:Node3D,uv:Vector2,title:String,width:float=.21)->Label3D:return _label(parent,_world(uv,.029),title,extent.x*width)
func show_view(v:Dictionary,animate:bool=false)->void:
 # The worker result is immutable to presentation; avoid duplicating a potentially
 # large tape, trace and collection of saved circuits on the render thread.
 var prior_steps:=int(observation.get("steps",-1))
 observation=v
 if game=="turing_machine" and animate and bool(v.get("running",false)) and int(v.get("steps",0))!=prior_steps and Time.get_ticks_msec()-_last_sound_ms>=120:_play_switch()
 if base==null:return
 if game=="digital_electronics":
  var key=str(v.get("topology_key",""))
  if key.is_empty():
   var shape=[]
   for id in v.get("nodes",{}):
    var n:Dictionary=v.nodes[id];shape.append([id,n.type,n.pos,n.params.get("name","")])
   key=str(hash([shape,v.wires,v.instances]))
  if key!=topology:
   topology=key;_render_parts();_build_wire_batch();last_panel=""
  _refresh_indicators();_update_wire_colors()
 else:
  if not is_instance_valid(_tape_group):_build_tape()
  _update_tape()
 var panel_key=str(hash([tab,palette_page,pin_page,links_page,selected,source_pin,pending_kind,wire_bus,edit,turing_tab,tm_page,draft_rule,v.get("running"),v.get("frequency"),v.get("chips",{}).keys(),v.get("saves",{}).keys(),v.get("programs",{}).keys(),file_page]))
 if game=="digital_electronics":
  if tab=="trace":panel_key+=str(hash(v.get("probes",[])))
  elif tab=="param":
   var n:Dictionary=v.get("nodes",{}).get(selected,{})
   panel_key+=str(hash([n.get("params",{}),n.get("delay"),n.get("memo",{}).get("memory",{})]))
 else:panel_key+=str(hash([v.get("rules"),v.get("alphabet"),v.get("states"),v.get("break_states"),v.get("break_cells")]))
 if panel_key!=last_panel:last_panel=panel_key;_render_panel()
 _update_dynamic_panel()
func _board_position(pos:Array)->Vector2:return Vector2(.045+float(pos[0])*.65,.075+float(pos[1])*.70)
func _board_normal(p:Vector2)->Array:return [clampf((p.x-.045)/.65,0.,1.),clampf((p.y-.075)/.70,0.,1.)]
func _inside_board(p:Vector2)->bool:return Rect2(.032,.065,.675,.735).has_point(p)
func _signal(p:String)->String:
 var arr=p.rsplit(".",true,1)
 if arr.size()!=2:return "Z"
 var n:Dictionary=observation.get("nodes",{}).get(arr[0],{})
 return str(n.get("outputs",{}).get(arr[1],n.get("inputs",{}).get(arr[1],"Z")))
func _render_parts()->void:
 _clear(parts);pins.clear();node_roots.clear();indicators.clear();_indicator_signals.clear();labels.clear();hits.clear()
 lines=MultiMeshInstance3D.new();lines.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parts.add_child(lines)
 var internal={}
 for group in observation.instances:
  for id in observation.nodes:
   if id.begins_with(group+"_"):internal[id]=group
 for id in observation.nodes:
  if internal.has(id):continue
  var n:Dictionary=observation.nodes[id];_part(id,n.type,_board_position(n.pos),D.spec(n.type),n.params)
 for group in observation.instances:
  var entry:Dictionary=observation.instances[group];var ins=[];var outs=[]
  for p in entry.ports:
   if D.pin_ok(observation,entry.ports[p],true):outs.append(p)
   else:ins.append(p)
  _part(group,"CHIP",_board_position(entry.pos),{"inputs":ins,"outputs":outs},{"name":entry.chip})
  for p in entry.ports:pins[entry.ports[p]]=pins.get(group+"."+p,_world(_board_position(entry.pos),.06))
func _part(id:String,kind:String,at:Vector2,spec:Dictionary,params:Dictionary)->void:
 var holder=Node3D.new();parts.add_child(holder);holder.position=_world(at,.029);node_roots[id]=holder
 var w=.062;var h=.054
 if kind in ["INPUT8","OUTPUT8","REGISTER8","COUNTER8","PC","ALU8","RAM","ROM","CPU_DECODE","REGFILE","MATRIX8"]:w=.090;h=.080
 if observation.variant=="cpu_lab" and kind=="MUX":w=.045;h=.038
 var body=_body(holder,Vector3.ZERO,extent.x*w,.013,extent.y*h,"chip")
 var name=str(params.get("name",kind))
 if observation.variant=="cpu_lab":
  name=id.to_upper().replace("OPMUX","OP").replace("IMUX","IM").replace("MMUX","MM").replace("_PROBE"," OUT")
 labels[id]=_label(holder,Vector3(0,.014,-extent.y*h*.13),name,extent.x*w*.78,Color("#d9d1ab"),extent.y*h*.36)
 hits.append({"rect":_rect(at.x,at.y,w+.009,h+.009),"node":id})
 for side in [0,1]:
  var side_pins:Array=spec.inputs if side==0 else spec.outputs
  for k in side_pins.size():
   var dx=(-1. if side==0 else 1.)*extent.x*w*.58
   var dz=extent.y*h*(float(k+1)/float(side_pins.size()+1)-.5)
   var m=_body(holder,Vector3(dx,.003,dz),extent.x*.014,.003,maxf(.0008,extent.y*h/(side_pins.size()+1)*.68),"brass")
   var pin=id+"."+str(side_pins[k]);pins[pin]=holder.position+m.position+Vector3(0,.004,0)
   if side_pins.size()<=4:hits.append({"rect":_rect(at.x+dx/extent.x,at.y+dz/extent.y,.019,maxf(.01,h/(side_pins.size()+1))),"pin":pin,"output":side==1})
 if kind in ["INPUT","POWER","BUTTON","CLOCK","LED","PROBE","OUTPUT"]:
  var light=_body(holder,Vector3(0,.016,extent.y*h*.29),extent.x*.018,.005,extent.y*.012,"0")
  indicators[id]=[light]
  if kind in ["INPUT","POWER","BUTTON"]:hits.append({"rect":_rect(at.x,at.y+h*.29,w*.42,h*.37),"switch":id})
 elif kind=="7SEG":
  var segments=[]
  var positions=[Vector2(0,-.3),Vector2(.20,-.16),Vector2(.20,.16),Vector2(0,.30),Vector2(-.20,.16),Vector2(-.20,-.16),Vector2.ZERO]
  for k in 7:
   var p:Vector2=positions[k]
   var horizontal=k in [0,3,6]
   var seg=_body(holder,Vector3(extent.x*w*p.x,.015,extent.y*h*p.y),extent.x*w*(.30 if horizontal else .06),.0025,extent.y*h*(.06 if horizontal else .26),"0");segments.append(seg)
  indicators[id]=segments
 elif kind=="MATRIX8":
  var dots=[]
  for row in 8:
   for col in 8:dots.append(_body(holder,Vector3((col-3.5)*extent.x*w*.09,.015,(row-3.5)*extent.y*h*.09),extent.x*w*.065,.002,extent.y*h*.065,"0"))
  indicators[id]=dots
 elif kind in ["INPUT8","OUTPUT8","REGISTER8","PC","COUNTER8","SHIFT8","ROM","RAM","ALU8"]:
  var lamps=[]
  for k in 8:lamps.append(_body(holder,Vector3((k-3.5)*extent.x*w*.095,.015,extent.y*h*.27),extent.x*w*.065,.0025,extent.y*h*.10,"0"))
  indicators[id]=lamps
func _refresh_indicators()->void:
 for id in indicators:
  if not observation.nodes.has(id):continue
  var n:Dictionary=observation.nodes[id];var lamps:Array=indicators[id]
  var signature:Array=[n.inputs,n.outputs]
  if _indicator_signals.get(id,[])==signature:continue
  _indicator_signals[id]=signature
  for k in lamps.size():
   var sig="Z"
   if n.type=="MATRIX8":sig=D.gate("AND",n.inputs.get("row"+str(k/8),"Z"),n.inputs.get("col"+str(k%8),"Z"))
   elif n.type=="7SEG":sig=n.outputs.get("seg"+str(k),"Z")
   elif lamps.size()==8:sig=n.inputs.get("a"+str(k),"Z") if n.type=="OUTPUT8" else n.outputs.get("q"+str(k),"Z")
   else:sig=n.outputs.get("q",n.inputs.get("a","Z"))
   var material:Material=surface_mat.get(sig,surface_mat["Z"])
   if lamps[k].material_override!=material:lamps[k].material_override=material
func _tube(st:SurfaceTool,a:Vector3,b:Vector3,r:float)->void:
 var direction=(b-a).normalized()
 if a.distance_to(b)<.00001:return
 var u=direction.cross(Vector3.UP).normalized()
 if u.length()<.1:u=Vector3.RIGHT
 var v=direction.cross(u).normalized()
 for k in 5:
  var alpha=TAU*k/5.;var beta=TAU*(k+1)/5.
  var off1=(u*cos(alpha)+v*sin(alpha))*r;var off2=(u*cos(beta)+v*sin(beta))*r
  for p in [a+off1,b+off1,b+off2,a+off1,b+off2,a+off2]:st.add_vertex(p)
func _batch_material(wire:bool)->StandardMaterial3D:
 var m=StandardMaterial3D.new();m.albedo_color=Color.WHITE;m.roughness=.82;m.vertex_color_use_as_albedo=true
 return m
func _build_wire_batch()->void:
 _wire_segments.clear();_wire_signal_cache.clear();_wire_signal_pins.clear()
 if _wire_unit==null:
  var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);_tube(st,Vector3.ZERO,Vector3(0,0,1),.00115);st.generate_normals();_wire_unit=st.commit()
 var transforms:Array=[]
 var count=0
 for w in observation.wires:
  if not pins.has(w[0]) or not pins.has(w[1]):continue
  var a:Vector3=pins[w[0]];var b:Vector3=pins[w[1]]
  if a.distance_to(b)<.002:continue
  var mid=Vector3((a.x+b.x)*.5,maxf(a.y,b.y)+.009+(count%5)*.0004,(a.z+b.z)*.5)
  var ridge=Vector3(mid.x,mid.y,a.z)
  if not _wire_segments.has(w[0]):
   _wire_segments[w[0]]=[];_wire_signal_pins[w[0]]=w[0].rsplit(".",true,1)
  for pair in [[a,ridge],[ridge,mid],[mid,b]]:
   var d:Vector3=pair[1]-pair[0];var length:float=d.length()
   if length<.00001:continue
   var z=d/length;var x=z.cross(Vector3.UP).normalized()
   if x.length()<.1:x=Vector3.RIGHT
   var y=z.cross(x).normalized()
   _wire_segments[w[0]].append(transforms.size())
   transforms.append(Transform3D(Basis(x,y,z*length),pair[0]))
  count+=1
 var mesh=MultiMesh.new();mesh.transform_format=MultiMesh.TRANSFORM_3D;mesh.use_colors=true;mesh.mesh=_wire_unit;mesh.instance_count=transforms.size()
 for k in transforms.size():mesh.set_instance_transform(k,transforms[k])
 lines.multimesh=mesh;lines.material_override=_batch_material(true)
 _update_wire_colors()
func _update_wire_colors()->void:
 if lines.multimesh==null:return
 var mesh=lines.multimesh
 for source in _wire_segments:
  var addr=_wire_signal_pins[source];var n:Dictionary=observation.nodes[addr[0]]
  var signal_value:String=n.outputs.get(addr[1],"Z")
  if _wire_signal_cache.get(source,"")==signal_value:continue
  _wire_signal_cache[source]=signal_value
  var shade:Color=surface_mat["wire"+signal_value].albedo_color
  for index in _wire_segments[source]:mesh.set_instance_color(index,shade)
func _build_tape()->void:
 _clear(parts);hits.clear();_tape_digits.clear();_tape_indices.clear();_tape_breaks.clear();_tape_readouts.clear();_last_cells.clear();_last_tape_caption.clear()
 _tape_group=Node3D.new();parts.add_child(_tape_group)
 for i in 7:
  var x=.083+float(i)*.090
  _body(_tape_group,_world(Vector2(x,.32),.040),extent.x*.086,.008,extent.y*.22,"paper")
  _tape_digits.append(_label(_tape_group,_world(Vector2(x,.32),.049),"_",extent.x*.052,Color("#26383c"),extent.y*.09))
  _tape_indices.append(_label(_tape_group,_world(Vector2(x,.445),.037),"0",extent.x*.074))
  var marker=_body(_tape_group,_world(Vector2(x,.21),.05),extent.x*.027,.006,extent.y*.014,"red");marker.hide();_tape_breaks.append(marker)
  hits.append({"rect":_rect(x,.32,.086,.22),"cell":0})
 _tape_head=Node3D.new();parts.add_child(_tape_head)
 _body(_tape_head,_world(Vector2(.5,.17),.043),extent.x*.075,.023,extent.y*.045,"brass")
 _body(_tape_head,_world(Vector2(.5,.224),.053),extent.x*.015,.025,extent.y*.088,"brass")
 _text(_tape_head,Vector2(.5,.11),"ГОЛОВКА",.1)
 _spool(parts,Vector2(.065,.139));_spool(parts,Vector2(.640,.139))
 for rail_z in [.202,.437]:
  _body(parts,_world(Vector2(.352,rail_z),.033),extent.x*.65,.005,extent.y*.012,"rail")
 for roller_x in [.037,.665]:
  _body(parts,_world(Vector2(roller_x,.322),.033),extent.x*.013,.014,extent.y*.24,"brass")
 _body(parts,_world(Vector2(.35,.60),.033),extent.x*.59,.010,extent.y*.155,"panel")
 for i in 3:
  var heights=[.035,.031,.027];var widths=[.54,.53,.44]
  _tape_readouts.append(_label(parts,_world(Vector2(.35,.55+i*.05),.044),"",extent.x*widths[i],Color("#baf2ae"),extent.y*heights[i]))
func _refit_label(label:Label3D,caption:String,width:float,height:float)->void:
 if label.text==caption:return
 label.text=caption
 var font=ThemeDB.fallback_font;var measured=font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size)
 label.pixel_size=maxf(.000035,minf(width/maxf(10.,measured.x),height/maxf(1.,font.get_height(label.font_size))))
func _update_tape()->void:
 tape_follow=not observation.has("tape_view_center")
 tape_center=int(observation.get("tape_view_center",observation.head))
 var motion=tape_center-_shown_center
 if _had_tape and motion!=0:
  if is_instance_valid(_tape_motion):_tape_motion.kill()
  if abs(motion)==1:
   _tape_group.position.x=clampf(_tape_group.position.x+motion*extent.x*.09,-extent.x*.09,extent.x*.09)
   _tape_motion=create_tween();_tape_motion.tween_property(_tape_group,"position:x",0.,.17).set_trans(Tween.TRANS_SINE)
  else:_tape_group.position.x=0.
 _shown_center=tape_center;_had_tape=true
 var start_cell=tape_center-3
 for i in 7:
  var cell=start_cell+i;var value=str(observation.tape.get(str(cell),observation.blank));var stopped=cell in observation.break_cells
  if hits[i].cell!=cell:hits[i].cell=cell
  _refit_label(_tape_digits[i],value,extent.x*.052,extent.y*.09)
  _refit_label(_tape_indices[i],str(cell),extent.x*.074,extent.y*.023)
  if _tape_breaks[i].visible!=stopped:_tape_breaks[i].visible=stopped
 var head_i=int(observation.head)-start_cell;var shown=head_i>=0 and head_i<7
 if _tape_head.visible!=shown:_tape_head.visible=shown
 if shown:_tape_head.position.x=_world(Vector2(.083+float(head_i)*.09,.17)).x
 var caption=["q = "+str(observation.state)+"   ·   "+str(observation.stopped),"СЧИТАНО: "+str(observation.read)+"    ШАГ: "+str(observation.steps),"Лента ∞    голова "+str(observation.head)]
 var widths=[.54,.53,.44];var hs=[.035,.031,.027]
 for i in 3:_refit_label(_tape_readouts[i],caption[i],extent.x*widths[i],extent.y*hs[i])
func _row(y:float,label:String,action:Dictionary,active:bool=false)->Label3D:
 return _button(controls,_rect(.849,y,.226,.050),label,action,active)
func _section(y:float,txt:String)->Label3D:return _text(controls,Vector2(.849,y),txt,.21)
func _tabs()->void:
 var names=["parts","pins","param","trace","files","course"] if game=="digital_electronics" else ["table","tape","states","files","course","history"]
 var captions=["Детали","Выводы","Настр.","Сигнал","Файл","Курс"] if game=="digital_electronics" else ["Табл.","Лента","Сост.","Файл","Курс","Ист."]
 for i in names.size():
  _button(controls,_rect(.075+float(i)*.108,.82,.102,.049),captions[i],{"ui":"tab","value":names[i]},tab==names[i])
 _button(controls,_rect(.093,.92,.16,.075),"ПАУЗА" if observation.running else "ПУСК",{"type":"pause" if observation.running else "run"},observation.running)
 _button(controls,_rect(.256,.92,.15,.075),"ШАГ",{"type":"step","count":1})
 _button(controls,_rect(.414,.92,.145,.075),"СКОР. "+str(observation.frequency),{"ui":"freq"})
 _button(controls,_rect(.575,.92,.145,.075),"× 16",{"type":"step","count":16})
func _render_panel()->void:
 _clear(controls);panel_hits.clear();_trace_batch=null;_trace_stamp=-1;_trace_cache.clear();_pin_readouts.clear();_history_labels.clear();_state_caption=null;_tabs()
 if not edit.is_empty():
  _editor_panel();return
 if game=="digital_electronics":_digital_panel()
 else:_turing_panel()
func _digital_panel()->void:
 if tab=="parts":
  var all=D.TYPES.duplicate()
  for name in observation.chips:all.append("CHIP:"+name)
  var pages=maxi(1,ceili(float(all.size())/12.));palette_page=clampi(palette_page,0,pages-1)
  _section(.052,"КОМПОНЕНТЫ "+str(palette_page+1)+"/"+str(pages))
  for i in 12:
   var k=palette_page*12+i
   if k>=all.size():break
   var name=all[k]
   _row(.105+i*.055,name,{"ui":"part","kind":name},pending_kind==name)
  _row(.79,"◀ / ▶",{"ui":"palette"})
  _row(.861,"Поставьте на поле",{"ui":"noop"})
 elif tab=="pins":
  _section(.055,"ВЫВОДЫ · "+selected)
  _row(.105,"ШИНА "+("8" if wire_bus else "1"),{"ui":"bus"},wire_bus)
  if observation.nodes.has(selected) or observation.instances.has(selected):
   var spec=D.spec(observation.nodes[selected].type) if observation.nodes.has(selected) else _instance_spec(selected)
   var all=[]
   for name in spec.outputs:all.append({"pin":selected+"."+name,"out":true})
   for name in spec.inputs:all.append({"pin":selected+"."+name,"out":false})
   var pages=maxi(1,ceili(float(all.size())/11.));pin_page=clampi(pin_page,0,pages-1)
   for i in 11:
    var k=pin_page*11+i
    if k>=all.size():break
    var e=all[k];var label=_row(.163+i*.052,("→ " if e.out else "← ")+e.pin.get_slice(".",1)+"  "+_signal(D.endpoint(observation,e.pin)),{"ui":"pin","pin":e.pin,"out":e.out},source_pin==e.pin)
    _pin_readouts[e.pin]={"label":label,"out":e.out}
   _row(.75,"Ещё "+str(pin_page+1)+"/"+str(pages),{"ui":"pin_page","pages":pages})
  _row(.82,"Источник: "+source_pin,{"ui":"cancel_wire"})
  _row(.88,"Провода / удалить",{"ui":"tab","value":"links"})
 elif tab=="links":
  _section(.055,"ПРОВОДА · "+selected)
  var external_ports:Array=observation.instances.get(selected,{}).get("ports",{}).values()
  var linked=observation.wires.filter(func(w):return w[0].begins_with(selected+".") or w[1].begins_with(selected+".") or (w[0] in external_ports and not w[1].begins_with(selected+"_")) or (w[1] in external_ports and not w[0].begins_with(selected+"_")))
  var pages=maxi(1,ceili(float(linked.size())/11.));links_page=clampi(links_page,0,pages-1)
  for i in 11:
   var k=links_page*11+i
   if k>=linked.size():break
   var w=linked[k];_row(.12+i*.055,"× "+w[0]+"→"+w[1],{"type":"unwire","from":w[0],"to":w[1]})
  _row(.76,"Ещё "+str(links_page+1)+"/"+str(pages),{"ui":"links_page","pages":pages})
  _row(.83,"К выводам",{"ui":"tab","value":"pins"})
 elif tab=="param":
  _section(.055,"НАСТРОЙКА "+selected)
  if observation.nodes.has(selected):
   var n:Dictionary=observation.nodes[selected]
   var y=.12
   for entry in [["Имя","name",n.params.get("name",selected)],["Задержка","delay",n.delay]]:
    _row(y,entry[0]+" "+str(entry[2]),{"ui":"param_edit","key":entry[1],"value":entry[2]});y+=.061
   if n.type in ["INPUT","POWER","BUTTON","INPUT8"]:
    _row(y,"Значение "+str(n.params.get("value",0)),{"ui":"input_edit","value":n.params.get("value",0)});y+=.061
   if n.type=="CLOCK":
    _row(y,"Полупериод "+str(n.params.get("half_period",12)),{"ui":"param_edit","key":"half_period","value":n.params.get("half_period",12)});y+=.061
    _row(y,"Генератор",{"type":"parameter","id":selected,"key":"enabled","value":not bool(n.params.get("enabled",true))});y+=.061
   if n.type in ["RAM","ROM"]:
    _row(y,"Память addr:value",{"ui":"memory_edit"});y+=.061
    var memory:Dictionary=n.memo.get("memory",n.params.get("memory",{}))
    for k in mini(5,memory.size()):
     var addr=memory.keys()[k];_section(y,str(addr)+" : "+str(memory[addr]));y+=.048
  if not selected.is_empty():
   _row(.74,"УДАЛИТЬ",{"type":"remove","id":selected})
   _row(.80,"К выводам",{"ui":"tab","value":"pins"})
 elif tab=="trace":
  _section(.055,"ЛОГИЧЕСКИЙ АНАЛИЗАТОР")
  if not source_pin.is_empty():_row(.105,"Щуп "+source_pin,{"type":"probe","pin":D.endpoint(observation,source_pin)})
  for i in mini(12,observation.probes.size()):_label(controls,_world(Vector2(.762,.16+i*.049),.038),observation.probes[i],extent.x*.065)
  _trace_batch=MultiMeshInstance3D.new();_trace_batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;controls.add_child(_trace_batch)
  var mesh=MultiMesh.new();mesh.transform_format=MultiMesh.TRANSFORM_3D;mesh.use_colors=true;mesh.mesh=_shape(1.,1.,1.,.09);mesh.instance_count=576;mesh.visible_instance_count=576
  for k in 576:mesh.set_instance_transform(k,Transform3D(Basis.from_scale(Vector3.ZERO),Vector3.ZERO))
  _trace_batch.multimesh=mesh;_trace_batch.material_override=_batch_material(false)
  _row(.79,"Очистить трассу",{"type":"clear_trace"})
 elif tab=="files":
  _section(.055,"СХЕМЫ / МИКРОСХЕМЫ")
  _row(.116,"Сохранить схему",{"ui":"name","kind":"save_circuit"})
  _row(.178,"Сделать микросхему",{"ui":"name","kind":"save_chip"})
  var names:Array=observation.saves.keys()
  var pages=maxi(1,ceili(float(names.size())/8.));file_page=clampi(file_page,0,pages-1)
  for i in 8:
   var k=file_page*8+i
   if k>=names.size():break
   _row(.24+i*.055,"Откр. "+names[k],{"type":"load_circuit","name":names[k]})
  _row(.72,"Ещё "+str(file_page+1)+"/"+str(pages),{"ui":"file_page","pages":pages})
  _row(.80,"Очистить стенд",{"ui":"confirm","action":{"type":"clear"}})
 elif tab=="course":
  _section(.055,"УЧЕБНЫЕ СТЕНДЫ")
  var titles=["Питание / лампа","Сумматор","Триггер","АЛУ","Регистр","Реальная CPU"]
  for i in 6:_row(.12+i*.079,titles[i],{"type":"lab","index":i})
func _instance_spec(id:String)->Dictionary:
 var ins=[];var outs=[]
 for p in observation.instances[id].ports:
  if D.pin_ok(observation,observation.instances[id].ports[p],true):outs.append(p)
  else:ins.append(p)
 return {"inputs":ins,"outputs":outs}
func _turing_panel()->void:
 if tab=="parts":tab="table"
 if tab=="table":
  _section(.055,"ТАБЛИЦА ПЕРЕХОДОВ")
  var keys:Array=observation.rules.keys();keys.sort()
  var pages=maxi(1,ceili(float(keys.size())/10.));tm_page=clampi(tm_page,0,pages-1)
  for i in 10:
   var k=tm_page*10+i
   if k>=keys.size():break
   var key=keys[k];var r=observation.rules[key];var row=key.split("|")
   _row(.115+i*.056,row[0]+":"+row[1]+"→"+r.next+":"+r.write+["L","S","R"][int(r.move)+1],{"ui":"rule_pick","key":key})
  _row(.70,"Далее "+str(tm_page+1)+"/"+str(pages),{"ui":"tm_page","pages":pages})
  _row(.77,"Новый переход",{"ui":"rule_new"})
  _row(.84,"Правило q,a→q,b,L",{"ui":"noop"})
 elif tab=="tape":
  _section(.055,"ЛЕНТА / ГОЛОВКА")
  _row(.125,"← Сдвиг ленты",{"ui":"tape_scroll","value":-4})
  _row(.19,"Сдвиг ленты →",{"ui":"tape_scroll","value":4})
  _row(.255,"Следить за головой",{"ui":"follow"})
  _row(.32,"Головка: адрес",{"ui":"head_edit"})
  _row(.385,"Стоп-ячейка",{"ui":"break_cell"})
  _row(.45,"Сброс, ленту оставить",{"type":"reset","keep_tape":true})
  _row(.515,"Очистить ленту",{"ui":"confirm","action":{"type":"reset","keep_tape":false}})
 elif tab=="states":
  _section(.055,"АЛФАВИТ И СОСТОЯНИЯ")
  _row(.125,"Алфавит "+str(observation.alphabet),{"ui":"alphabet"})
  _row(.19,"Список состояний",{"ui":"states"})
  _row(.255,"Текущее состояние",{"ui":"set_state"})
  _row(.32,"Стоп-состояние",{"ui":"break_state"})
  _state_caption=_section(.41,"q: "+str(observation.state))
  _section(.48,"Символы: "+str(observation.alphabet))
 elif tab=="files":
  _section(.055,"ПРОГРАММЫ")
  _row(.125,"Сохранить",{"ui":"name","kind":"save_program"})
  var names=observation.programs.keys()
  var pages=maxi(1,ceili(float(names.size())/10.));file_page=clampi(file_page,0,pages-1)
  for i in 10:
   var k=file_page*10+i
   if k>=names.size():break
   _row(.20+i*.055,names[k],{"type":"load_program","name":names[k]})
  _row(.80,"Ещё "+str(file_page+1)+"/"+str(pages),{"ui":"file_page","pages":pages})
 elif tab=="course":
  _section(.055,"ЗАДАЧИ")
  var names=[["sandbox","Чистая машина"],["unary_add","Унарное сложение"],["binary_increment","Двоичный +1"],["erase","Очистка ленты"]]
  for i in names.size():_row(.13+i*.08,names[i][1],{"type":"demo","name":names[i][0]})
 elif tab=="history":
  _section(.055,"ИСТОРИЯ")
  _row(.12,"Отменить шаг",{"type":"undo"})
  for i in 9:_history_labels.append(_section(.19+i*.054,""))
func _trace_segment(mesh:MultiMesh,k:int,x:float,y:float,w:float,h:float,level:String)->void:
 # Fixed indices for each row and sample. Skip unchanged transforms/colors;
 # do not shift hundreds of instances when a single edge appears or vanishes.
 var old:Variant=_trace_cache.get(k)
 if h<=0.:
  if old==null:return
  mesh.set_instance_transform(k,Transform3D(Basis.from_scale(Vector3.ZERO),Vector3.ZERO));_trace_cache.erase(k);return
 var now=Vector4(x,y,w,h)
 if old==null or old[0]!=now:mesh.set_instance_transform(k,Transform3D(Basis.from_scale(Vector3(extent.x*w,.002,extent.y*h)),_world(Vector2(x,y),.035)))
 if old==null or old[1]!=level:mesh.set_instance_color(k,surface_mat[level].albedo_color)
 _trace_cache[k]=[now,level]
func _update_dynamic_panel()->void:
 for p in _pin_readouts:
  var entry:Dictionary=_pin_readouts[p]
  _refit_label(entry.label,("→ " if entry.out else "← ")+p.get_slice(".",1)+"  "+_signal(D.endpoint(observation,p)),extent.x*.226*.82,extent.y*.05*.61)
 if is_instance_valid(_state_caption):_refit_label(_state_caption,"q: "+str(observation.state),extent.x*.21,extent.y*.023)
 if not _history_labels.is_empty():
  var history:Array=observation.get("history",[])
  for i in _history_labels.size():
   var text=""
   if i<history.size():
    var e=history[history.size()-1-i];text=str(e.steps)+" : "+str(e.state)+" ["+str(e.head)+"] "+str(e.symbol)
   _refit_label(_history_labels[i],text,extent.x*.21,extent.y*.023)
 if not is_instance_valid(_trace_batch):return
 var traces:Array=observation.trace;var stamp=int(traces.back().t) if not traces.is_empty() else -2
 if stamp==_trace_stamp:return
 _trace_stamp=stamp;var mesh:MultiMesh=_trace_batch.multimesh
 var samples=mini(24,traces.size());var total=mini(96,traces.size())
 for i in mini(12,observation.probes.size()):
  var pin=observation.probes[i];var y=.16+i*.049;var prev=0.
  for j in samples:
   var index=traces.size()-total+int(float(j)*float(total-1)/maxf(1.,samples-1))
   var item=traces[index];var value=str(item.pins.get(pin,"Z"));var level=-.012 if value=="1" else .012 if value=="0" else 0.
   var x=.804+j*.0067;var k=(i*24+j)*2
   _trace_segment(mesh,k,x,y+level,.0068,.004,value)
   _trace_segment(mesh,k+1,x-.00335,y+(level+prev)*.5,.0018,absf(level-prev) if j>0 else 0.,value)
   prev=level
  for j in range(samples,24):
   var k=(i*24+j)*2
   _trace_segment(mesh,k,0,0,0,0.,"Z");_trace_segment(mesh,k+1,0,0,0,0.,"Z")
func _begin_editor(action:Dictionary,buffer:String="",label:String="")->void:
 edit={"action":action,"buffer":buffer,"label":label};last_panel="";show_view(observation)
func _editor_panel()->void:
 # A physical operator keyboard. All additions use the visible buffer and
 # the same action path; no Android text-only substitute is needed.
 _section(.055,edit.label)
 _section(.112,edit.buffer.right(25))
 var chars="1234567890ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_+-,|:."
 for i in chars.length():
  var row=i/6;var col=i%6
  _button(controls,_rect(.751+float(col)*.039,.155+float(row)*.050,.037,.046),chars[i],{"ui":"char","value":chars[i]})
 if edit.action.has("old_key"):_row(.735,"Удалить переход",{"ui":"delete_rule","key":edit.action.old_key})
 _row(.79,"⌫ / стереть",{"ui":"erase_char"})
 _row(.85,"ВВОД",{"ui":"commit_edit"})
 _row(.91,"Отмена",{"ui":"cancel_edit"})
func _parse_edit()->void:
 var a:Dictionary=edit.action.duplicate(true);var strbuf:String=edit.buffer
 match a.get("ui",""):
  "memory":
   var items=strbuf.split(":")
   if items.size()==2 and items[0].is_valid_int() and items[1].is_valid_int():_emit({"type":"memory","id":selected,"address":int(items[0]),"value":int(items[1])})
  "alphabet":
   var symbols=Array(strbuf.split(",",false))
   _emit({"type":"alphabet","symbols":symbols,"blank":"_"})
  "states":
   var states=Array(strbuf.split(",",false))
   if states.size()>=2:_emit({"type":"states","states":states,"start":states[0],"halts":[states.back()]})
  "rule":
   var tokens=strbuf.split(",")
   if tokens.size()==5:_emit({"type":"rule","state":tokens[0],"read":tokens[1],"next":tokens[2],"write":tokens[3],"move":{"L":-1,"S":0,"R":1}.get(tokens[4].to_upper(),2)})
  "head":_emit({"type":"head","cell":int(strbuf)})
  "break_cell":_emit({"type":"break_cell","cell":int(strbuf)})
  "break_state":_emit({"type":"break_state","state":strbuf})
  "set_state":_emit({"type":"set_state","state":strbuf})
  "input":_emit({"type":"input","id":selected,"value":int(strbuf)})
  "parameter":_emit({"type":"parameter","id":selected,"key":a.key,"value":strbuf if a.key=="name" else int(strbuf)})
  "name":_emit({"type":a.kind,"name":strbuf})
  "confirm":
   if strbuf.to_upper()=="YES":_emit(a.action)
  _:pass
 edit={}
func _play_switch()->void:
 if not is_instance_valid(sound) or _recorded_switches.is_empty():return
 sound.stream=_recorded_switches[_sound_index%_recorded_switches.size()];_sound_index+=1;_last_sound_ms=Time.get_ticks_msec();sound.play()
func _emit(a:Dictionary)->void:
 _play_switch()
 action_requested.emit(a)
func _operate(a:Dictionary)->void:
 if not a.has("ui"):_emit(a);return
 match a.ui:
  "tab":tab=a.value;pin_page=0;tm_page=0
  "part":pending_kind=a.kind
  "palette":palette_page=(palette_page+1)%maxi(1,ceili(float(D.TYPES.size()+observation.chips.size())/12.))
  "bus":wire_bus=not wire_bus
  "pin_page":pin_page=(pin_page+1)%int(a.pages)
  "links_page":links_page=(links_page+1)%int(a.pages)
  "file_page":file_page=(file_page+1)%int(a.pages)
  "tm_page":tm_page=(tm_page+1)%int(a.pages)
  "pin":_choose_pin(a.pin,a.out)
  "cancel_wire":source_pin=""
  "freq":_emit({"type":"frequency","value":1 if observation.frequency>=40 else mini(40,int(observation.frequency)*2)})
  "param_edit":_begin_editor({"ui":"parameter","key":a.key},str(a.value),a.key)
  "input_edit":_begin_editor({"ui":"input"},str(a.value),"Уровень / байт")
  "memory_edit":_begin_editor({"ui":"memory"},"0:0","Адрес:значение")
  "name":_begin_editor({"ui":"name","kind":a.kind},"","Имя файла")
  "confirm":_begin_editor({"ui":"confirm","action":a.action},"","YES = подтвердить")
  "char":if edit.buffer.length()<120:edit.buffer+=a.value
  "erase_char":edit.buffer=edit.buffer.left(maxi(0,edit.buffer.length()-1))
  "commit_edit":_parse_edit()
  "cancel_edit":edit={}
  "delete_rule":
   var tokens=a.key.split("|");edit={};_emit({"type":"remove_rule","state":tokens[0],"read":tokens[1]})
  "head_edit":_begin_editor({"ui":"head"},str(observation.head),"Адрес головки")
  "break_cell":_begin_editor({"ui":"break_cell"},str(observation.head),"Адрес остановки")
  "break_state":_begin_editor({"ui":"break_state"},str(observation.state),"Состояние стоп")
  "alphabet":_begin_editor({"ui":"alphabet"},",".join(observation.alphabet),"Символы через запятую")
  "states":_begin_editor({"ui":"states"},",".join(observation.states),"Первое→последнее HALT")
  "set_state":_begin_editor({"ui":"set_state"},str(observation.state),"Состояние")
  "rule_new":_begin_editor({"ui":"rule"},"start,_,halt,_,S","q,a,q',b,L/S/R")
  "rule_pick":
   var k=a.key;var parts=k.split("|");var r=observation.rules[k]
   _begin_editor({"ui":"rule","old_key":k},parts[0]+","+parts[1]+","+r.next+","+r.write+","+["L","S","R"][int(r.move)+1],"q,a,q',b,L/S/R")
  "tape_scroll":_emit({"type":"inspect_tape","center":tape_center+int(a.value)})
  "follow":_emit({"type":"inspect_tape","follow":true})
  _:pass
 last_panel="";show_view(observation)
func _choose_pin(pin:String,out:bool)->void:
 if out:source_pin=pin
 elif not source_pin.is_empty():
  if wire_bus:
   var a=source_pin.rsplit(".",true,1);var b=pin.rsplit(".",true,1)
   var sp=a[1].left(a[1].length()-1);var tp=b[1].left(b[1].length()-1)
   _emit({"type":"bus","source":a[0],"out":sp,"target":b[0],"in":tp,"count":8})
  else:_emit({"type":"wire","from":source_pin,"to":pin})
  source_pin=""
 last_panel=""
func _project(px:Vector2)->Vector2:
 if not is_instance_valid(camera):return Vector2(-1,-1)
 var from=to_local(camera.project_ray_origin(px));var other=to_local(camera.project_ray_origin(px)+camera.project_ray_normal(px)*20.)
 var delta=other-from
 if absf(delta.y)<.000001:return Vector2(-1,-1)
 var t=(.041-from.y)/delta.y
 return _uv(from+t*delta) if t>=0. else Vector2(-1,-1)
func _hit(p:Vector2)->Dictionary:
 for h in panel_hits:
  if h.rect.has_point(p):return h
 for i in range(hits.size()-1,-1,-1):
  if hits[i].rect.has_point(p):return hits[i]
 if _inside_board(p):return {"board":true}
 return {}
func pointer_press(px:Vector2)->bool:
 var p=_project(px);pressed=_hit(p);start=p;dragged=false;return not pressed.is_empty()
func pointer_drag(px:Vector2,delta:Vector2)->bool:
 if pressed.is_empty():return false
 var p=_project(px);dragged=p.distance_to(start)>.025
 return true
func pointer_release(px:Vector2,duration_ms:int)->bool:
 if pressed.is_empty():return false
 var hit=pressed;pressed={};var p=_project(px)
 if hit.has("action"):
  if not dragged:_operate(hit.action)
 elif hit.has("pin"):
  if not dragged:_choose_pin(hit.pin,hit.output)
 elif hit.has("switch"):
  var id:String=hit.switch
  var n:Dictionary=observation.nodes[id]
  if n.type=="BUTTON":_emit({"type":"pulse","id":id,"count":maxi(2,ceili(float(observation.frequency)*maxf(.10,float(duration_ms)*.001)))})
  else:_emit({"type":"input","id":id,"value":0 if D.bit(n.params.get("value",1 if n.type=="POWER" else 0))=="1" else 1})
 elif hit.has("node"):
  selected=hit.node;pin_page=0;tab="pins"
  if dragged and _inside_board(p):_emit({"type":"move","id":selected,"pos":_board_normal(p)})
  elif observation.nodes.has(selected) and observation.nodes[selected].type in ["INPUT","POWER","BUTTON"] and duration_ms>=450:
   var v=observation.nodes[selected].params.get("value",0);_emit({"type":"input","id":selected,"value":0 if D.bit(v)=="1" else 1})
  last_panel="";show_view(observation)
 elif hit.has("cell"):
  var cell=int(hit.cell)
  if duration_ms>=450:_emit({"type":"head","cell":cell})
  else:
   var old=str(observation.tape.get(str(cell),observation.blank))
   var index=observation.alphabet.find(old)
   _emit({"type":"write","cell":cell,"symbol":observation.alphabet[(index+1)%observation.alphabet.size()]})
 elif hit.has("board") and not pending_kind.is_empty() and _inside_board(p):
  if pending_kind.begins_with("CHIP:"):_emit({"type":"place_chip","name":pending_kind.substr(5),"pos":_board_normal(p)})
  else:_emit({"type":"place","kind":pending_kind,"pos":_board_normal(p)})
  pending_kind="";last_panel=""
 return true
