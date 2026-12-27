extends Node3D
## A small, real 3D hardback: layered book block, independent covers and a spine.
const SPINE_X:=-0.92
const LEAF_WIDTH:=1.79
const LEAF_HEIGHT:=2.30
const SURFACE_Z:=0.258
const STRIPS:=25
const CLOSED_BOUNDS:=AABB(Vector3(-0.94,-1.23,-0.23),Vector3(1.88,2.46,0.46))
var camera:Camera3D
var left_leaf:MeshInstance3D
var right_leaf:MeshInstance3D
var turning_leaf:MeshInstance3D
var left_block:MeshInstance3D
var _turn_front:StandardMaterial3D
var _turn_back:StandardMaterial3D
var _blank_material:StandardMaterial3D
var _left_material:StandardMaterial3D
var _right_material:StandardMaterial3D
var _left_has_text:=false
var _opening_amount:=0.0
var _aspect:=1.8
var _turn_direction:=0
var model:Node3D
var hinge:Node3D
var title_label:Label3D
var spine_label:Label3D
var front_cover:MeshInstance3D
var rear_cover:MeshInstance3D
var spine:MeshInstance3D
var yaw:float=0.56
var pitch:float=-0.15
var _velocity:=Vector2.ZERO
var _opening:=false
var _elapsed:=0.0
var _from:=Vector2.ZERO
const JobBinding=preload("res://scripts/books/job_bindings.gd")
const BINDINGS:={
 "b.navigation":["#284a5a","#17313e","#d6b77d","#14232c","I · СЕВЕРНАЯ ГАВАНЬ","МОРЕПЛАВАНИЕ"],
 "zamshel":["#245448","#133a31","#d4a959","#172422","I  ·  ЛЕСНАЯ ПЕЧАТЬ","ЗАМШЕЛ"],
 "censer":["#4b2734","#291722","#c18a57","#20171c","II  ·  ПЕПЕЛ И ДЫМ","КАДИЛО"],
 "thimble":["#344f6b","#213344","#dfa275","#14222f","III  ·  ПОЛЕВОЙ ЖУРНАЛ","НАПАЛЕЧНИК"],
}
var binding_id:="zamshel"
var _studio:WorldEnvironment
var _bound_shell:Node3D
var _leather:=Color("#245448")
var _dark_leather:=Color("#133a31")
var _gold:=Color("#d4a959")
var _paper:=Color("#e9d8b1")

func _ready()->void:
 var view:=WorldEnvironment.new()
 _studio=view
 view.environment=Environment.new()
 view.environment.background_mode=Environment.BG_COLOR
 view.environment.background_color=Color("#172422")
 view.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 view.environment.ambient_light_color=Color("#e6efe0")
 view.environment.ambient_light_energy=0.46
 add_child(view)
 var key:=DirectionalLight3D.new()
 key.rotation_degrees=Vector3(-36,-26,-8)
 key.light_color=Color("#ffddad")
 key.light_energy=1.18
 add_child(key)
 var rim:=DirectionalLight3D.new()
 rim.rotation_degrees=Vector3(20,143,12)
 rim.light_color=Color("#a3e4d7")
 rim.light_energy=0.58
 add_child(rim)
 camera=Camera3D.new()
 camera.position=Vector3(0,0.01,4.35)
 camera.fov=39.0
 camera.current=true
 add_child(camera)
 model=Node3D.new()
 add_child(model)
 _box(model,Vector3(0.055,0,0),Vector3(1.67,2.32,0.32),_paper)
 for i in 23:
  var depth:float=-0.145+float(i)*0.013
  var tint:=Color("#cfba94") if i%4==0 else Color("#ddd0aa")
  _box(model,Vector3(0.89,0,depth),Vector3(0.003,2.31,0.003),tint)
  if i%2==0:
   for edge in [-1,1]:
    _box(model,Vector3(0.06,1.161*edge,depth),Vector3(1.65,0.003,0.003),tint)
 hinge=Node3D.new()
 hinge.position=Vector3(-0.92,0,0.19)
 model.add_child(hinge)
 _build_binding()
 _create_facing()
 _apply_rotation()

func set_binding(value:String,style:String)->void:
 var chosen:=style if BINDINGS.has(style) or JobBinding.valid(style) else "zamshel"
 if binding_id!=chosen or _bound_shell==null:
  binding_id=chosen
  _build_binding()
 set_title(value)

