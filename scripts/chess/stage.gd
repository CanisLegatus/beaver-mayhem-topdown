extends Node3D
## Local 3D presentation; authoritative moves and positions arrive as UCI + FEN.
const TOP := 1.12
const UNIT := .265
const FILES := "abcdefgh"
const FACES := "res://assets/family/portraits/%02d.png"
var camera:Camera3D
var effects_muted:=false
var _move_tween:Tween
var _pending_capture:Node3D
var _pending_direction:=Vector3.ZERO
var _promotion_node:Node3D
var _launched:Array[RigidBody3D]=[]
var _sounds:Dictionary={}
var _jolt:=0.0
var composition_pan:=0.0
var _impact_time:=0.0
var _impact_duration:=0.0
var _impact_force:=0.0
var _impact_rings:Array[MeshInstance3D]=[]
var _impact_sparks:CPUParticles3D
var _impact_light:OmniLight3D
var _last_move:Node3D
var last_capture_tier:=0
var _last_move_key:=""
var refs:Dictionary={}
var board_root:Node3D
var marks:Node3D
var white_side:=true
const OPPONENTS := [
 [1,"Курортник","#396e66",Vector2(198,133)],
 [4,"Красный платок","#973a2b",Vector2(183,153)],
 [5,"Бродяга","#655d35",Vector2(209,147)],
 [10,"Инженер","#344775",Vector2(201,141)],
 [20,"Маэстро","#4b3657",Vector2(208,100)],
]
var opposition:Node3D
var opponent_level:=-1
var opponent_portrait:Sprite3D
var smoke:Node3D
var wisps:Array[MeshInstance3D]=[]
var elapsed:=0.0
var rank_labels:Array[Label3D]=[]
var file_labels:Array[Label3D]=[]
var lightwood:StandardMaterial3D
var darkwood:StandardMaterial3D
var brass:StandardMaterial3D
var ivory:StandardMaterial3D
var obsidian:StandardMaterial3D

func _material(hex_color:String, roughness:=.6, metal:=0.0)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=Color(hex_color);m.roughness=roughness;m.metallic=metal
 return m

