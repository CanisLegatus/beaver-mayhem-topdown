extends Control
## Preview level: underground hydraulic works. Local combat state never touches save slots.
signal closed
const CELLS=[Vector2i(0,1),Vector2i(0,0),Vector2i(0,-1),Vector2i(1,-1),Vector2i(2,-1),Vector2i(2,-2),Vector2i(2,-3),Vector2i(1,-3)]
const GATE=Vector2(0,5.12)
const SPAWNS=[Vector2(4.35,-4.2),Vector2(7.86,-12.16)]
const SIDES=[Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const CREAM=Color("#e9e5cd")
const GOLD=Color("#efc17d")
const GREEN=Color("#92cdba")
const Kit=preload("res://scripts/equipment/kit.gd")
var vp:SubViewport
var stage:Node3D
var cam:Camera3D
var held:Node3D
var bots:Array=[]
var at:=GATE
var yaw:=0.
var pitch:=-.055
var health:=3
var dead:=false
var defeated:=0
var time:=0.
var cooldown:=0.
var hurt:=0.
var gait:=0.
var stick:=Vector2.ZERO
var origin:=Vector2.ZERO
var mov_id:=-1
var look_id:=-1
var muzzle:=0.
var arc_fx:MeshInstance3D
var spark_fx:MeshInstance3D
var flash:OmniLight3D
var flash_time:=0.
var flash_at:=Vector3.ZERO
var labels:Array[Label]=[]
var action:Button
var mute:=false
var ready_play:=false
var models:Dictionary={}
var collecting:=false
var instances:Dictionary={}
var blocks:Array[Rect2]=[]
var foot_sample:=0
var last_step:=0.
var text_timer:=0.
var announce:Label
var status:Label
var ward:Label
var pointers:Control
var drag_mouse:=false
var paused_input:=false
func setup(is_muted:bool):
 mute=is_muted
func _ready():
 name="HydraulicCellar";set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=MOUSE_FILTER_STOP
 var tex:=TextureRect.new();tex.set_anchors_and_offsets_preset(PRESET_FULL_RECT);tex.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;tex.mouse_filter=MOUSE_FILTER_IGNORE;add_child(tex)
 vp=SubViewport.new();vp.own_world_3d=true;vp.size=Vector2i(960,540);vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(vp);tex.texture=vp.get_texture()
 stage=Node3D.new();vp.add_child(stage)
 var world:=WorldEnvironment.new();world.environment=Environment.new();var env:=world.environment
 env.background_mode=Environment.BG_COLOR;env.background_color=Color("#252c30");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#bdcaca");env.ambient_light_energy=.245;stage.add_child(world)
 collecting=true;_build();collecting=false;_batch_static();_physics_shell()
 cam=Camera3D.new();cam.fov=65;cam.near=.04;cam.far=35;stage.add_child(cam);cam.current=true
 held=_model("fork",Vector3(.228,-.22,-.42),-.11,cam);held.rotation.x=.10;held.rotation.z=-.42;held.scale=Vector3.ONE*.77
 var hand:=_model("paw",Vector3(.013,-.156,.175),.2,held);hand.rotation.x=.29;hand.rotation.z=.19
 for s:Vector2 in SPAWNS:
  var n:=_model("mite",Vector3(s.x,.45,s.y),-PI*.5 if bots.is_empty() else 0.)
  var legs:Array=[]
  for side in [-1,1]:
   for k in range(3):
    var leg:=_model("leg",Vector3(side*.29,.35,-.24+k*.22),0,n)
    leg.scale.x=side;legs.append(leg)
  n.scale=Vector3.ONE*1.23
  bots.append({"p":s,"node":n,"hp":2,"awake":false,"hit":0.0,"legs":legs,"age":0.0,"phase":"idle","phase_t":0.0,"lift":0.0,"tilt":0.0,"kick":Vector3.ZERO,"vy":0.0,"spin":Vector3.ZERO,"joint_w":PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]),"parts":n.find_children("*","MeshInstance3D",true,false),"falling":false,"wall_seen":false,"dash_seen":false})
 flash=OmniLight3D.new();flash.light_color=Color("#61eedf");flash.light_energy=0.;flash.omni_range=3.8;stage.add_child(flash)
 _hud();resized.connect(_resize);_resize();ready_play=true;_camera()
 _say("Зачисти насосную и вернись к лестнице",4.)
 _sound("res://assets/audio/metro/tunnel_air_loop.ogg",-25,true)
 _sound("res://assets/audio/metro/annex_handle_open.ogg",-11)