func _build_binding()->void:
 binding_id=binding_id if BINDINGS.has(binding_id) or JobBinding.valid(binding_id) else "zamshel"
 var colors:Array=JobBinding.colors(binding_id) if JobBinding.valid(binding_id) else BINDINGS[binding_id]
 _leather=Color(colors[0])
 _dark_leather=Color(colors[1])
 _gold=Color(colors[2])
 _studio.environment.background_color=Color(colors[3])
 if is_instance_valid(_bound_shell):
  model.remove_child(_bound_shell)
  _bound_shell.queue_free()
 if is_instance_valid(front_cover):
  hinge.remove_child(front_cover)
  front_cover.queue_free()
 _bound_shell=Node3D.new()
 _bound_shell.name="Binding_"+binding_id
 model.add_child(_bound_shell)
 var thickness:=0.070 if binding_id=="censer" else (0.046 if binding_id=="thimble" else 0.065)
 var width:=1.86 if binding_id=="thimble" else 1.88
 rear_cover=_box(_bound_shell,Vector3(0,0,-0.188),Vector3(width,2.46,thickness),_leather)
 spine=_box(_bound_shell,Vector3(-0.9,0,0),Vector3(0.085,2.46,0.44),_dark_leather)
 front_cover=_box(hinge,Vector3(0.92,0,0),Vector3(width,2.46,thickness),_leather)
 # Each decoration is cut or stamped into the matching physical cover.
 match binding_id:
  _ when JobBinding.valid(binding_id):JobBinding.stamp(self)
  "censer":_censer()
  "thimble":_thimble()
  _:
   for y in [-0.94,-0.73,0.73,0.94]:
    _box(spine,Vector3(-0.047,y,0),Vector3(0.009,0.025,0.43),_gold)
   _inlay(front_cover,0.035,1.0)
   _inlay(rear_cover,-0.035,-1.0)
   _emblem(front_cover,-0.23,0.048,1.0)
   _emblem(rear_cover,0.0,-0.048,-1.0)
 spine_label=_label(spine,Vector3(-0.072,0,0),25,0.0065)
 spine_label.rotation_degrees=Vector3(0,-90,90)
 spine_label.width=300
 spine_label.autowrap_mode=TextServer.AUTOWRAP_OFF
 title_label=_label(front_cover,Vector3(0,0.53,0.075),38,0.006)
 title_label.width=237
 title_label.line_spacing=-2
 title_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 var badge:=_label(front_cover,Vector3(0,-0.86,0.070),16,0.006)
 badge.text=colors[4]
 badge.modulate=_gold
 var rear_mark:=_label(rear_cover,Vector3(0,-0.83,-0.061),16,0.006)
 rear_mark.rotation_degrees.y=180
 rear_mark.text="BEAVER MAYHEM"
 rear_mark.modulate=_gold

func _line(parent:Node3D,a:Vector2,b:Vector2,z:float,width:float,tone:Color)->void:
 var middle:=(a+b)*0.5
 var segment:=_box(parent,Vector3(middle.x,middle.y,z),Vector3(a.distance_to(b),width,0.005),tone)
 segment.rotation.z=(b-a).angle()

func _path(parent:Node3D,p:PackedVector2Array,z:float,width:float,tone:Color)->void:
 for i in range(1,p.size()):_line(parent,p[i-1],p[i],z,width,tone)

func _disc(parent:Node3D,at:Vector3,radius:float,color:Color,sides:=24)->MeshInstance3D:
 var mesh:=CylinderMesh.new()
 mesh.top_radius=radius
 mesh.bottom_radius=radius
 mesh.radial_segments=sides
 mesh.rings=1
 mesh.height=0.012
 var stamp:=MeshInstance3D.new()
 stamp.mesh=mesh
 stamp.rotation.x=PI*0.5
 stamp.position=at
 var mat:=StandardMaterial3D.new()
 mat.albedo_color=color
 mat.roughness=0.48
 stamp.material_override=mat
 parent.add_child(stamp)
 return stamp