func _mesh(parent:Node3D, model:Mesh, p:Vector3, mat:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new()
 n.mesh=model;n.material_override=mat
 parent.add_child(n);n.position=p
 return n

func _box(parent:Node3D,p:Vector3,dim:Vector3,mat:Material)->MeshInstance3D:
 var box:=BoxMesh.new();box.size=dim
 return _mesh(parent,box,p,mat)

func _lathe(parent:Node3D,p:Vector3,height:float,bottom:float,top:float,mat:Material)->MeshInstance3D:
 var cylinder:=CylinderMesh.new()
 cylinder.height=height;cylinder.bottom_radius=bottom;cylinder.top_radius=top
 cylinder.radial_segments=16;cylinder.rings=0
 return _mesh(parent,cylinder,p,mat)

func _ellipsoid(parent:Node3D,p:Vector3,r:float,h:float,mat:Material)->MeshInstance3D:
 var sphere:=SphereMesh.new()
 sphere.radius=r;sphere.height=h
 sphere.radial_segments=16;sphere.rings=8
 return _mesh(parent,sphere,p,mat)

func _lamp(p:Vector3,towards:Vector3,tint:Color,energy:float,angle:float)->void:
 var l:=SpotLight3D.new()
 add_child(l);l.position=p;l.look_at(towards)
 l.light_color=tint;l.light_energy=energy;l.spot_range=9.0;l.spot_angle=angle
 l.shadow_enabled=true;l.shadow_bias=.1

func setup(color:String="white")->void:
 white_side=color!="black"
 lightwood=_material("#bc9160")
 darkwood=_material("#402620")
 brass=_material("#c19750",.3,.5)
 ivory=_material("#ede0c1",.29)
 obsidian=_material("#212d30",.28)
 var world:=WorldEnvironment.new()
 var env:=Environment.new()
 env.background_mode=Environment.BG_COLOR;env.background_color=Color("#151522")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("#a1b5d3");env.ambient_light_energy=.39
 world.environment=env
 add_child(world)
 _room()
 set_opponent(0)
 _lamp(Vector3(-2,3.8,1.4),Vector3(0,1.0,-.8),Color("#ffe0ae"),2.45,47)
 _lamp(Vector3(2.4,2.4,-2.5),Vector3(0,1,-1.0),Color("#789cca"),1.35,52)
 camera=Camera3D.new()
 camera.fov=49.0;camera.near=.04
 add_child(camera)
 camera.position=Vector3(0,2.78,2.89)
 camera.look_at(Vector3(0,1.42,-.22))
 camera.current=true
 var ears:=AudioListener3D.new();camera.add_child(ears);ears.make_current()
 get_viewport().audio_listener_enable_3d=true
 _setup_impacts()

func set_side(color:String)->void:
 var next_white:=color!="black"
 if white_side==next_white:return
 _finish_presentation(true)
 if is_instance_valid(_last_move):mark_last("")
 white_side=next_white
 for node:Node3D in refs.values():
  node.hide();node.queue_free()
 refs.clear()
 mark("",[])
 for i in range(file_labels.size()):
  file_labels[i].text=FILES[i if white_side else 7-i]
  rank_labels[i].text=str(8-i if white_side else i+1)

func _room()->void:
 var plaster:=_material("#485553")
 var floor:=_material("#48342b")
 _box(self,Vector3(0,-.13,0),Vector3(9,.22,9),floor)
 for x in range(-10,11):
  var plank:=_box(self,Vector3(float(x)*.40,0,0),Vector3(.391,.027,8.0),_material("#604837" if x%3==0 else "#553d31"))
  if x%2==0:plank.position.z=.06
 _box(self,Vector3(0,1.78,-3.1),Vector3(8.7,3.56,.19),plaster)
 _box(self,Vector3(-3.8,1.7,-.3),Vector3(.19,3.4,5.7),plaster)
 _box(self,Vector3(3.8,1.7,-.3),Vector3(.19,3.4,5.7),plaster)
 _box(self,Vector3(0,.41,-2.98),Vector3(8,.81,.11),darkwood)
 for i in range(-7,8):
  _box(self,Vector3(float(i)*.56,.42,-2.9),Vector3(.041,.81,.04),lightwood)
 var window_glass:=_material("#192b45")
 window_glass.emission_enabled=true;window_glass.emission=Color("#283c56")
 _box(self,Vector3(-1.9,2.09,-2.94),Vector3(1.56,1.63,.045),window_glass)
 for x in [-2.7,-1.9,-1.1]:
  _box(self,Vector3(x,2.09,-2.88),Vector3(.07,1.72,.10),darkwood)
 for y in [1.24,2.10,2.94]:
  _box(self,Vector3(-1.9,y,-2.88),Vector3(1.65,.07,.10),darkwood)
 for i in range(10):
  var x:float=1.44+float(i)*.135
  var h:float=.32+float(i%3)*.06
  var shade:=_material(["#72513c","#775044","#4d5a48","#777148"][i%4])
  _box(self,Vector3(x,1.42+h*.5,-2.72),Vector3(.103,h,.18),shade)
  _box(self,Vector3(x,1.45,-2.618),Vector3(.085,.021,.006),brass)
 _box(self,Vector3(2.1,1.42,-2.74),Vector3(1.62,.08,.42),darkwood)
 _box(self,Vector3(0,.02,.1),Vector3(3.98,.024,3.40),_material("#552e31"))
 var amber:=_material("#ffc776")
 amber.emission_enabled=true;amber.emission=Color("#ffb650")
 _box(self,Vector3(2.40,.89,-2.61),Vector3(.72,.07,.63),darkwood)
 _lathe(self,Vector3(2.40,.98,-2.64),.12,.17,.10,brass)
 _lathe(self,Vector3(2.40,1.28,-2.64),.48,.028,.028,brass)
 _lathe(self,Vector3(2.40,1.57,-2.64),.34,.27,.15,amber)
 var lamp:=OmniLight3D.new()
 add_child(lamp);lamp.position=Vector3(2.40,1.46,-2.49)
 lamp.light_color=Color("#ffd19a");lamp.light_energy=.78;lamp.omni_range=2.2
 for x in [-1.85,1.85]:
  _box(self,Vector3(x,.038,.1),Vector3(.035,.008,3.29),brass)
 for z in [-1.50,1.70]:
  _box(self,Vector3(0,.038,z),Vector3(3.73,.008,.035),brass)
 for x in [-1.02,1.02]:
  for z in [-1.03,1.03]:
   _lathe(self,Vector3(x,.53,z),1.01,.087,.12,darkwood)
   _lathe(self,Vector3(x,.16,z),.065,.105,.105,brass)
 _box(self,Vector3(0,1.015,0),Vector3(2.77,.16,2.77),darkwood)
 _box(self,Vector3(0,1.100,0),Vector3(2.81,.041,2.81),lightwood)
 _box(self,Vector3(0,TOP-.005,0),Vector3(2.30,.044,2.30),brass)
 _box(self,Vector3(0,TOP+.006,0),Vector3(2.25,.04,2.25),darkwood)
 var tiles:=[_material("#dbb989",.74),_material("#536365",.76)]
 for row in range(8):
  for col in range(8):
   _box(self,Vector3((col-3.5)*UNIT,TOP+.027,(row-3.5)*UNIT),Vector3(UNIT-.002,.014,UNIT-.002),tiles[(row+col)%2])
 board_root=Node3D.new();add_child(board_root)
 marks=Node3D.new();add_child(marks)
 _last_move=Node3D.new();add_child(_last_move)
 for f in range(8):
  var file_label:=Label3D.new()
  file_label.text=FILES[f] if white_side else FILES[7-f]
  file_label.modulate=Color("#dec28e");file_label.font_size=36;file_label.pixel_size=.00175
  add_child(file_label);file_label.position=Vector3((f-3.5)*UNIT,TOP+.030,1.088)
  file_label.rotation_degrees.x=-90.0
  file_labels.append(file_label)
  var rank_label:=Label3D.new()
  rank_label.text=str(8-f if white_side else 1+f)
  rank_label.modulate=Color("#dec28e");rank_label.font_size=36;rank_label.pixel_size=.00175
  add_child(rank_label);rank_label.position=Vector3(-1.088,TOP+.030,(f-3.5)*UNIT)
  rank_label.rotation_degrees.x=-90.0
  rank_labels.append(rank_label)

func opponent_name()->String:
 return OPPONENTS[maxi(0,opponent_level)][1]

func set_opponent(level_index:int)->void:
 var chosen:=clampi(level_index,0,OPPONENTS.size()-1)
 if chosen==opponent_level:return
 opponent_level=chosen
 if is_instance_valid(opposition):
  remove_child(opposition)
  opposition.queue_free()
 wisps.clear()
 opposition=Node3D.new();opposition.name="Opponent";add_child(opposition)
 var profile:Array=OPPONENTS[chosen]
 var cloth:=_material(profile[2])
 var fur:=_material("#925537")
 var coal:=_material("#241b18")
 var ember:=_material("#ec4923")
 ember.emission_enabled=true;ember.emission=Color("#f2451a");ember.emission_energy_multiplier=2.6
 for x in [-.42,.42]:
  for z in [-2.18,-1.53]:
   _box(opposition,Vector3(x,.36,z),Vector3(.10,.68,.095),darkwood)
 _box(opposition,Vector3(0,.70,-1.86),Vector3(.96,.11,.73),darkwood)
 _box(opposition,Vector3(0,1.16,-2.18),Vector3(1.02,.92,.16),darkwood)
 for x in [-.27,.31]:
  var arm:=_ellipsoid(opposition,Vector3(x,1.18,-1.23),.065,.40,cloth)
  arm.rotation_degrees.x=75
  _ellipsoid(opposition,Vector3(x,1.182,-1.06),.078,.10,fur)
 var face:=Sprite3D.new()
 face.texture=load(FACES % int(profile[0]))
 if not face.texture:face.texture=load("res://assets/family/sprites/%02d.png" % int(profile[0]))
 if face.texture:
  face.pixel_size=1.53/maxf(face.texture.get_width(),face.texture.get_height())
  face.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
  face.alpha_scissor_threshold=.4
  opposition.add_child(face);face.position=Vector3(-.05,1.465,-1.74);face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  face.rotation_degrees.x=-9
 else:
  _ellipsoid(opposition,Vector3(0,1.82,-1.76),.34,.66,fur)
 opponent_portrait=face
 var mouth:=Vector3(.195,1.68,-1.699)
 if face.texture:
  var offset:Vector2=(profile[3] as Vector2)-face.texture.get_size()*.5
  mouth=face.transform*Vector3(offset.x*face.pixel_size,-offset.y*face.pixel_size,.017)
 var cigarette:=_lathe(opposition,mouth+Vector3(.07,-.023,.074),.20,.013,.013,ivory)
 cigarette.rotation_degrees=Vector3(61,0,-46)
 _ellipsoid(opposition,mouth+Vector3(.13,-.049,.135),.015,.026,coal)
 _ellipsoid(opposition,mouth+Vector3(.14,-.051,.146),.010,.020,ember)
 smoke=Node3D.new();opposition.add_child(smoke)
 smoke.position=mouth+Vector3(.14,-.046,.146)
 var haze:=Shader.new()
 haze.code="""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float opacity = 0.1;
void fragment() {
 float r = length(UV*2.0-1.0);
 float rv = sin(UV.x*31.0+UV.y*26.0)*cos(UV.y*35.0)*0.13+0.87;
 ALBEDO = vec3(0.78,0.82,0.82);
 ALPHA = opacity * rv * pow(max(0.0,1.0-r),1.7);
}
"""
 for i in range(16):
  var puff:=QuadMesh.new();puff.size=Vector2.ONE*.20; puff.orientation=PlaneMesh.FACE_Z
  var mat:=ShaderMaterial.new();mat.shader=haze
  var w:=_mesh(smoke,puff,Vector3.ZERO,mat)
  w.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  wisps.append(w)

func _process(dt:float)->void:
 elapsed+=dt
 if is_instance_valid(camera) and _impact_time<=0.0:camera.h_offset=composition_pan
 if _impact_time>0.0:
  _impact_time=maxf(0.0,_impact_time-dt)
  var progress:=1.0-_impact_time/_impact_duration
  var fade:=1.0-progress
  _jolt=_impact_force*fade*fade
  camera.h_offset=composition_pan+sin(progress*TAU*3.1)*_jolt
  camera.v_offset=cos(progress*TAU*2.7)*_jolt*.69
  _impact_light.light_energy=_impact_force*23.0*fade*fade
  for i in _impact_rings.size():
   var ring:=_impact_rings[i]
   if not ring.visible:continue
   if progress>=1.0:ring.hide();continue
   var radius:=.52+progress*(1.60+_impact_force*15.0)*(1.0+float(i)*.27)
   ring.scale=Vector3(radius,.25,radius)
   var mat:=ring.material_override as StandardMaterial3D
   mat.albedo_color.a=fade*fade*(.68 if i==0 else .42)
 for i in range(wisps.size()):
  var life:=fposmod(elapsed*.42+float(i)/wisps.size(),1.0)
  var w:=wisps[i]
  var n:=float(i)*2.71
  w.position=Vector3(life*.18+sin(life*7+n)*life*.10,life*.72,sin(life*8+n)*life*.07)
  w.rotation.z=life*.8+n
  w.scale=Vector3.ONE*(.36+3.1*life)
  (w.material_override as ShaderMaterial).set_shader_parameter("opacity",sin(PI*life)*.43)

func _point(square:String)->Vector3:
 var f:=FILES.find(square.substr(0,1))
 var rank:=square.substr(1,1).to_int()
 var z:=4.5-rank
 var x:=f-3.5
 return Vector3(x if white_side else -x,0.0,z if white_side else -z)*UNIT+Vector3(0,TOP+.035,0)

func square_at(viewport_pixel:Vector2)->String:
 if not is_instance_valid(camera):return ""
 var ray:=camera.project_ray_normal(viewport_pixel)
 var start:=camera.project_ray_origin(viewport_pixel)
 var point=Plane(Vector3.UP,TOP+.035).intersects_ray(start,ray)
 if point==null:return ""
 var p:Vector3=point
 var f:=floori(p.x/UNIT+4.0)
 var row:=floori(p.z/UNIT+4.0)
 if f<0 or f>7 or row<0 or row>7:return ""
 return FILES[f if white_side else 7-f]+str(8-row if white_side else row+1)

func _shape_piece(piece:String)->Node3D:
 var n:=Node3D.new()
 board_root.add_child(n);n.set_meta("piece",piece)
 var white:=piece==piece.to_upper()
 var mat:=ivory if white else obsidian
 var ring:=brass if white else lightwood
 var kind:=piece.to_lower()
 var height:float={"p":.126,"n":.183,"b":.21,"r":.173,"q":.232,"k":.259}.get(kind,.14)
 _lathe(n,Vector3(0,.014,0),.028,.084,.077,mat)
 _lathe(n,Vector3(0,.030,0),.012,.076,.073,ring)
 _lathe(n,Vector3(0,(height+.043)*.5,0),height-.043,.063,.029,mat)
 _lathe(n,Vector3(0,height-.013,0),.023,.046,.054,mat)
 match kind:
  "p":
   _ellipsoid(n,Vector3(0,height+.015,0),.040,.072,mat)
  "n":
   var neck:=_ellipsoid(n,Vector3(0,height+.018,0),.043,.096,mat)
   neck.rotation_degrees.x=25.0
   var head:=_box(n,Vector3(0,height+.060,.026),Vector3(.068,.063,.112),mat)
   head.rotation_degrees.x=-19.0
   for x in [-.019,.019]:
    _box(n,Vector3(x,height+.100,-.01),Vector3(.016,.040,.021),mat)
  "r":
   _lathe(n,Vector3(0,height+.016,0),.042,.057,.061,mat)
   for i in range(6):
    var a:=TAU*i/6.0
    var c:=_box(n,Vector3(cos(a)*.047,height+.046,sin(a)*.047),Vector3(.030,.027,.026),mat)
    c.rotation.y=-a
  "b":
   var hat:=_ellipsoid(n,Vector3(0,height+.043,0),.042,.103,mat)
   hat.rotation_degrees.z=-12.0
   _ellipsoid(n,Vector3(-.011,height+.101,0),.014,.028,ring)
  "q":
   _lathe(n,Vector3(0,height+.020,0),.050,.036,.059,mat)
   for i in range(6):
    var a:=TAU*i/6.0
    _ellipsoid(n,Vector3(cos(a)*.050,height+.055,sin(a)*.050),.014,.036,ring)
   _ellipsoid(n,Vector3(0,height+.066,0),.021,.050,mat)
  "k":
   _lathe(n,Vector3(0,height+.012,0),.039,.042,.054,mat)
   _box(n,Vector3(0,height+.067,0),Vector3(.024,.091,.026),ring)
   _box(n,Vector3(0,height+.080,0),Vector3(.086,.024,.027),ring)
 return n

func set_board(fen:String,last_move:String="",shown_move:String="")->void:
 if not is_instance_valid(board_root):return
 var wanted:Dictionary={}
 var field:=fen.get_slice(" ",0).split("/")
 if field.size()!=8:return
 for row in range(8):
  var col:=0
  for c:String in field[row]:
   if c.is_valid_int():
    col+=c.to_int()
   elif col<8:
    wanted[FILES[col]+str(8-row)]=c;col+=1
 _finish_presentation(last_move.is_empty())
 var next:Dictionary={}
 if last_move.length()>=4:
  var from:=last_move.substr(0,2)
  var to:=last_move.substr(2,2)
  if refs.has(from) and wanted.has(to):
   var moved:Node3D=refs[from]
   var piece:String=moved.get_meta("piece")
   var target:=to
   # At FEN reconciliation time the en-passant pawn still occupies its old rank.
   if not refs.has(to) and piece.to_lower()=="p" and from[0]!=to[0]:
    var side_square:=to[0]+from[1]
    if refs.has(side_square) and not wanted.has(side_square):target=side_square
   var victim:Node3D=refs.get(target)
   if is_instance_valid(victim) and victim.get_meta("piece")!=piece:
    refs.erase(target)
    _pending_capture=victim
   else:victim=null
   refs.erase(from)
   var goal:=_point(to)
   moved.set_meta("goal",goal)
   next[to]=moved
   _move_tween=create_tween()
   var direction:=moved.position.direction_to(goal)
   if is_instance_valid(victim):
    direction=moved.position.direction_to(victim.position)
    _pending_direction=direction
    var approach:=moved.position.lerp(victim.position,.64)+Vector3.UP*.105
    var contact:=victim.position-direction*.145+Vector3.UP*.02
    _move_tween.tween_property(moved,"position",approach,.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
    _move_tween.tween_property(moved,"position",contact,.085).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
    _move_tween.tween_callback(_launch_capture.bind(victim,direction))
    _move_tween.tween_property(moved,"position",goal,.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
   else:
    _move_tween.tween_property(moved,"position",moved.position.lerp(goal,.47)+Vector3.UP*.09,.11)
    _move_tween.tween_property(moved,"position",goal,.13).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
    _move_tween.tween_callback(_play_impact.bind("move",goal))
   if piece!=wanted[to]:
    _promotion_node=moved
    var promoted:=_shape_piece(wanted[to])
    promoted.position=goal
    promoted.hide()
    next[to]=promoted
    _move_tween.tween_callback(_show_promotion.bind(promoted))
 for square:String in wanted:
  if next.has(square):continue
  if refs.has(square) and refs[square].get_meta("piece")==wanted[square]:
   next[square]=refs[square];refs.erase(square)
  else:
   var p:=_shape_piece(wanted[square]);p.position=_point(square)
   next[square]=p
 for orphan:Node3D in refs.values():
  orphan.hide();orphan.queue_free()
 refs=next
 mark_last(last_move if not last_move.is_empty() else shown_move)

func _show_promotion(promoted:Node3D)->void:
 if is_instance_valid(_promotion_node):_promotion_node.queue_free();_promotion_node=null
 if is_instance_valid(promoted):promoted.show()

func _finish_presentation(clear_bodies:bool)->void:
 if _move_tween!=null:_move_tween.kill();_move_tween=null
 if is_instance_valid(_pending_capture):
  if clear_bodies:_pending_capture.queue_free();_pending_capture=null
  else:_launch_capture(_pending_capture,_pending_direction)
 if is_instance_valid(_promotion_node):_promotion_node.queue_free();_promotion_node=null
 for node:Node3D in refs.values():
  if node.has_meta("goal"):node.position=node.get_meta("goal")
  node.show()
 if clear_bodies:
  _clear_impact()
  for body:RigidBody3D in _launched:
   if is_instance_valid(body):body.queue_free()
  _launched.clear()

func _setup_impacts()->void:
 # Isolate incidental physics from the playable model and camera ray.
 for spec:Array in [[Vector3(0,1.10,0),Vector3(2.81,.10,2.81)],[Vector3(0,-.05,0),Vector3(9,.10,9)]]:
  var surface:=StaticBody3D.new()
  surface.collision_layer=2;surface.collision_mask=0
  add_child(surface);surface.position=spec[0]
  var shape:=BoxShape3D.new();shape.size=spec[1]
  var collider:=CollisionShape3D.new()
  collider.shape=shape;surface.add_child(collider)
 for kind:String in ["move","strike","strike_major","bounce"]:
  var player:=AudioStreamPlayer3D.new()
  player.stream=_synth(kind);player.max_polyphony=2;player.unit_size=3.0
  player.bus=&"SFX" if AudioServer.get_bus_index(&"SFX")>=0 else &"Master"
  add_child(player);_sounds[kind]=player
 for i in 2:
  var rim:=TorusMesh.new();rim.inner_radius=.14+float(i)*.087;rim.outer_radius=rim.inner_radius+.018
  rim.rings=32;rim.ring_segments=6
  var glaze:=_material("#fdb249")
  glaze.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  glaze.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
  var ring:=_mesh(self,rim,Vector3.ZERO,glaze)
  ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  ring.hide();_impact_rings.append(ring)
 _impact_sparks=CPUParticles3D.new();add_child(_impact_sparks)
 _impact_sparks.emitting=false;_impact_sparks.one_shot=true;_impact_sparks.explosiveness=1.0
 _impact_sparks.lifetime=.35;_impact_sparks.local_coords=false;_impact_sparks.gravity=Vector3.DOWN*4.4
 _impact_sparks.spread=78.;_impact_sparks.initial_velocity_min=.6;_impact_sparks.initial_velocity_max=2.2
 _impact_sparks.angular_velocity_min=-155.;_impact_sparks.angular_velocity_max=155.
 var chip:=BoxMesh.new();chip.size=Vector3(.013,.009,.023)
 var paint:=_material("#ffe2a2");paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 chip.material=paint;_impact_sparks.mesh=chip
 var tint:=Gradient.new();tint.colors=PackedColorArray([Color("#fff3b1"),Color("#fd9d4c"),Color(0.5,.20,.06,0.0)])
 tint.offsets=PackedFloat32Array([0.0,.37,1.0]);_impact_sparks.color_ramp=tint
 _impact_light=OmniLight3D.new();_impact_light.light_color=Color("#f5bc78")
 _impact_light.omni_range=.85;_impact_light.light_energy=0.0;add_child(_impact_light)

func _synth(kind:String)->AudioStreamWAV:
 # Original procedural resonances: quick carved-piece clicks and lower wooden thumps.
 var rate:=22050
 var params:Array={"move":[.10,265.0,1700.0,66.0,.22],"strike":[.18,135.0,1120.0,37.0,.72],"strike_major":[.28,89.0,1430.0,27.0,.81],"bounce":[.13,205.0,1880.0,58.0,.34]}[kind]
 var samples:=roundi(rate*float(params[0]))
 var data:=PackedByteArray();data.resize(samples*2)
 var rng:=RandomNumberGenerator.new();rng.seed=3377+kind.hash()%1024
 for i in range(samples):
  var t:=float(i)/rate
  var env:=exp(-t*float(params[3]))*minf(1.0,t/.0013)
  var signal_value:float=(sin(t*TAU*float(params[1]))*.62+sin(t*TAU*float(params[2]))*.35+rng.randf_range(-1,1)*.70*exp(-t*240))*env*float(params[4])
  data.encode_s16(i*2,roundi(clampf(signal_value,-1.0,1.0)*32700))
 var clip:=AudioStreamWAV.new()
 clip.format=AudioStreamWAV.FORMAT_16_BITS;clip.mix_rate=rate;clip.data=data
 return clip

func _play_impact(kind:String,at:Vector3,gain:=0.0,pitch:=1.0)->void:
 if effects_muted or not _sounds.has(kind):return
 var player:AudioStreamPlayer3D=_sounds[kind]
 player.position=at;player.volume_db=gain;player.pitch_scale=pitch;player.play()

func _launch_capture(victim:Node3D,direction:Vector3)->void:
 if not is_instance_valid(victim):return
 _pending_capture=null
 while _launched.size()>=4:
  var old:RigidBody3D=_launched.pop_front()
  if is_instance_valid(old):old.queue_free()
 var body:=RigidBody3D.new()
 body.collision_layer=0;body.collision_mask=2
 body.contact_monitor=true;body.max_contacts_reported=1
 body.mass=.21;body.linear_damp=.28;body.angular_damp=.45
 var mat:=PhysicsMaterial.new();mat.bounce=.26;mat.friction=.54
 body.physics_material_override=mat
 add_child(body)
 var center:=victim.global_position
 var kind:String=victim.get_meta("piece").to_lower()
 var severity:=capture_tier(kind)
 last_capture_tier=severity
 var height:float={"p":.19,"n":.27,"b":.33,"r":.24,"q":.33,"k":.35}.get(kind,.24)
 # Tapered carved pieces leave clearance under their collider when tipped.
 body.global_position=center+Vector3.UP*(height*.5+.030)
 var shape:=CylinderShape3D.new();shape.radius=.075;shape.height=height
 var collider:=CollisionShape3D.new()
 collider.shape=shape;body.add_child(collider)
 victim.reparent(body,true)
 var edge:=center;edge.y=0.0
 var sideways:Vector3=Vector3.RIGHT if absf(center.x)>=absf(center.z) else Vector3.BACK
 if edge.dot(sideways)<0.0:sideways=-sideways
 var out:Vector3=(direction*.64+sideways*.86).normalized()
 var force:float=[2.5,3.55,4.35,5.25][severity]
 var lift:float=[1.90,2.50,2.95,3.45][severity]
 body.linear_velocity=out*force+Vector3.UP*lift
 body.angular_velocity=Vector3.UP.cross(out)*(9.5+severity*2.6)+Vector3.UP*(2.5+severity*1.35)
 body.body_entered.connect(func(_surface:Node):
  if is_instance_valid(body):_play_impact("bounce",body.position,-4.0+severity*1.5,1.08-severity*.065)
 , CONNECT_DEFERRED|CONNECT_ONE_SHOT)
 _launched.append(body)
 _burst(center,out,severity)
 _play_impact("strike_major" if severity>=2 else "strike",center,-5.0+severity*1.35,1.12-.065*severity)
 create_tween().tween_callback(func():
  _launched.erase(body)
  if is_instance_valid(body):body.queue_free()
 ).set_delay(2.25)

static func capture_tier(kind:String)->int:
 return int({"p":0,"n":1,"b":1,"r":2,"q":3}.get(kind.to_lower(),0))

func _clear_impact()->void:
 _impact_time=0.0;_jolt=0.0
 if is_instance_valid(camera):camera.h_offset=0.0;camera.v_offset=0.0
 if is_instance_valid(_impact_sparks):_impact_sparks.emitting=false
 if is_instance_valid(_impact_light):_impact_light.light_energy=0.0
 for ring in _impact_rings:ring.hide()

func _burst(at:Vector3,out:Vector3,tier:int)->void:
 _impact_force=[.020,.035,.057,.086][tier]
 _impact_duration=[.21,.29,.36,.44][tier]
 _impact_time=_impact_duration
 _impact_light.global_position=at+Vector3.UP*.13
 for i in _impact_rings.size():
  var ring:=_impact_rings[i]
  ring.global_position=at+Vector3.UP*(.011+float(i)*.003)
  ring.visible=i==0 or tier>=2
  ring.scale=Vector3(.52,.25,.52)
  var mat:=ring.material_override as StandardMaterial3D
  mat.albedo_color=Color("#ffd088" if tier<2 else "#ffab63")
 _impact_sparks.global_position=at+Vector3.UP*.063
 _impact_sparks.amount=[8,15,22,32][tier]
 _impact_sparks.lifetime=.31+tier*.065
 _impact_sparks.direction=(out*.65+Vector3.UP*.65).normalized()
 _impact_sparks.initial_velocity_max=1.75+tier*.55
 _impact_sparks.restart()
 _impact_sparks.emitting=true

func mark_last(move:String)->void:
 if _last_move_key==move and not move.is_empty():return
 _last_move_key=move
 for child in _last_move.get_children():child.hide();child.queue_free()
 if move.length()<4:return
 var mat:=_material("#cb8846")
 mat.emission_enabled=true;mat.emission=Color("#714522")
 for square in [move.substr(0,2),move.substr(2,2)]:
  var p:=_point(square)+Vector3.UP*.005
  for sign_:float in [-1.0,1.0]:
   _box(_last_move,p+Vector3(sign_*.118,0,0),Vector3(.011,.005,.24),mat)

func mark(square:String,targets:Array[String])->void:
 if not is_instance_valid(marks):return
 for child in marks.get_children():
  child.hide();child.queue_free()
 var selected:=_material("#dc9c40")
 selected.emission_enabled=true;selected.emission=Color("#7d4415")
 var legal:=_material("#5acf9f")
 legal.emission_enabled=true;legal.emission=Color("#267750")
 if square.length()==2:
  var p:=_point(square)+Vector3.UP*.008
  for s in [-1,1]:
   _box(marks,p+Vector3(s*.121,0,0),Vector3(.018,.009,.246),selected)
   _box(marks,p+Vector3(0,0,s*.121),Vector3(.246,.009,.018),selected)
 for target in targets:
  if target.length()==2:
   _lathe(marks,_point(target)+Vector3.UP*.010,.008,.031,.031,legal)