func _resize():
 if is_instance_valid(vp) and size.x>0:vp.size=Vector2i((size*(minf(1.,960./size.x))).round())
func _model(id:String,p:Vector3,angle:=0.,parent:Node3D=null)->Node3D:
 var path:="res://assets/basement/sump_"+id+".scn"
 if id.begins_with("craft:"):path="res://assets/interior_craft/"+id.trim_prefix("craft:")+".scn"
 if not models.has(path):models[path]=load(path)
 if collecting and parent==null:
  var pile:Array=instances.get(path,[]);pile.append(Transform3D(Basis(Vector3.UP,angle),p));instances[path]=pile;return null
 var obj:Node3D=models[path].instantiate();obj.position=p;obj.rotation.y=angle;(stage if parent==null else parent).add_child(obj);return obj
func _batch_static():
 for path:String in instances:
  var source:Node3D=models[path].instantiate();var nodes:=source.find_children("*","MeshInstance3D",true,false)
  if source is MeshInstance3D:nodes.append(source)
  for n:MeshInstance3D in nodes:
   var adjust:=n.transform
   var parent:=n.get_parent()
   while parent!=null and parent!=source:
    if parent is Node3D:adjust=parent.transform*adjust
    parent=parent.get_parent()
   var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=n.mesh;mm.instance_count=instances[path].size()
   for i in mm.instance_count:mm.set_instance_transform(i,instances[path][i]*adjust)
   var batch:=MultiMeshInstance3D.new();batch.multimesh=mm;batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;stage.add_child(batch)
  source.free()
 instances.clear()
func _light(p:Vector3,c:String,energy:float,r:float):
 var l:=OmniLight3D.new();l.position=p;l.light_color=Color(c);l.light_energy=energy;l.omni_range=r;l.omni_attenuation=1.15;l.shadow_enabled=false;stage.add_child(l)
func _placard(pos:Vector3,rot:float,txt:String,col:String,px:float,font_sz:int):
 var t:=Label3D.new();t.text=txt;t.font_size=font_sz;t.pixel_size=px;t.modulate=Color(col);t.outline_size=1;t.position=pos;t.rotation.y=rot;stage.add_child(t)