func _censer()->void:
 # Narrow brass corners and cross-bound ribbing, rather than a rectangular foil frame.
 for side in [-1,1]:
  for top in [-1,1]:
   _path(front_cover,[Vector2(side*.74,top*.75),Vector2(side*.74,top*1.04),Vector2(side*.48,top*1.04)],.045,.014,_gold)
  _line(front_cover,Vector2(side*.18,.18),Vector2(side*.32,.18),.046,.008,_gold)
 for y in [-1.0,-.63,.63,1.0]:
  _box(spine,Vector3(-.052,y,0),Vector3(.034,.060,.43),_gold.darkened(.32))
  _box(spine,Vector3(-.073,y,0),Vector3(.008,.015,.43),_gold)
 # Shallow brass vessel: stepped hemispheres create a shell-like silhouette.
 _disc(front_cover,Vector3(0,-.33,.047),.292,_gold)
 _box(front_cover,Vector3(0,-.14,.059),Vector3(.61,.36,.022),_leather)
 _line(front_cover,Vector2(-.30,-.316),Vector2(.30,-.316),.077,.026,_gold.lightened(.20))
 _path(front_cover,[Vector2(-.22,-.335),Vector2(-.13,-.54),Vector2(.13,-.54),Vector2(.22,-.335)],.064,.012,_dark_leather)
 for i in 5:
  var x:float=float(i-2)*.08
  _line(front_cover,Vector2(x,-.35),Vector2(x*.55,-.56),.067,.010,_dark_leather)
 _line(front_cover,Vector2(-.12,-.619),Vector2(.12,-.619),.059,.028,_gold)
 for k in 3:
  var points:=PackedVector2Array()
  for i in 13:
   var y:=float(i)/12.0
   points.append(Vector2(float(k-1)*.063+sin(y*6.6+k)*.055,-.26+y*(.36-float(k%2)*.10)))
  _path(front_cover,points,.051,.011,_gold.lerp(Color("#e1c4ab"),.48+float(k)*.13))
 _disc(rear_cover,Vector3(0,0,-.046),.14,_gold.darkened(.15),12)
 _disc(rear_cover,Vector3(0,0,-.058),.11,_dark_leather,12)

func _thimble()->void:
 # Sewn canvas notebook, copper corner rivets and a blind-stamped search grid.
 for y in [-1.0,-.66,.66,1.0]:
  for z in [-.15,-.075,0.0,.075,.15]:
   var stitch:=_box(spine,Vector3(-.051,y,z),Vector3(.018,.022,.030),Color("#c1a68d"))
   stitch.rotation.x=.39
 for side in [-1,1]:
  _box(front_cover,Vector3(side*.785,0,.026),Vector3(.10,2.40,.010),_dark_leather)
  for top in [-1,1]:
   _box(front_cover,Vector3(side*.795,top*1.09,.041),Vector3(.15,.16,.022),_gold.darkened(.30))
   _disc(front_cover,Vector3(side*.795,top*1.09,.056),.033,_gold.lightened(.17),12)
 for i in 7:
  var x:float=-.54+float(i)*.18
  var y:float=-.72+float(i)*.15
  _line(front_cover,Vector2(x,-.72),Vector2(x,.18),.036,.007,_dark_leather.lightened(.24))
  _line(front_cover,Vector2(-.54,y),Vector2(.54,y),.036,.007,_dark_leather.lightened(.24))
 _path(front_cover,[Vector2(-.54,-.57),Vector2(-.36,-.57),Vector2(-.36,-.42),Vector2(-.18,-.42)],.046,.013,_gold)
 _path(front_cover,[Vector2(.54,.03),Vector2(.36,.03),Vector2(.36,-.12),Vector2(.18,-.12)],.046,.013,_gold)
 for i in 18:
  var y:float=float(i)/17.0
  var w:float=lerpf(.23,.175,y)*sqrt(maxf(.12,1.0-pow(maxf(0.0,y-.74)*2.8,2)))
  _box(front_cover,Vector3(0,-.59+y*.60,.067),Vector3(w*2.0,.038,.020),_gold.lerp(Color("#914728"),y*.35))
 for i in 6:
  for j in 5:
   var x:float=(float(j)-2.0+.45*float(i%2))*.061
   _disc(front_cover,Vector3(x,-.49+float(i)*.077,.082),.016,_gold.darkened(.48),8)
 _line(front_cover,Vector2(-.25,-.60),Vector2(.25,-.60),.075,.029,_gold.lightened(.20))
 for i in 5:
  _line(rear_cover,Vector2(-.49,-.38+float(i)*.18),Vector2(.49,-.38+float(i)*.18),-.035,.008,_gold.darkened(.27))


