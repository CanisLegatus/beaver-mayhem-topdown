extends Node3D
## Presentation of true table positions only. This stage never advances or corrects the solver.
const W := .875
const L := 1.750
const BALL := .034
const CLOTH := .865
const STROKE_CONTACT := .19
const SPECTATOR_LAYER := 2
const RIVAL_HOME := Vector2(-.72,-2.16)
const RIVAL_RETREATS := [Vector2(-1.65,-3.03),Vector2(1.65,-3.03)]
const POCKETS := [Vector2(-.900,-1.775),Vector2(.900,-1.775),Vector2(-.910,0),Vector2(.910,0),Vector2(-.900,1.775),Vector2(.900,1.775)]
var camera:Camera3D
var player:CharacterBody3D
var address_camera:Camera3D
var table_camera:Camera3D
var overhead_active:=false
var guide:Node3D
var guide_markers:Array[Node3D]=[]
var contact_markers:Array[Node3D]=[]
var ghost:MeshInstance3D
var guide_cache:=[]
var last_contact:=Vector2.INF
var carry:Node3D
var cue:Node3D
var balls:= {}
var ball_sleep:= {}
var materials:= {}
var sounds:= {}
var wood:ImageTexture
var felt:ImageTexture
var balls_root:Node3D
var yaw:=0.0
var pitch:=-.27
var address:=false
var cue_active:=false
var cue_ball:=Vector2.ZERO
var cue_direction:=Vector2.UP
var cue_draw:=0.0
var stroke_offset:=0.0
var stroke_tween:Tween
var power_cached:=0.0
var cloth_mat:StandardMaterial3D

func _ready() -> void:
 _textures()
 _lighting()
 _building()
 _table()
 _player()
 _audio()
 _build_guide()
 balls_root=Node3D.new()
 add_child(balls_root)

func _textures() -> void:
 var noise:=FastNoiseLite.new()
 noise.seed=11
 noise.frequency=.063
 var grain:=Image.create(96,96,false,Image.FORMAT_RGBA8)
 var weave:=Image.create(32,32,false,Image.FORMAT_RGBA8)
 for y in 96:
  for x in 96:
   var n:=noise.get_noise_2d(float(x)*.20,float(y)*3.2)
   var shade:=clampf(.91+.14*n+.036*sin(float(y)*1.5+5.0*n),.71,1.0)
   grain.set_pixel(x,y,Color(shade,shade,shade))
 for y in 32:
  for x in 32:
   var shade:=clampf(.92+.047*sin(float(x)*2.1)*cos(float(y)*2.2)+noise.get_noise_2d(float(x)*8.,float(y)*8.)*.039,.81,1.)
   weave.set_pixel(x,y,Color(shade,shade,shade))
 grain.generate_mipmaps();weave.generate_mipmaps()
 wood=ImageTexture.create_from_image(grain)
 felt=ImageTexture.create_from_image(weave)
 cloth_mat=_mat("1e614d","felt",0.,.88)
 cloth_mat.uv1_scale=Vector3(26,26,26)

func _mat(c:String, finish:="", metal:=0., rough:=.72) -> StandardMaterial3D:
 var k:="%s/%s/%s/%s"%[c,finish,metal,rough]
 if not materials.has(k):
  var m:=StandardMaterial3D.new()
  m.albedo_color=Color(c)
  m.metallic=metal;m.roughness=rough
  if finish=="wood":m.albedo_texture=wood
  if finish=="felt":m.albedo_texture=felt
  if finish=="emit":
   m.emission_enabled=true;m.emission=Color(c);m.emission_energy_multiplier=.72
  materials[k]=m
 return materials[k]

func _mesh(parent:Node3D, shape:Mesh, pos:Vector3, mat:Material) -> MeshInstance3D:
 var node:=MeshInstance3D.new()
 node.mesh=shape;node.material_override=mat;node.position=pos
 parent.add_child(node)
 return node

func _box(p:Vector3,s:Vector3,c:String,finish:="",parent:Node3D=null) -> MeshInstance3D:
 var m:=BoxMesh.new();m.size=s
 return _mesh(self if parent==null else parent,m,p,_mat(c,finish))

func _cyl(p:Vector3,r:float,h:float,c:String,parent:Node3D=null,top:=-1.,metal:=0.,rough:=.65) -> MeshInstance3D:
 var m:=CylinderMesh.new()
 m.bottom_radius=r;m.top_radius=r if top<0. else top;m.height=h;m.radial_segments=24;m.rings=1
 return _mesh(self if parent==null else parent,m,p,_mat(c,"",metal,rough))