func _build():
 for cell:Vector2i in CELLS:
  var p:=Vector3(cell.x*4.,0,cell.y*4.);_model("shell",p)
  var sideways:bool=cell==Vector2i(1,-1) or cell==Vector2i(1,-3)
  _model("cabletrays",p+Vector3(.80,2.63,0),PI*.5 if sideways else 0.)
  _model("arch",p+Vector3(0,0,-.8),PI*.5 if cell==Vector2i(1,-1) else 0.)
  for side:Vector2i in SIDES:
   if cell+side in CELLS:continue
   var d:=Vector3(side.x,0,side.y);var angle:=atan2(-d.x,-d.z);var here:=p+d*2.
   _model("wall",here,angle)
 _model("intake",Vector3(.69,.46,-5.62),0)
 _model("intake",Vector3(7.43,.57,-13.68),0)
 _model("ladder",Vector3(0,0,5.68),PI)
 _placard(Vector3(-.84,2.1,5.9),PI,"ВЫХОД\n↑","e6ca82",.0028,46)
 _placard(Vector3(-.89,2.32,-5.88),0.,"01\nНАСОСНАЯ →","e6ce93",.0029,52)
 _placard(Vector3(7.9,2.18,-13.85),0.,"02  /  МАШИННЫЙ ЗАЛ","e9d8a2",.0023,45)
 _placard(Vector3(1.81,2.18,.75),-PI*.5,"ОБРАТНЫЙ КОНТУР     •     1928","ead69e",.0019,44)
 for spec:Array in [[Vector3(-1.83,2.03,3.98),PI*.5,"f7bd78"],[Vector3(-1.83,2.04,-3.62),PI*.5,"eac68b"],[Vector3(3.91,2.02,-5.85),0.,"89d8ce"],[Vector3(9.84,2.04,-8.36),-PI*.5,"fabb75"],[Vector3(7.35,2.02,-13.86),0.,"9adac8"]]:
  var p:Vector3=spec[0];var a:float=spec[1];_model("lamp",p,a)
  _light(p+Vector3(sin(a)*.52,.12,cos(a)*.52),spec[2],2.65,7.3)
 # Distinct start, workshop and pump pit; set-dressing AABBs also block the player and pulse.
 _prop("rack",Vector2(-1.61,.62),PI*.5,Vector2(.59,1.52))
 _prop("pump",Vector2(-1.32,-4.55),PI*.54,Vector2(1.11,1.91))
 _prop("rack",Vector2(5.2,-5.66),0,Vector2(1.52,.60))
 _prop("pump",Vector2(7.49,-13.04),0.,Vector2(2.17,1.3))
 _prop("rack",Vector2(2.46,-11.65),PI*.5,Vector2(.58,1.52))
 for p:Vector3 in [Vector3(1.34,.0,2.55),Vector3(1.34,.474,2.55),Vector3(1.33,0,1.65),Vector3(9.24,0,-6.98),Vector3(3.69,0,-12.72)]:
  _model("craft:slat_crate",p,PI*.5);_model("crate_contents",p+Vector3.UP*.1,PI*.5);blocks.append(Rect2(Vector2(p.x-.41,p.z-.71),Vector2(.82,1.42)))
func _prop(id:String,p:Vector2,r:float,box:Vector2):
 _model(id,Vector3(p.x,0,p.y),r);blocks.append(Rect2(p-box*.5,box))
func _in_floor(p:Vector2)->bool:
 return Vector2i(floori((p.x+2.)/4.),floori((p.y+2.)/4.)) in CELLS
func _clear(p:Vector2,rad:float)->bool:
 for off:Vector2 in [Vector2(-rad,-rad),Vector2(rad,rad),Vector2(-rad,rad),Vector2(rad,-rad)]:
  if not _in_floor(p+off):return false
 for b:Rect2 in blocks:
  if b.grow(rad).has_point(p):return false
 return true
func _los(a:Vector2,b:Vector2)->bool:
 var n:=maxi(1,ceili(a.distance_to(b)/.15))
 for i in range(1,n): 
  if not _clear(a.lerp(b,float(i)/n),0.):return false
 return true
func _forward()->Vector2:return Vector2(-sin(yaw),-cos(yaw))
func walk(v:Vector2,dt:float):
 var right:=Vector2(cos(yaw),-sin(yaw))
 var d:=(right*v.x-_forward()*v.y).limit_length()*3.05*dt
 var from:=at
 if _clear(at+Vector2(d.x,0),.24):at.x+=d.x
 if _clear(at+Vector2(0,d.y),.24):at.y+=d.y
 var dist:=at.distance_to(from);gait+=dist*5.2;last_step+=dist
 if last_step>=1.12:
  last_step=0.;foot_sample=(foot_sample+1)%3;_sound("res://assets/audio/sfx/stone_"+["a","b","c"][foot_sample]+".ogg",-14.)
func _camera():
 cam.position=Vector3(at.x,1.48+sin(gait)*.015,at.y);cam.rotation=Vector3(pitch,yaw,0)
 held.position=Vector3(.245+sin(gait*.5)*.004,-.199+cos(gait)*.005,-.51+muzzle*.075)