func set_title(value:String)->void:
 title_label.text=value
 # Cyrillic on a spine may need a narrower typeface to fit the bands.
 spine_label.text=value.left(34) if binding_id=="zamshel" else JobBinding.colors(binding_id)[5] if JobBinding.valid(binding_id) else BINDINGS[binding_id][5]
 title_label.font_size=clampi(38-int(maxi(0,value.length()-16)*0.60),19,38)
 spine_label.font_size=clampi(27-int(maxi(0,value.length()-17)*0.68),15,27)

func _label(parent:Node3D,at:Vector3,font_size:int,pixel_size:float)->Label3D:
 var label:=Label3D.new()
 label.position=at
 label.modulate=Color("#fff0c8")
 label.font_size=font_size
 label.pixel_size=pixel_size
 label.outline_size=0
 label.no_depth_test=false
 label.billboard=BaseMaterial3D.BILLBOARD_DISABLED
 parent.add_child(label)
 return label

func _box(parent:Node3D,at:Vector3,extent:Vector3,color:Color)->MeshInstance3D:
 var part:=MeshInstance3D.new()
 var shape:=BoxMesh.new()
 shape.size=extent
 part.mesh=shape
 var skin:=StandardMaterial3D.new()
 skin.albedo_color=color
 skin.roughness=0.83
 part.material_override=skin
 part.position=at
 parent.add_child(part)
 return part

func _inlay(parent:Node3D,depth:float,facing:float)->void:
 for edge in [-1.0,1.0]:
  _box(parent,Vector3(edge*0.78,0,depth),Vector3(0.014,2.13,0.004),_gold)
  _box(parent,Vector3(0,edge*1.065,depth),Vector3(1.57,0.014,0.004),_gold)
  for y in [-1.025,1.025]:
   var token:=_box(parent,Vector3(edge*0.74,y,depth+facing*0.004),Vector3(0.075,0.075,0.003),_gold)
   token.rotation_degrees.z=45.0

func _emblem(parent:Node3D,y:float,depth:float,facing:float)->void:
 # Foil diamond and debossed fir tree, in the same scene as the cover geometry.
 var frame:=_box(parent,Vector3(0,y,depth),Vector3(0.57,0.57,0.008),_gold)
 frame.rotation_degrees.z=45.0
 var inner:=_box(parent,Vector3(0,y,depth+facing*0.006),Vector3(0.54,0.54,0.006),_dark_leather)
 inner.rotation_degrees.z=45.0
 _box(parent,Vector3(0,y-0.017,depth+facing*0.011),Vector3(0.026,0.4,0.003),_gold)
 for i in 3:
  var offset:=0.11+float(i)*0.065
  for side in [-1.0,1.0]:
   var branch:=_box(parent,Vector3(side*offset*0.5,y+0.11-float(i)*0.092,depth+facing*0.012),Vector3(offset,0.025,0.003),_gold)
   branch.rotation_degrees.z=-side*37.0

func frame_aspect(aspect:float)->void:
 _aspect=maxf(aspect,0.42)
 _frame()

func _frame()->void:
 var blend:=smoothstep(0.0,1.0,_opening_amount)
 camera.position.x=SPINE_X*blend
 var closed_distance:=maxf(4.35,3.8/_aspect)
 var spread_distance:=maxf(3.83,6.20/_aspect)
 camera.position.z=lerpf(closed_distance,spread_distance,blend)

func drag(motion:Vector2,elapsed:float)->void:
 if _opening:return
 var shift:=Vector2(motion.x*0.009,motion.y*0.009)
 yaw=wrapf(yaw+shift.x,-PI,PI)
 pitch=clampf(pitch+shift.y,-0.85,0.85)
 _velocity=(shift/maxf(elapsed,0.012)).limit_length(6.0)
 _apply_rotation()

func hold_still()->void:
 _velocity=Vector2.ZERO

func start_open()->void:
 if _opening:return
 _opening=true
 _elapsed=0.0
 _from=Vector2(pitch,yaw)
 _velocity=Vector2.ZERO