func _block(p:Vector3,s:Vector3) -> void:
 var solid:=StaticBody3D.new()
 solid.position=p
 var col:=CollisionShape3D.new()
 var shape:=BoxShape3D.new();shape.size=s
 col.shape=shape;solid.add_child(col);add_child(solid)

func _lighting() -> void:
 var world:=WorldEnvironment.new()
 var environment:=Environment.new()
 environment.background_mode=Environment.BG_COLOR;environment.background_color=Color("281a19")
 environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 environment.ambient_light_color=Color("dcc9d6");environment.ambient_light_energy=.48
 environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
 world.environment=environment;add_child(world)
 var sun:=DirectionalLight3D.new()
 sun.rotation_degrees=Vector3(-61,-21,-15);sun.light_color=Color("edc298")
 sun.light_energy=.34;sun.shadow_enabled=not OS.has_feature("mobile")
 add_child(sun)
 for z:float in [-1.03,0.,1.03]:
  var bronze:=_cyl(Vector3(0,2.52,z),.32,.19,"3e231d",null,.19,.61,.41)
  var interior:=_cyl(Vector3(0,2.431,z),.278,.018,"ffebc1")
  interior.material_override=_mat("ffebc1","emit")
  _cyl(Vector3(0,2.79,z),.021,.39,"967046",null,-1.,.53,.39)
  bronze.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  var light:=OmniLight3D.new()
  light.position=Vector3(0,2.38,z)
  light.omni_range=3.10;light.omni_attenuation=1.28
  light.light_color=Color("ffe5b5");light.light_energy=.94
  if absf(z)<.1:light.shadow_enabled=true
  add_child(light)
 var window:=OmniLight3D.new()
 window.position=Vector3(-2.44,1.99,1.32)
 window.omni_range=4.;window.light_color=Color("9fb3d8");window.light_energy=.45
 add_child(window)