func _physics_process(dt:float):
 if not ready_play or not is_visible_in_tree() or paused_input:return
 time+=dt;cooldown=maxf(0.,cooldown-dt);hurt=maxf(0.,hurt-dt);muzzle=maxf(0.,muzzle-dt*7.)
 if is_instance_valid(arc_fx) and muzzle<.28:arc_fx.queue_free();arc_fx=null
 flash_time=maxf(0.,flash_time-dt);flash.light_energy=flash_time*20.
 if is_instance_valid(spark_fx):
  spark_fx.scale=Vector3.ONE*(1.+(.16-flash_time)*4.);spark_fx.visible=flash_time>0.
 if not dead:
  var k:=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
  walk((stick+k).limit_length(),dt)
  if Input.is_key_pressed(KEY_LEFT):yaw+=dt*1.6
  if Input.is_key_pressed(KEY_RIGHT):yaw-=dt*1.6
 for i in bots.size():_advance_enemy(i,dt)
 _camera();_refresh();queue_redraw()
func _slide(p:Vector2,v:Vector2,rad:float)->Vector2:
 if _clear(p+Vector2(v.x,0),rad):p.x+=v.x
 if _clear(p+Vector2(0,v.y),rad):p.y+=v.y
 return p
func _advance_enemy(i:int,dt:float):
 var b:Dictionary=bots[i];var n:Node3D=b.node;var pos:Vector2=b.p
 b.age+=dt;b.hit=maxf(0.,float(b.hit)-dt);b.phase_t=maxf(0.,float(b.phase_t)-dt)
 if b.hp<=0:
  _collapse(b,dt);return
 var dist:=pos.distance_to(at);var seen:=dist<10. and _los(pos,at)
 if seen and not b.awake:
  b.awake=true;b.phase="seek_wall";b.phase_t=1.35
 var direction:=pos.direction_to(at);var side:=Vector2(0,1) if i==0 else Vector2(1,0)
 var anchor:=Vector2(clampf(pos.x,2.95,6.65),-2.91) if i==0 else Vector2(9.09,clampf(pos.y,-12.1,-8.70))
 var tangent:=Vector2(1,0) if i==0 else Vector2(0,1)
 var move:=Vector2.ZERO;var roll_goal:=0.;var lift_goal:=0.
 if b.hit>0. or b.kick.length()>.12:
  move=Vector2(b.kick.x,b.kick.z)*dt;b.kick=b.kick.lerp(Vector3.ZERO,minf(1.,dt*5.))
  b.phase="windup";b.phase_t=.8;lift_goal=0.
 elif b.awake:
  match b.phase:
   "seek_wall":
    move=pos.direction_to(anchor)*minf(pos.distance_to(anchor),3.7*dt)
    if pos.distance_to(anchor)<.11:
     b.phase="wall_run";b.phase_t=1.7
    elif b.phase_t==0.:b.phase="windup";b.phase_t=.40
   "wall_run":
    # Contact point stays on the modeled interior wall; movement is tangent, not free flight.
    roll_goal=PI*.5;lift_goal=1.03+.23*sin(b.age*6.2)
    var goal:=anchor+tangent*clampf((at-pos).dot(tangent),-.95,.95)
    var correction:=goal-pos
    move=tangent*clampf(correction.dot(tangent),-2.7*dt,2.7*dt)+side*clampf((anchor-pos).dot(side),-dt*4.,dt*4.)
    b.wall_seen=true
    if b.phase_t==0. or dist<1.6:b.phase="windup";b.phase_t=.47
   "windup":
    # A hostile recoil precedes the burst; half-second dodge/read window.
    n.scale=Vector3(1.23,1.10+sin(b.age*31.)*.035,1.23)
    if b.phase_t==0.:b.phase="dash";b.phase_t=.43;_sound("res://assets/audio/sfx/stone_c.ogg",-18)
   "dash":
    move=direction*minf(4.7*dt,maxf(0.,dist-.82));b.dash_seen=true
    if b.phase_t==0. or dist<1.1:b.phase="recover";b.phase_t=.68
   "recover":
    if b.phase_t==0.:b.phase="windup";b.phase_t=.42
 if b.phase!="windup":n.scale=n.scale.lerp(Vector3.ONE*1.23,minf(1.,dt*12.))
 pos=_slide(pos,move,.42);b.p=pos
 b.lift=move_toward(float(b.lift),lift_goal,dt*2.9)
 b.tilt=move_toward(float(b.tilt),roll_goal,dt*4.8)
 if dist<1.48 and b.lift<.4 and hurt<=0. and not dead and seen and b.awake and b.hit==0.:
  health=maxi(0,health-1);hurt=1.5;_sound("res://assets/audio/jobs/guard/bang.ogg",-16);_say("Контакт! Отступи за поворот",1.3)
  if health==0:dead=true;stick=Vector2.ZERO;_say("Фонарь погас. Можно вернуться домой.",99.)
 var normal:=Vector3(side.x,0,side.y);var upright:=Vector3.UP.lerp(-normal,sin(b.tilt))
 var facing:=Vector3(direction.x,0,direction.y)
 if b.phase=="wall_run":facing=Vector3(tangent.x,0,tangent.y)*signf((at-pos).dot(tangent)+.001)
 # Keep articulated legs rooted in the carapace while its local up turns away from wall.
 facing=(facing-upright*facing.dot(upright)).normalized()
 if facing.length()<.1:facing=Vector3.FORWARD
 if absf(facing.dot(upright))<.98:
  var target:=Basis.looking_at(-facing,upright)
  n.basis=n.basis.orthonormalized().slerp(target,minf(1.,dt*10.)).scaled(Vector3.ONE*1.23)
 n.position=Vector3(pos.x,.33+b.lift+sin(b.age*13.)*.018+(b.hit*.3),pos.y)
 for j in b.legs.size():
  var leg:Node3D=b.legs[j];var cycle:float=b.age*(19. if b.phase=="dash" or b.phase=="wall_run" else 7.)+float(j%3)*PI*.7+float(j/3)*PI
  var pace:=.50 if move.length()>.005 else .08
  leg.rotation.x=sin(cycle)*pace;leg.rotation.z=cos(cycle)*pace*.67