func reset_view()->void:
 _opening=false
 _elapsed=0.0
 _velocity=Vector2.ZERO
 yaw=0.56
 pitch=-0.15
 hinge.rotation.y=0.0
 _opening_amount=0.0
 end_leaf()
 left_leaf.visible=false
 left_block.visible=false
 right_leaf.visible=false
 _apply_rotation()
 _frame()

func advance(delta:float,held:bool)->bool:
 if _opening:
  _elapsed+=delta
  var amount:=clampf(_elapsed/0.55,0.0,1.0)
  _opening_amount=amount
  var align:=smoothstep(0.0,0.54,amount)
  pitch=lerpf(_from.x,-0.155,align)
  yaw=lerp_angle(_from.y,0.075,align)
  hinge.rotation.y=-PI*smoothstep(0.14,0.98,amount)
  right_leaf.visible=amount>0.22
  left_leaf.visible=amount>0.91
  left_block.visible=amount>0.91
  _apply_rotation()
  _frame()
  return amount>=1.0
 if not held and _velocity.length_squared()>0.0005:
  yaw=wrapf(yaw+_velocity.x*delta,-PI,PI)
  pitch=clampf(pitch+_velocity.y*delta,-0.85,0.85)
  _velocity*=exp(-7.3*delta)
  _apply_rotation()
 return false

func _apply_rotation()->void:
 model.rotation=Vector3(pitch,yaw,0.04*(1.0-_opening_amount))

func hit(pixel:Vector2)->bool:
 if _opening:return false
 var origin:=camera.project_ray_origin(pixel)
 var tip:=origin+camera.project_ray_normal(pixel)*12.0
 return CLOSED_BOUNDS.intersects_segment(model.to_local(origin),model.to_local(tip)) != null


func _paper_material(tint:=Color.WHITE)->StandardMaterial3D:
 var material:=StandardMaterial3D.new()
 material.albedo_color=tint
 material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
 return material

func _facing_mesh(at:Vector3,material:StandardMaterial3D)->MeshInstance3D:
 var surface:=MeshInstance3D.new()
 var rectangle:=QuadMesh.new()
 rectangle.size=Vector2(LEAF_WIDTH-0.017,LEAF_HEIGHT)
 surface.mesh=rectangle
 surface.material_override=material
 surface.position=at
 model.add_child(surface)
 return surface

func _create_facing()->void:
 _left_material=_paper_material(Color("#f4e3bf"))
 _right_material=_paper_material(Color("#fff4d8"))
 _blank_material=_paper_material(Color("#bcab83"))
 left_leaf=_facing_mesh(Vector3(SPINE_X-LEAF_WIDTH/2.0,0,SURFACE_Z),_blank_material)
 right_leaf=_facing_mesh(Vector3(SPINE_X+LEAF_WIDTH/2.0,0,SURFACE_Z),_right_material)
 left_block=_box(model,Vector3(SPINE_X-LEAF_WIDTH/2.0,0,SURFACE_Z-0.032),Vector3(LEAF_WIDTH,LEAF_HEIGHT,0.058),Color("#bdab83"))
 for i in 4:
  for top in [-1,1]:
   _box(left_block,Vector3(0,top*LEAF_HEIGHT*0.501,-0.022+float(i)*0.014),Vector3(LEAF_WIDTH,0.002,0.002),Color("#998865"))
 left_leaf.hide()
 right_leaf.hide()
 left_block.hide()
 _box(left_block,Vector3(LEAF_WIDTH*0.49,0,0.06),Vector3(.013,LEAF_HEIGHT,0.004),Color("#8d7450"))
 _turn_front=_paper_material()
 _turn_back=_paper_material(Color("#f4e5c4"))
 _turn_front.vertex_color_use_as_albedo=true
 _turn_back.vertex_color_use_as_albedo=true
 turning_leaf=MeshInstance3D.new()
 model.add_child(turning_leaf)
 turning_leaf.hide()

func set_facing_pages(left:Texture2D,right:Texture2D,left_has_text:bool)->void:
 _left_has_text=left_has_text
 _left_material.albedo_texture=left
 _right_material.albedo_texture=right
 left_leaf.material_override=_left_material if _left_has_text else _blank_material