func _building() -> void:
 _box(Vector3(0,-.083,0),Vector3(5.80,.165,7.40),"493021","wood")
 _block(Vector3(0,-.12,0),Vector3(5.75,.24,7.4))
 var shades:=["71513e","684733","614431","77523a","714b37","644636","765a43"]
 for i in 18:
  var x:=-2.72+i*.32
  for j in 4:
   var length:=1.82 if j in [1,2] else 1.80
   var z:=-2.75+j*1.83
   var rect:=_box(Vector3(x,.002,z),Vector3(.311,.008,length),shades[(i*3+j*5)%shades.size()],"wood")
   if (i+j)%3==0:rect.rotate_y(PI)
 _box(Vector3(0,3.04,0),Vector3(5.9,.13,7.5),"674238","wood")
 for sign_:int in [-1,1]:
  var x:=sign_*2.92
  var z:=sign_*3.72
  _box(Vector3(x,1.53,0),Vector3(.17,3.08,7.51),"52343b")
  _box(Vector3(0,1.53,z),Vector3(5.85,3.08,.17),"52343b")
  _block(Vector3(x,1.53,0),Vector3(.17,3.08,7.51))
  _block(Vector3(0,1.53,z),Vector3(5.85,3.08,.17))
  _box(Vector3(x-sign_*.096,.49,0),Vector3(.048,.97,7.52),"523624","wood")
  _box(Vector3(0,.49,z-sign_*.096),Vector3(5.82,.97,.048),"523624","wood")
  _box(Vector3(x-sign_*.12,.97,0),Vector3(.075,.067,7.53),"916545","wood")
  _box(Vector3(0,.97,z-sign_*.12),Vector3(5.84,.067,.075),"916545","wood")
  _box(Vector3(x-sign_*.113,.09,0),Vector3(.071,.13,7.53),"352218","wood")
  _box(Vector3(0,.09,z-sign_*.113),Vector3(5.84,.13,.071),"352218","wood")
  for i in 9:
   _box(Vector3(x-sign_*.133,.52,-3.50+i*.87),Vector3(.047,.69,.059),"956445","wood")
  for i in 7:
   _box(Vector3(-2.67+i*.889,.52,z-sign_*.133),Vector3(.059,.69,.047),"956445","wood")
 # Bench, brass-legged drinks ledge, numbered racks and three framed pool diagrams.
 for side:int in [-1,1]:
  var x:=side*2.48
  _box(Vector3(x,.27,-2.36),Vector3(.64,.52,1.59),"433125","wood")
  _box(Vector3(x,.557,-2.36),Vector3(.62,.19,1.58),"244a40")
  _box(Vector3(x+side*.27,.92,-2.36),Vector3(.17,.61,1.59),"244a40")
  _block(Vector3(x,.4,-2.36),Vector3(.66,.83,1.62))
  for z:float in [-2.79,-2.35,-1.91]:
   _box(Vector3(x,.661,z),Vector3(.56,.008,.018),"826442")
  _box(Vector3(x,.992,2.50),Vector3(.62,.08,.56),"683f25","wood")
  for offset:float in [-.22,.22]:
   _cyl(Vector3(x+offset,.49,2.51),.019,.97,"94754d",null,-1.,.65)
  _cyl(Vector3(x,1.075,2.51),.038,.105,"c09157")
 _box(Vector3(0,1.69,-3.59),Vector3(2.51,.7,.13),"2a292b","wood")
 for i in 3:
  var x:=-.79+float(i)*.79
  _box(Vector3(x,1.72,-3.50),Vector3(.62,.54,.035),"a77a4e","wood")
  _box(Vector3(x,1.72,-3.476),Vector3(.55,.465,.025),"e6ccb2")
  _box(Vector3(x,1.72,-3.458),Vector3(.442,.318,.017),"345245")
  for dots in 4:
   _cyl(Vector3(x-.145*float(dots%2)+.113,1.66+.084*float(dots >> 1),-3.441),.017,.009,"e7dfc9").rotate_x(PI*.5)
 var cue_rack:=Node3D.new()
 cue_rack.position=Vector3(2.76,.10,1.18);cue_rack.rotation.y=-PI*.5
 add_child(cue_rack)
 _box(Vector3(0,.32,0),Vector3(.82,.11,.14),"724523","wood",cue_rack)
 _box(Vector3(0,1.46,0),Vector3(.82,.09,.13),"724523","wood",cue_rack)
 for j in 6:
  _cyl(Vector3(-.33+j*.133,.91,.053),.012,1.2,"bc8e54",cue_rack,.006)
 # Framed frosted-glass window.
 for x_sign:int in [-1,1]:
  var pane_x:=x_sign*2.824
  _box(Vector3(pane_x,1.99,1.35),Vector3(.078,1.03,1.56),"382820","wood")
  _box(Vector3(pane_x-x_sign*.049,1.98,1.35),Vector3(.045,.880,1.39),"607589")
  _box(Vector3(pane_x-x_sign*.076,1.99,1.35),Vector3(.033,.9,.039),"b59164","wood")
  _box(Vector3(pane_x-x_sign*.085,1.99,1.35),Vector3(.028,.044,1.38),"b59164","wood")
  _box(Vector3(pane_x-x_sign*.102,1.497,1.35),Vector3(.16,.047,1.57),"8e6849","wood")