func _physics_box(parent:Node3D,p:Vector3,dims:Vector3):
 var body:=StaticBody3D.new();body.collision_layer=1;body.collision_mask=2;parent.add_child(body);body.position=p
 var col:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=dims;col.shape=sh;body.add_child(col)
func _physics_shell():
 # Match the actual walkable authored room modules; proxies are not rendered.
 for cell:Vector2i in CELLS:
  var p:=Vector3(cell.x*4.,0,cell.y*4.)
  _physics_box(stage,p+Vector3(0,-.10,0),Vector3(4.,.20,4.))
  _physics_box(stage,p+Vector3(0,3.2,0),Vector3(4.,.20,4.))
  for side:Vector2i in SIDES:
   if not cell+side in CELLS:
    var d:=Vector3(side.x,0,side.y)
    _physics_box(stage,p+Vector3(0,1.55,0)+d*2.,Vector3(.17,3.1,4.) if side.x!=0 else Vector3(4.,3.1,.17))
 for r:Rect2 in blocks:_physics_box(stage,Vector3(r.get_center().x,.85,r.get_center().y),Vector3(r.size.x,1.70,r.size.y))
func _part_body(visual:Node3D,mass_:float)->RigidBody3D:
 # Generate independent convex collision from the actual optimized imported vertices.
 var rigid:=RigidBody3D.new();rigid.mass=mass_;rigid.collision_layer=2;rigid.collision_mask=3
 rigid.linear_damp=.75;rigid.angular_damp=1.6;rigid.continuous_cd=true;rigid.can_sleep=true
 var mat:=PhysicsMaterial.new();mat.friction=.86;mat.bounce=.14;rigid.physics_material_override=mat
 var rot:=visual.global_basis.orthonormalized()
 if rot.determinant()<0.:rot.x=-rot.x
 stage.add_child(rigid);rigid.global_transform=Transform3D(rot,visual.global_position)
 visual.reparent(rigid,true)
 var points:=PackedVector3Array()
 for mesh:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
  var rel:=rigid.global_transform.affine_inverse()*mesh.global_transform
  for surface in mesh.mesh.get_surface_count():
   var vs:PackedVector3Array=mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
   for vertex:Vector3 in vs:points.append(rel*vertex)
 var hull:=ConvexPolygonShape3D.new();hull.points=points
 var shape:=CollisionShape3D.new();shape.shape=hull;rigid.add_child(shape)
 return rigid