func start_leaf(front:Texture2D,back:Texture2D,direction:int)->void:
 _turn_direction=direction
 _turn_front.albedo_texture=front
 _turn_back.albedo_texture=back
 turning_leaf.show()
 flex_leaf(0.0,0.0)

func end_leaf()->void:
 _turn_direction=0
 turning_leaf.hide()
 turning_leaf.mesh=null

func _leaf_point(u:float,v:float,p:float,drag:float)->Vector3:
 # Integrate each short bone outwards from the hinge. The free edge has a
 # softer bending angle; arc length is preserved instead of stretching it.
 var x:=SPINE_X
 var z:=SURFACE_Z+0.006
 var hinge_angle:=PI*p
 var curl:=sin(PI*p)
 var du:=u/10.0
 for i in 10:
  var s:float=(float(i)+0.5)*du
  var angle:=hinge_angle+curl*s*(0.78+drag*1.6*v)
  x+=float(_turn_direction)*cos(angle)*LEAF_WIDTH*du
  z+=sin(angle)*LEAF_WIDTH*du
 var y:=LEAF_HEIGHT*(0.5-v)+(0.5-v)*u*u*curl*0.13+drag*curl*u*0.56
 return Vector3(x,y,z)

func _leaf_arrays(p:float,drag:float,reversed:bool,points:Array[Vector3])->Array:
 var vertices:=PackedVector3Array()
 var uv:=PackedVector2Array()
 var colors:=PackedColorArray()
 var indices:=PackedInt32Array()
 var map_normal:=(_turn_direction>0)!=reversed
 for i in STRIPS+1:
  var u:=float(i)/STRIPS
  var s:=1.0-0.23*sin(PI*p)*(0.35+0.65*u)
  for y in 2:
   vertices.append(points[2*i+y])
   uv.append(Vector2(u if map_normal else 1.0-u,float(y)))
   colors.append(Color(s,s,s))
 for i in STRIPS:
  var a:=2*i
  # The negative-X start has the opposite winding. Back gets reversed
  # again, so the print is legible after the sheet passes vertical.
  if map_normal:indices.append_array(PackedInt32Array([a,a+2,a+3,a,a+3,a+1]))
  else:indices.append_array(PackedInt32Array([a,a+3,a+2,a,a+1,a+3]))
 var data:Array=[]
 data.resize(Mesh.ARRAY_MAX)
 data[Mesh.ARRAY_VERTEX]=vertices
 data[Mesh.ARRAY_TEX_UV]=uv
 data[Mesh.ARRAY_COLOR]=colors
 data[Mesh.ARRAY_INDEX]=indices
 return data

func flex_leaf(amount:float,vertical_drag:float)->void:
 if _turn_direction==0:return
 var positions:Array[Vector3]=[]
 for i in STRIPS+1:
  var u:=float(i)/STRIPS
  positions.append(_leaf_point(u,0.0,amount,vertical_drag))
  positions.append(_leaf_point(u,1.0,amount,vertical_drag))
 var shape:=ArrayMesh.new()
 shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_leaf_arrays(amount,vertical_drag,false,positions))
 shape.surface_set_material(0,_turn_front)
 shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_leaf_arrays(amount,vertical_drag,true,positions))
 shape.surface_set_material(1,_turn_back)
 turning_leaf.mesh=shape

func page_point(pixel:Vector2)->Vector2:
 var origin:=model.to_local(camera.project_ray_origin(pixel))
 var tip:=model.to_local(camera.project_ray_origin(pixel)+camera.project_ray_normal(pixel)*12.0)
 var ray:=tip-origin
 if absf(ray.z)<0.0001:return Vector2.INF
 var distance:=(SURFACE_Z-origin.z)/ray.z
 if distance<0.0:return Vector2.INF
 var point:=origin+ray*distance
 if absf(point.x-SPINE_X)>LEAF_WIDTH+0.04 or absf(point.y)>LEAF_HEIGHT*0.5+0.03:return Vector2.INF
 return Vector2(point.x,point.y)

func projected_leaf_width()->float:
 var hinge_edge:=camera.unproject_position(model.to_global(Vector3(SPINE_X,0,SURFACE_Z)))
 var fore_edge:=camera.unproject_position(model.to_global(Vector3(SPINE_X+LEAF_WIDTH,0,SURFACE_Z)))
 return maxf(72.0,absf(fore_edge.x-hinge_edge.x))