func _table() -> void:
 # The cloth plugs fit the open throats between the actual rails. Ball vertical display is solver-independent.
 _cloth()
 _block(Vector3(0,.51,0),Vector3(W*2+.24,.84,L*2+.24))
 for x_sign:int in [-1,1]:
  for z_sign:int in [-1,1]:
   var p:=Vector3(x_sign*.64,.42,z_sign*1.26)
   _cyl(p,.124,.65,"513322",null,.16,.05)
   _cyl(Vector3(p.x,.115,p.z),.14,.11,"33251b")
   _cyl(Vector3(p.x,.246,p.z),.128,.021,"ac7a4c",null,-1.,.65)
  # Long rails end before the pockets instead of hiding a continuous collider underneath.
  for z_sign:int in [-1,1]:
   var center:=z_sign*(L/2+.011)
   _box(Vector3(x_sign*(W+.057),.791,center),Vector3(.158,.24,1.641),"4d2a1b","wood")
   _box(Vector3(x_sign*(W+.060),.912,center),Vector3(.155,.063,1.641),"6e442a","wood")
   _box(Vector3(x_sign*(W+.006),.899,center),Vector3(.029,.031,1.641),"164a39","felt")
   _box(Vector3(x_sign*(W+.123),.935,center),Vector3(.016,.006,1.641),"c6a066","wood")
   for k in 3:
    var d:=_box(Vector3(x_sign*(W+.073),.948,z_sign*(.388+k*.401)),Vector3(.018,.006,.018),"d6c6a3")
    d.rotation.y=PI/4
 for z_sign:int in [-1,1]:
  _box(Vector3(0,.791,z_sign*(L+.055)),Vector3(1.634,.24,.155),"4d2a1b","wood")
  _box(Vector3(0,.912,z_sign*(L+.058)),Vector3(1.634,.063,.149),"6e442a","wood")
  _box(Vector3(0,.898,z_sign*(L+.006)),Vector3(1.634,.032,.030),"164a39","felt")
  _box(Vector3(0,.939,z_sign*(L+.127)),Vector3(1.634,.009,.012),"c6a066","wood")
  for k:float in [-.4375,0.,.4375]:
   var d:=_box(Vector3(k,.950,z_sign*(L+.088)),Vector3(.018,.006,.018),"d6c6a3")
   d.rotation.y=PI/4
 for p:Vector2 in POCKETS:
  _pocket(p)
 # Minimal baulk marks and centre spot rather than a UI overlay.
 for j in 43:
  _box(Vector3(-.826+j*.0394,CLOTH+.0008,.875),Vector3(.02,.0015,.0029),"649d82")
 for z:float in [-.875,0.,.875]:
  _cyl(Vector3(0,CLOTH+.001,z),.007,.002,"81a897")

func _cloth()->void:
 # Exact visible notches: corner openings are diagonal; each centre opening is flush with the board.
 var rim:=.0509
 var throat:=.041
 var outline:=PackedVector2Array([
  Vector2(-W+rim,-L),Vector2(W-rim,-L),Vector2(W,-L+rim),
  Vector2(W,-throat),Vector2(W-.014,-.029),Vector2(W-.020,0),Vector2(W-.014,.029),Vector2(W,throat),
  Vector2(W,L-rim),Vector2(W-rim,L),Vector2(-W+rim,L),Vector2(-W,L-rim),
  Vector2(-W,throat),Vector2(-W+.014,.029),Vector2(-W+.020,0),Vector2(-W+.014,-.029),Vector2(-W,-throat),
  Vector2(-W,-L+rim)])
 var triangles:=Geometry2D.triangulate_polygon(outline)
 var mesh:=SurfaceTool.new()
 mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
 for index:int in triangles:
  var point:=outline[index]
  mesh.set_normal(Vector3.UP)
  mesh.set_uv(Vector2(point.x/(W*2.)+.5,point.y/(L*2.)+.5))
  mesh.add_vertex(Vector3(point.x,CLOTH,point.y))
 var top:=mesh.commit()
 var mat:=cloth_mat.duplicate() as StandardMaterial3D
 mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 _mesh(self,top,Vector3.ZERO,mat)

func _pocket(p:Vector2) -> void:
 var center:=Vector3(p.x,CLOTH+.010,p.y)
 var torus:=TorusMesh.new();torus.inner_radius=.041;torus.outer_radius=.064
 torus.rings=24;torus.ring_segments=12
 var iron:=_mesh(self,torus,center+Vector3.UP*.027,_mat("2b211c","",.15,.67))
 iron.scale.y=.39
 _cyl(center,.044,.008,"090e0e")
 _cyl(center-Vector3.UP*.093,.061,.16,"362a23")
 _cyl(center-Vector3.UP*.143,.043,.005,"121313")

func _player() -> void:
 player=CharacterBody3D.new();player.position=Vector3(1.46,.86,2.49)
 player.collision_layer=0;player.collision_mask=1;player.floor_snap_length=.14
 add_child(player)
 var collider:=CollisionShape3D.new()
 var capsule:=CapsuleShape3D.new();capsule.height=1.67;capsule.radius=.24
 collider.shape=capsule;player.add_child(collider)
 yaw=.46
 player.rotation.y=yaw
 camera=Camera3D.new();camera.position.y=.79;camera.fov=67;camera.current=true
 camera.rotation.x=pitch;player.add_child(camera)
 address_camera=Camera3D.new();address_camera.fov=56;address_camera.near=.04;add_child(address_camera)
 table_camera=Camera3D.new()
 table_camera.projection=Camera3D.PROJECTION_ORTHOGONAL;table_camera.size=2.69
 table_camera.cull_mask&=~SPECTATOR_LAYER
 add_child(table_camera)
 # Long axis is horizontal on a landscape phone. Orbit is free in the walk view.
 table_camera.look_at_from_position(Vector3(0,2.38,0),Vector3(0,CLOTH,0),Vector3.RIGHT)
 carry=_cue_model(camera);carry.position=Vector3(.23,-.28,-1.47)
 carry.rotation_degrees=Vector3(2.0,12.0,-18.0)
 cue=_cue_model(self);cue.hide()