func _start_ragdoll(b:Dictionary,dir:Vector3):
 var visuals:Array=b.legs
 var n:Node3D=b.node;var bodies:Array[RigidBody3D]=[]
 # Detach the leg visuals before building the hull collider, then bind 6 pin pivots.
 for leg:Node3D in visuals:leg.reparent(stage,true)
 var core:=_part_body(n,2.4);bodies.append(core)
 var joints:Array[HingeJoint3D]=[];var anchors:=PackedVector3Array()
 for j in visuals.size():
  var leg:Node3D=visuals[j];var limb:=_part_body(leg,.20);bodies.append(limb)
  var hinge:=HingeJoint3D.new();stage.add_child(hinge);hinge.global_transform=Transform3D(limb.global_basis,limb.global_position)
  hinge.node_a=hinge.get_path_to(core);hinge.node_b=hinge.get_path_to(limb)
  hinge.exclude_nodes_from_collision=true
  hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT,true)
  hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER,-.95);hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER,1.05)
  hinge.set_param(HingeJoint3D.PARAM_LIMIT_RELAXATION,.75)
  anchors.append(core.to_local(limb.position));joints.append(hinge)
 for body:RigidBody3D in bodies:
  for other:RigidBody3D in bodies:
   if body!=other:body.add_collision_exception_with(other)
  body.linear_velocity=dir*3.4+Vector3.UP*.7
  body.angular_velocity=Vector3(1.4,-.4,2.5)
 core.apply_torque_impulse(Vector3(-.25,.25,1.6))
 for i in range(1,bodies.size()):
  bodies[i].apply_torque_impulse(Vector3(0,0,sin(float(i)*2.8)*.075))
 b.ragdoll=bodies;b.joints=joints;b.anchors=anchors;b.falling=true;b.settle=0.
func _collapse(b:Dictionary,dt:float):
 if not b.has("ragdoll") or not b.falling:return
 var core:RigidBody3D=b.ragdoll[0]
 b.p=Vector2(core.position.x,core.position.z)
 var quiet:=true
 for limb:RigidBody3D in b.ragdoll:
  if limb.linear_velocity.length()>.12 or limb.angular_velocity.length()>.20:quiet=false
 b.settle=float(b.settle)+dt if quiet else 0.
 if b.settle>1.2:
  for limb:RigidBody3D in b.ragdoll:limb.freeze=true;limb.sleeping=true
  b.falling=false
func fire()->bool:
 if dead or cooldown>0 or not ready_play:return false
 cooldown=.34;muzzle=1.;_sound("res://assets/audio/metro/annex_latch_close.ogg",-12)
 var target:=-1;var nearest:=INF;var v:Vector3=-cam.global_basis.z
 for i in bots.size():
  var b:Dictionary=bots[i]
  if b.hp<=0:continue
  var node:Node3D=b.node;var aim:Vector3=node.to_global(Vector3(0,.35,0))-cam.position;var along:=aim.dot(v)
  if along>0 and along<nearest and along<14. and (aim-v*along).length()<.46 and _los(at,b.p):
   nearest=along;target=i
 var tip:=held.to_global(Vector3(0,.05,-.27));var end:=cam.position+v*minf(12.,nearest);var reach:=at
 if target>=0:
  var b:Dictionary=bots[target];b.hp-=1;b.hit=.32;b.awake=true;end=b.node.to_global(Vector3(0,.35,0))
  var knock:=Vector3(v.x,0,v.z).normalized();b.kick=knock*(4.8 if b.hp==0 else 3.8)
  _impact(end,knock);_sound("res://assets/audio/jobs/guard/bang.ogg",-12.)
  if b.hp==0:
   _start_ragdoll(b,knock)
   defeated+=1;_say("Обе искры погасли. Возвращайся к лестнице." if defeated==2 else "Первая искра погасла",3.3)
  else:_say("Разряд попал",.7)
 else:
  for i in range(1,80):
   var q:=cam.position+v*(float(i)*.15)
   if q.y<.03 or q.y>3.04 or not _clear(Vector2(q.x,q.z),0.):end=q-v*.16;break
 _arc(tip,end);return target>=0