func _cue_model(parent:Node3D) -> Node3D:
 var n:=Node3D.new();parent.add_child(n)
 var tip:=_cyl(Vector3(0,0,.014),.0064,.029,"84b8c5",n,.0064,.1,.76)
 tip.rotation.x=PI*.5
 for piece:Array in [[.395,.735,.0065,.010,"b68d63"],[.911,.308,.0105,.015,"462a22"],[1.124,.125,.014,.014,"23202c"],[1.195,.017,.016,.016,"c4a276"]]:
  var m:=_cyl(Vector3(0,0,piece[0]),piece[2],piece[1],piece[4],n,piece[3],.09,.49)
  m.rotation.x=PI*.5
 return n

func walk(axis:Vector2, look_delta:Vector2, delta:float) -> void:
 if not is_instance_valid(player) or address:return
 yaw-=look_delta.x*.0042
 pitch=clampf(pitch-look_delta.y*.0042,-1.37,1.09)
 player.rotation.y=yaw;camera.rotation.x=pitch
 var axes:=axis.limit_length()
 var movement:=player.basis*Vector3(axes.x,0,axes.y)
 player.velocity=Vector3(movement.x*2.25,-3.0,movement.z*2.25)
 player.move_and_slide()
 var n:=float(Time.get_ticks_msec())/330.
 carry.position.y=lerpf(carry.position.y,-.28+sin(n*3.0)*.023*axes.length(),minf(delta*11.,1.0))

func view_camera()->Camera3D:
 return table_camera if overhead_active else (address_camera if address else camera)

func aim_point(screen:Vector2)->Vector2:
 var cam:=view_camera()
 if not is_instance_valid(cam):return Vector2.INF
 var ray:=cam.project_ray_normal(screen)
 if ray.y>=-.00001:return Vector2.INF
 var o:=cam.project_ray_origin(screen)
 var t:=(CLOTH+BALL-o.y)/ray.y
 if t<=0.:return Vector2.INF
 var world:=o+ray*t
 return Vector2(world.x,world.z)

func cue_address(ball:Vector2,direction:Vector2,active:bool)->void:
 address=active
 if not address:
  overhead_active=false
  camera.make_current()
  carry.show()
  cue_active=false
  if stroke_tween==null or not stroke_tween.is_running():cue.hide()
  return
 carry.hide()
 if not overhead_active:address_camera.make_current()
 _address_pose(ball,direction)

func overhead(enable:bool)->void:
 overhead_active=enable
 if enable:frame_overhead(.11,.65)
 view_camera().make_current()

func frame_overhead(top:float,bottom:float)->void:
 var dims:=get_viewport().get_visible_rect().size
 if dims.x<=1.0 or dims.y<=1.0:return
 var low:=clampf(top,0.0,.38)
 var high:=clampf(bottom,low+.20,1.0)
 table_camera.size=maxf(2.12/(high-low),4.13/(dims.x/dims.y))
 var origin_x:=table_camera.size*((low+high)*.5-.5)
 table_camera.look_at_from_position(Vector3(origin_x,2.38,0),Vector3(origin_x,CLOTH,0),Vector3.RIGHT)

func _guide_material(c:Color)->StandardMaterial3D:
 var material:=StandardMaterial3D.new()
 material.albedo_color=c
 material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 return material

func _build_guide()->void:
 guide=Node3D.new();add_child(guide)
 var disk:=CylinderMesh.new()
 disk.top_radius=.0065;disk.bottom_radius=disk.top_radius;disk.height=.0018;disk.radial_segments=12
 var near_mat:=_guide_material(Color("#d7f0d7"))
 var object_mat:=_guide_material(Color("#eac18a"))
 for i in 25:
  var dot:=_mesh(guide,disk,Vector3.ZERO,near_mat)
  dot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  guide_markers.append(dot)
 for i in 6:
  var dot:=_mesh(guide,disk,Vector3.ZERO,object_mat)
  dot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  contact_markers.append(dot)
 var ring:=TorusMesh.new()
 ring.inner_radius=BALL-.0025;ring.outer_radius=BALL+.0025
 ring.rings=29;ring.ring_segments=6
 ghost=_mesh(guide,ring,Vector3.ZERO,near_mat)
 ghost.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 guide.hide()