func _arc(a:Vector3,b:Vector3):
 if is_instance_valid(arc_fx):arc_fx.queue_free()
 var m:=ImmediateMesh.new();var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color("#b7fff4")
 m.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,mat)
 for i in 9:
  var p:=a.lerp(b,float(i)/8);if i>0 and i<8:p+=Vector3(sin(i*3.8)*.076,cos(i*4.3)*.07,0)
  m.surface_add_vertex(p)
 m.surface_end();arc_fx=MeshInstance3D.new();arc_fx.mesh=m;stage.add_child(arc_fx)
func _impact(p:Vector3,dir:Vector3):
 flash_at=p;flash.position=p;flash_time=.16;flash.light_energy=3.2
 if is_instance_valid(spark_fx):spark_fx.queue_free()
 var m:=ImmediateMesh.new();var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.vertex_color_use_as_albedo=true
 m.surface_begin(Mesh.PRIMITIVE_LINES,material)
 for j in 18:
  var a:=float(j)*2.399963;var ray:=Vector3(cos(a)*.58,sin(a*2.13)*.68,sin(a)*.58)+dir*.26
  m.surface_set_color(Color("#fff7ce"));m.surface_add_vertex(ray*.08)
  m.surface_set_color(Color("#58ffdd") if j%2==0 else Color("#ffb44d"));m.surface_add_vertex(ray*.70)
 m.surface_end();spark_fx=MeshInstance3D.new();spark_fx.mesh=m;spark_fx.position=p;stage.add_child(spark_fx)
func _sound(path:String,db:float,loop:=false):
 if mute:return
 var snd:=AudioStreamPlayer.new();snd.stream=load(path);if not snd.stream:snd.free();return
 snd.volume_db=db;add_child(snd)
 if loop:snd.finished.connect(func():snd.play())
 else:snd.finished.connect(snd.queue_free)
 snd.play()
func _draw():
 if ready_play and not dead:
  var p:=size*.5
  for v:Vector2 in [Vector2.UP,Vector2.LEFT,Vector2.DOWN,Vector2.RIGHT]:draw_line(p+v*5.,p+v*9.,Color(1,.97,.78,.85),1.2,true)
  draw_circle(p,1.3,Color("#edffe4"))
  if hurt>1.21:draw_rect(Rect2(Vector2.ZERO,size),Color(.6,.11,.08,minf(.18,(hurt-1.21)*.56)))
func _hud():
 # Overlay crosshair drawn above the viewport via a sibling Control.
 var front:=Control.new();front.mouse_filter=MOUSE_FILTER_IGNORE;front.set_anchors_and_offsets_preset(PRESET_FULL_RECT);add_child(front);front.draw.connect(func():
  var p:=front.size*.5
  for d:Vector2 in [Vector2.UP,Vector2.LEFT,Vector2.DOWN,Vector2.RIGHT]:front.draw_line(p+d*4.5,p+d*8.,Color(1,.98,.84,.91),1.2,true)
  front.draw_circle(p,1.2,Color("#edffe4"))
  if hurt>1.21:front.draw_rect(Rect2(Vector2.ZERO,front.size),Color(.65,.12,.08,minf(.18,(hurt-1.21)*.56))))
 pointers=front
 status=_label(Vector2(24,16),16,GREEN);ward=_label(Vector2(24,39),23,CREAM)
 announce=_label(Vector2(24,71),15,GOLD)
 var hint:=_label(Vector2(24,0),14,CREAM);hint.set_anchors_preset(PRESET_BOTTOM_LEFT,true);hint.position=Vector2(24,size.y-32);hint.text="ЛЕВЫЙ ПАЛЕЦ: ШАГ   /   ПРАВЫЙ: ВЗГЛЯД";hint.grow_vertical=GROW_DIRECTION_BEGIN
 var bolt:=_button("РАЗРЯД",Vector2(-135,-77),Vector2(110,52),func():fire());bolt.name="Pulse"
 action=_button("К люку",Vector2(-261,-77),Vector2(115,52),func():
  if dead or at.distance_to(GATE)<1.9:closed.emit())
 _refresh()
func _label(pos:Vector2,sz:int,c:Color)->Label:
 var l:=Label.new();l.position=pos;l.mouse_filter=MOUSE_FILTER_IGNORE;l.add_theme_font_size_override("font_size",sz);l.add_theme_color_override("font_color",c);l.add_theme_constant_override("outline_size",6);l.add_theme_color_override("font_outline_color",Color("#192b2d"));add_child(l);return l
func _button(s:String,ofs:Vector2,extent:Vector2,cb:Callable)->Button:
 var b:=Button.new();b.text=s;b.focus_mode=Control.FOCUS_NONE;add_child(b);b.set_anchors_preset(PRESET_BOTTOM_RIGHT);b.offset_left=ofs.x;b.offset_top=ofs.y;b.offset_right=ofs.x+extent.x;b.offset_bottom=ofs.y+extent.y
 var panel:=StyleBoxFlat.new();panel.bg_color=Color("#253b3bec");panel.border_color=Color("#92aa97");panel.set_border_width_all(1);panel.set_corner_radius_all(7);b.add_theme_stylebox_override("normal",panel);b.add_theme_font_size_override("font_size",17);b.pressed.connect(cb);return b
func _refresh():
 if not is_instance_valid(status):return
 status.text="ДОМ  /  УРОВЕНЬ −1     •     ГИДРОУЗЕЛ  01"
 ward.text="%s   /   %d ИЗ 2   ·   ЗДОРОВЬЕ %d/3"%[Kit.ITEMS[5],defeated,health]
 action.visible=dead or at.distance_to(GATE)<1.9;action.text="Домой" if dead else "К люку ↑"
 if time>text_timer and not dead:announce.text=""
 if is_instance_valid(pointers):pointers.queue_redraw()
func _say(s:String,d:float):
 announce.text=s;text_timer=time+d
func _gui_input(e:InputEvent):
 if dead:return
 if e is InputEventScreenTouch:
  if e.pressed:
   if e.position.x<size.x*.45 and mov_id<0:mov_id=e.index;origin=e.position
   elif look_id<0:look_id=e.index
  else:
   if mov_id==e.index:mov_id=-1;stick=Vector2.ZERO
   if look_id==e.index:look_id=-1
  accept_event()
 elif e is InputEventScreenDrag:
  if e.index==mov_id:stick=((e.position-origin)/51.).limit_length()
  elif e.index==look_id:look(e.relative)
  accept_event()
 elif e is InputEventMouseButton and e.device!=InputEvent.DEVICE_ID_EMULATION:
  if e.button_index==MOUSE_BUTTON_RIGHT:drag_mouse=e.pressed;accept_event()
  elif e.button_index==MOUSE_BUTTON_LEFT and e.pressed:fire();accept_event()
 elif e is InputEventMouseMotion and drag_mouse:look(e.relative);accept_event()
func look(d:Vector2):
 yaw-=d.x*.005;pitch=clampf(pitch-d.y*.0045,-1.05,1.05);_camera()
func _input(e:InputEvent):
 if not ready_play or not is_visible_in_tree():return
 if e is InputEventKey and e.pressed and not e.echo:
  if e.keycode==KEY_ESCAPE:closed.emit();get_viewport().set_input_as_handled()
  elif e.keycode==KEY_SPACE:fire();get_viewport().set_input_as_handled()
func _notification(w:int):
 if w in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:stick=Vector2.ZERO;mov_id=-1;look_id=-1;drag_mouse=false;paused_input=true
 elif w in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:paused_input=false