func clear_guide()->void:
 if is_instance_valid(guide):guide.hide()
 guide_cache=[]
 last_contact=Vector2.INF

func show_guide(origin:Vector2,direction:Vector2,rows:Array,cue_id:int)->void:
 if direction.length_squared()<.99 or not is_instance_valid(guide):return
 if guide_cache==[origin,direction,cue_id]:return
 guide_cache=[origin,direction,cue_id]
 guide.show()
 # Geometric first collision, not a predicted pot or bank. The solver is untouched.
 var tx:=((W-BALL)*signf(direction.x)-origin.x)/direction.x if absf(direction.x)>.00001 else INF
 var tz:=((L-BALL)*signf(direction.y)-origin.y)/direction.y if absf(direction.y)>.00001 else INF
 var max_dist:=maxf(.0,minf(tx,tz))
 var collider:=Vector2.INF
 for row:Dictionary in rows:
  if not bool(row.active) or int(row.id)==cue_id:continue
  var pos:Vector2=row.position
  var delta:=pos-origin
  var t:=delta.dot(direction)
  var dist_sq:=delta.length_squared()-t*t
  var sum_r:=BALL*2.0
  if t<=0.0 or dist_sq>=sum_r*sum_r:continue
  var contact:=maxf(0.0,t-sqrt(sum_r*sum_r-maxf(0.0,dist_sq)))
  if contact<max_dist:
   max_dist=contact;collider=pos
 var end:=origin+direction*max_dist
 last_contact=end if collider.is_finite() else Vector2.INF
 ghost.position=Vector3(end.x,CLOTH+.004,end.y)
 ghost.visible=max_dist>.012 and collider.is_finite()
 var dots:=mini(guide_markers.size(),ceili(max_dist/.075))
 for i in guide_markers.size():
  var node:Node3D=guide_markers[i]
  var dist:=.055+float(i)*(max_dist-.055)/float(maxi(1,dots))
  var point:=origin+direction*dist
  node.position=Vector3(point.x,CLOTH+.006,point.y)
  node.visible=i<dots and dist<max_dist
 for i in contact_markers.size():
  var node:Node3D=contact_markers[i]
  var contact_dir:Vector2=(collider-end).normalized() if collider.is_finite() else Vector2.ZERO
  var spot:=collider+contact_dir*(.043+float(i)*.041) if collider.is_finite() else Vector2.ZERO
  node.position=Vector3(spot.x,CLOTH+.006,spot.y)
  node.visible=collider.is_finite() and absf(spot.x)<W and absf(spot.y)<L

func _address_pose(ball:Vector2,direction:Vector2)->void:
 var d:=direction.normalized() if not direction.is_zero_approx() else Vector2.UP
 var eye:=ball-d*.64
 address_camera.position=Vector3(eye.x,CLOTH+.38,eye.y)
 # Aim the camera lower than the cue ray. The active cue ball and tip sit
 # above the bottom controls rather than behind them, even on smaller screens.
 address_camera.look_at(Vector3(ball.x+d.x*.13,CLOTH+.032,ball.y+d.y*.13),Vector3.UP)

func show_cue(ball:Vector2,direction:Vector2,power:float=0.0,enabled:bool=true)->void:
 cue_active=enabled
 cue.visible=enabled or (stroke_tween!=null and stroke_tween.is_running())
 cue_ball=ball
 cue_direction=direction.normalized() if not direction.is_zero_approx() else Vector2.UP
 power_cached=clampf(power,0.,1.)
 cue_draw=.027+.12*power_cached
 _position_cue()
 if address:_address_pose(ball,cue_direction)

func _position_cue()->void:
 var direction:=Vector3(cue_direction.x,0.,cue_direction.y)
 cue.position=Vector3(cue_ball.x,CLOTH+BALL+.001,cue_ball.y)-direction*(BALL+cue_draw+stroke_offset)
 cue.look_at(cue.position+direction,Vector3.UP)

func stroke(power:float=1.0)->void:
 if stroke_tween!=null:stroke_tween.kill()
 cue.show()
 stroke_offset=0.
 var p:=clampf(power,0.,1.)
 stroke_tween=create_tween()
 stroke_tween.tween_method(_stroke_push,0.,-cue_draw,STROKE_CONTACT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
 stroke_tween.tween_method(_stroke_push,-cue_draw,-cue_draw-.028-.025*p,.039)
 stroke_tween.tween_method(_stroke_push,-cue_draw-.028-.025*p,.14,.213).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
 stroke_tween.tween_callback(func():cue.visible=cue_active;stroke_offset=0.;_position_cue())

func _stroke_push(value:float)->void:
 stroke_offset=value
 _position_cue()

func _ball_node(id:int)->Node3D:
 var body:=Node3D.new();balls_root.add_child(body)
 var sphere:=SphereMesh.new();sphere.radius=BALL;sphere.height=BALL*2;sphere.radial_segments=28;sphere.rings=14
 _mesh(body,sphere,Vector3.ZERO,_mat("eadfca" if id!=0 else "bc8750","",.03,.22))
 if id!=0:
  for direction:Vector3 in [Vector3.UP,Vector3.DOWN]:
   var mark:=Label3D.new();body.add_child(mark)
   mark.text=str(id);mark.position=direction*(BALL+.001)
   mark.rotation.x=-PI*.5*direction.y
   mark.font_size=32;mark.outline_size=0;mark.pixel_size=.00031
   mark.modulate=Color("301f1b");mark.alpha_cut=Label3D.ALPHA_CUT_DISCARD
 else:
  var mark:=SphereMesh.new();mark.radius=.004;mark.height=.008;mark.radial_segments=10;mark.rings=4
  _mesh(body,mark,Vector3(0,BALL-.001,0),_mat("9d352e","",0.,.5))
 balls[id]=body
 return body

func sync_balls(rows:Array,delta:float=0.)->void:
 if not is_instance_valid(balls_root):return
 var seen:={}
 for i in rows.size():
  if not rows[i] is Dictionary:continue
  var row:Dictionary=rows[i]
  var id:=int(row.get("id",i))
  var point:Vector2=row.get("position",Vector2.ZERO)
  seen[id]=true
  var b:Node3D=balls.get(id)
  if b==null:b=_ball_node(id)
  if bool(row.get("active",true)):
   ball_sleep.erase(id)
   b.show()
   b.position=Vector3(point.x,CLOTH+BALL,point.y)
   var orientation:Variant=row.get("rotation")
   if orientation is Quaternion:b.quaternion=orientation
  elif b.visible:
   ball_sleep[id]=float(ball_sleep.get(id,0.))+maxf(delta,.003)
   b.position.y=CLOTH+BALL-float(ball_sleep[id])*float(ball_sleep[id])*5.
   if float(ball_sleep[id])>.20:b.hide()
 for id in balls:
  if not seen.has(id):balls[id].hide()

func _audio()->void:
 # Small original synthesised impulse responses; table events remain the solver's.
 for key:String in ["cue","ball","cushion","pocket"]:
  var p:=AudioStreamPlayer3D.new()
  p.max_polyphony=4;p.unit_size=4.2;p.max_distance=10.
  if AudioServer.get_bus_index("SFX")>=0:p.bus=&"SFX"
  var path:="res://assets/billiards/audio/%s.ogg"%key
  p.stream=load(path) if ResourceLoader.exists(path) else _sound(key)
  add_child(p);sounds[key]=p

func _sound(key:String)->AudioStreamWAV:
 var rate:=22050
 var params:Dictionary={"cue":[.08,920.,2350.,54.,.32],"ball":[.09,1850.,3900.,62.,.27],"cushion":[.105,204.,426.,40.,.57],"pocket":[.26,105.,238.,19.,.48]}
 var p:Array=params[key]
 var data:=PackedByteArray()
 var samples:=roundi(rate*float(p[0]))
 data.resize(samples*2)
 var rng:=RandomNumberGenerator.new();rng.seed=248917+key.hash()%10000
 for i in samples:
  var t:=float(i)/rate
  var env:=exp(-t*float(p[3]))*minf(1.,t/.001)
  var value:float=(sin(t*TAU*float(p[1]))*.62+sin(t*TAU*float(p[2]))*.22+rng.randf_range(-1.,1.)*float(p[4])*exp(-t*38.))*env
  if key=="pocket" and t>.073:
   value+=sin(t*TAU*76.)*.48*exp(-(t-.073)*24.)*minf(1.,(t-.073)/.006)
  data.encode_s16(i*2,roundi(clampf(value,-1.,1.)*27586.))
 var wav:=AudioStreamWAV.new()
 wav.format=AudioStreamWAV.FORMAT_16_BITS;wav.mix_rate=rate;wav.data=data
 return wav

var impact_time:float=0.0
const IMPULSE_FLASH_WINDOW=0.082

func impact(kind:String,at:Vector2,strength:float,audible:bool=true)->void:
 var resolved:=kind
 if resolved in ["rail","jaw","bounce"]:resolved="cushion"
 if resolved in ["collision","hit","contact"]:resolved="ball"
 if not sounds.has(resolved) or strength<.025:return
 var normalized:=clampf(strength,0.,1.)
 if audible:
  var p:AudioStreamPlayer3D=sounds[resolved]
  p.position=Vector3(at.x,CLOTH+.02,at.y)
  p.pitch_scale=lerpf(.89,1.18,normalized)
  p.volume_db=-3.0+linear_to_db(maxf(.10,pow(normalized,.54)))
  p.play()
 if resolved not in ["cue","pocket","ball"] or normalized<.58:return
 var now=float(Time.get_ticks_msec())/1000.0
 if now<impact_time+IMPULSE_FLASH_WINDOW:return
 impact_time=now
 # Bounded viewpoint kick. The logical camera and the ball solver do not move.
 var eye:=view_camera()
 if not is_instance_valid(eye):return
 var kick:=.012*normalized if resolved!="pocket" else .019*normalized
 var t:=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
 eye.v_offset=kick
 t.tween_property(eye,"v_offset",0.0,.12)

var opponent:Sprite3D
var opponent_id:=-1
var opponent_enabled:=false
var opponent_stride:=0.0
func set_opponent(look_id:int,active:bool=true)->void:
 if not is_instance_valid(opponent):
  opponent=Sprite3D.new()
  opponent.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
  opponent.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
  opponent.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
  opponent.shaded=false
  opponent.layers=SPECTATOR_LAYER
  opponent.position=Vector3(RIVAL_HOME.x,.89,RIVAL_HOME.y)
  add_child(opponent)
 if look_id!=opponent_id:
  var path:="res://assets/family/portraits/%02d.png"%clampi(look_id,1,27)
  if ResourceLoader.exists(path):
   opponent.texture=load(path)
   opponent.pixel_size=1.77/maxf(1.0,opponent.texture.get_height())
  opponent_id=look_id
 opponent_enabled=active
 opponent.visible=active and opponent.texture!=null

func _sight_distance(point:Vector2, eye:Vector2, aim_target:Vector2)->float:
 return point.distance_to(Geometry2D.get_closest_point_to_segment(point,eye,aim_target))

func update_opponent_stance(dt:float,player_turn:bool)->void:
 if not is_instance_valid(opponent) or not opponent_enabled:return
 # All retreat positions share the clear rear aisle, beyond the rails.
 var eye_cam:=address_camera if address else camera
 var eye:=Vector2(eye_cam.global_position.x,eye_cam.global_position.z)
 var target:=cue_ball if address else Vector2.ZERO
 var current:=Vector2(opponent.position.x,opponent.position.z)
 var destination:=RIVAL_HOME
 if player_turn:
  var best:=-INF
  for candidate:Vector2 in RIVAL_RETREATS:
   var score:=_sight_distance(candidate,eye,target)-current.distance_to(candidate)*.16
   if score>best:best=score;destination=candidate
 var next:=current.move_toward(destination,dt*1.72)
 var step:=next.distance_to(current)
 opponent_stride+=step*19.0
 var bob:=sin(opponent_stride)*minf(.022,step*.82)
 opponent.position=Vector3(next.x,.89+bob,next.y)
 var hard_occlusion:=address and _sight_distance(next,eye,target)<.38 and next.distance_to(eye)<eye.distance_to(target)+.12
 opponent.visible=opponent.texture!=null and not (player_turn and hard_occlusion)

func silence()->void:
 for emitter:AudioStreamPlayer3D in sounds.values():
  if is_instance_valid(emitter):emitter.stop()

func _exit_tree()->void:
 if stroke_tween!=null:
  stroke_tween.kill()
  stroke_tween=null
 silence()
