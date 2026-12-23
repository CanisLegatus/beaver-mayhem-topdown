extends Control
## Preview level: underground hydraulic works. Local combat state never touches save slots.
signal closed
signal rewarded
var CELLS=[Vector2i(0,1),Vector2i(0,0),Vector2i(0,-1),Vector2i(1,-1),Vector2i(2,-1),Vector2i(2,-2),Vector2i(2,-3),Vector2i(1,-3)]
const GATE=Vector2(0,5.12)
var SPAWNS=[Vector2(4.35,-4.2),Vector2(7.86,-12.16)]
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
var chamber_music:AudioStreamPlayer
var machinery:AudioStreamPlayer
var pressure_readout:Label3D
var pressure_stage:=-1
var run_seed:=1
var claimed:=false
var lift_mode:=true
var descent:=0.
var maze_generated:=false
var end_at:=Vector2.ZERO
var lookouts:Array=[]
var train_hosts:Array=[]
var window_views:Array=[]
var observe_game
var observation
var observation_owner:=""
var observation_train:Node3D
var observation_sample:Dictionary={}
var observed_resources:Dictionary={}
var observed_requests:Dictionary={}
var observed_audible_run:=""
const OBSERVED_PREFIXES={"spacex":"r3","beaver":"zap","redneck":"kedr","outcast":"oss","neutral":"neutral"}
var bolt:Button
var reward_btn:Button
var lift_cab:Node3D
var lift_lamp:OmniLight3D
var next_knock:=3.4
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
func setup(is_muted:bool,seed_value:=1,already_claimed:=false,source_game=null):
 mute=is_muted;run_seed=seed_value;claimed=already_claimed;observe_game=source_game
func _ready():
 name="HydraulicCellar";set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=MOUSE_FILTER_STOP
 var tex:=TextureRect.new();tex.set_anchors_and_offsets_preset(PRESET_FULL_RECT);tex.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;tex.mouse_filter=MOUSE_FILTER_IGNORE;add_child(tex)
 vp=SubViewport.new();vp.own_world_3d=true;vp.size=Vector2i(960,540);vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(vp);tex.texture=vp.get_texture()
 stage=Node3D.new();vp.add_child(stage)
 var world:=WorldEnvironment.new();world.environment=Environment.new();var env:=world.environment
 env.background_mode=Environment.BG_COLOR;env.background_color=Color("#252c30");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#91a3b4");env.ambient_light_energy=.215;stage.add_child(world)
 cam=Camera3D.new();cam.fov=65;cam.near=.04;cam.far=35;stage.add_child(cam);cam.current=true
 var lift=Node3D.new();lift.name="LiftCab";stage.add_child(lift);lift_cab=lift
 _model("shell",Vector3(0,0,4),0,lift)
 for a in range(4):
  var p:=Vector3(0,0,4)+Vector3(sin(a*PI/2),0,cos(a*PI/2))*2.
  _model("window" if a==1 else "wall",p,a*PI/2+PI,lift)
 for y in range(-10,4,3):
  _model("wall",Vector3(3.1,y,4),-PI*.5)
  _model("archive",Vector3(2.85,y+.34,4),-PI*.5)
  _light(Vector3(2.5,y+2.,4),"ec7953",1.25,4.)
 _model("iris",Vector3(0,0,2.1),0,lift);_model("archive",Vector3(-1.65,.45,4),PI*.5,lift)
 lift_lamp=OmniLight3D.new();lift_lamp.position=Vector3(0,2.,4);lift_lamp.light_color=Color("#73c9d4");lift_lamp.light_energy=2.4;lift_lamp.omni_range=6.;lift.add_child(lift_lamp)
 cam.position=Vector3(0,1.48,5.1)
 _hud();resized.connect(_resize);_resize();ready_play=true
 _say("Шлюз 07. Лифт готов к спуску.",99.)
 _sound("res://assets/audio/metro/annex_handle_open.ogg",-11)
func generate_maze():
 var rng:=RandomNumberGenerator.new();rng.seed=run_seed
 CELLS=[Vector2i(0,1),Vector2i(0,0),Vector2i(0,-1)]
 var p:=Vector2i(0,-1)
 # Folded random corridors: joins are explicit adjacent authored tiles. Each bend has room for a foe.
 for i in 4:
  var h:=1 if rng.randi_range(0,1)==1 else -1
  for j in rng.randi_range(2,3):
   p.x+=h;CELLS.append(p)
  for j in 2:
   p.y-=1;CELLS.append(p)
 end_at=Vector2(p)*4.
 SPAWNS=[]
 for i in range(3,CELLS.size()-1,4):
  SPAWNS.append(Vector2(CELLS[i])*4.)
 # Closed dead-end bays create route decisions; avoid adjacency shortcuts.
 var main_route:=CELLS.duplicate()
 for i in range(3,main_route.size()-3,3):
  var q:Vector2i=main_route[i]
  var dirs:=SIDES.duplicate()
  for k in 4:
   var d:Vector2i=dirs[(k+rng.randi_range(0,3))%4]
   var b:=q+d
   if b in CELLS:continue
   if SIDES.filter(func(t):return b+t in CELLS).size()!=1:continue
   CELLS.append(b)
   if rng.randi_range(0,1)==1 and b+d not in CELLS and SIDES.filter(func(t):return b+d+t in CELLS).size()==1:CELLS.append(b+d)
   break
 lookouts=[]
 for q:Vector2i in CELLS:
  if q.y<0 and q+Vector2i.RIGHT not in CELLS and lookouts.size()<2 and lookouts.all(func(v):return abs(v.y-q.y)>=2) and CELLS.all(func(v):return v.x<=q.x):lookouts.append(q)
 maze_generated=true
func _descend():
 if descent>0:return
 generate_maze();descent=3.0
 if is_instance_valid(observe_game):observation=preload("res://scripts/transit/metro_observation.gd").obtain(observe_game)
 _prepare_observed_owners()
 _sound("res://assets/audio/metro/escalator_loop.ogg",-9);_say("Спуск • формирование маршрута",3.)
func _arrive():
 for child in stage.get_children():
  if child!=cam and not child is WorldEnvironment:child.free()
 collecting=true;_build();collecting=false;_batch_static();_physics_shell()
 held=_model("fork",Vector3(.228,-.22,-.42),-.11,cam);held.rotation.x=.10;held.rotation.z=-.42;held.scale=Vector3.ONE*.77
 var hand:=_model("paw",Vector3(.013,-.156,.175),.2,held);hand.rotation.x=.29;hand.rotation.z=.19
 for s:Vector2 in SPAWNS:
  var n:=_model("mite",Vector3(s.x,.45,s.y),-PI*.5 if bots.is_empty() else 0.)
  var legs:Array=[]
  for side in [-1,1]:
   for k in range(3):
    var leg:=_model("leg",Vector3(side*.29,.35,-.24+k*.22),0,n)
    leg.scale.x=side;legs.append(leg)
  n.scale=Vector3.ONE*.65
  bots.append({"p":s,"node":n,"hp":2,"awake":false,"hit":0.0,"legs":legs,"age":0.0,"phase":"idle","phase_t":0.0,"lift":0.0,"tilt":0.0,"kick":Vector3.ZERO,"vy":0.0,"spin":Vector3.ZERO,"joint_w":PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]),"parts":n.find_children("*","MeshInstance3D",true,false),"falling":false,"wall_seen":false,"dash_seen":false})
 flash=OmniLight3D.new();flash.light_color=Color("#61eedf");flash.light_energy=0.;flash.omni_range=3.8;stage.add_child(flash)
 _pressure_display();lift_mode=false;_camera();_pressure_audio()
 _sound("res://assets/audio/metro/annex_latch_close.ogg",-11)
 _say("Найдите архивный тайник. Боезапас ∞.",4.)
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
   if cell in lookouts and side==Vector2i.RIGHT:
    _model("window",p+Vector3(2.,0,0),-PI*.5);_metro_view(cell);continue
   var d:=Vector3(side.x,0,side.y);var angle:=atan2(-d.x,-d.z);var here:=p+d*2.
   _model("wall",here,angle)
 _model("ladder",Vector3(0,0,5.68),PI)
 for i in CELLS.size():
  var q:Vector2i=CELLS[i];var p:=Vector3(q.x*4.,0,q.y*4.)
  if i%2==0:
   _light(p+Vector3(0,2.36,0),"74bac8" if i%4==0 else "ff6438",2.,5.)
  for side:Vector2i in SIDES:
   if q+side in CELLS:continue
   var rot:=atan2(-float(side.x),-float(side.y))
   if i%3==1:
    _model("archive",p+Vector3(side.x*1.72,.60,side.y*1.72),rot)
    break
   elif i%3==2:
    _model("intake",p+Vector3(side.x*1.62,.45,side.y*1.62),rot)
    break
 _model("craft:slat_crate",Vector3(end_at.x,0,end_at.y),0)
 _model("crate_contents",Vector3(end_at.x,.1,end_at.y),0)
 _placard(Vector3(end_at.x,1.6,end_at.y),0.,"АРХИВНЫЙ ТАЙНИК  •  $250","f4bf72",.0022,48)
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
 time+=dt
 if lift_mode:
  _poll_observed_resources()
  if descent>0:
   descent=maxf(0.,descent-dt);var t:=1.-descent/3.;var down:=8.*t*t*(3.-2.*t);lift_cab.position.y=-down;cam.position.y=1.48-down;cam.rotation.y=lerpf(0.,-1.10,sin(t*PI))
   if descent==0.:_arrive()
  _refresh();return
 _observe_train()
 cooldown=maxf(0.,cooldown-dt);hurt=maxf(0.,hurt-dt);muzzle=maxf(0.,muzzle-dt*7.)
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
 _pressure_tick(dt);_camera();_refresh();queue_redraw()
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
 var tile:=Vector2i(floori((pos.x+2.)/4.),floori((pos.y+2.)/4.))
 for d:Vector2i in SIDES:
  if tile+d not in CELLS:side=Vector2(d);break
 var anchor:=Vector2(tile)*4.+side*1.49
 var tangent:=Vector2(-side.y,side.x)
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
    n.scale=Vector3(.65,.60+sin(b.age*31.)*.02,.65)
    if b.phase_t==0.:b.phase="dash";b.phase_t=.43;_sound("res://assets/audio/sfx/stone_c.ogg",-18)
   "dash":
    move=direction*minf(4.7*dt,maxf(0.,dist-.82));b.dash_seen=true
    if b.phase_t==0. or dist<1.1:b.phase="recover";b.phase_t=.68
   "recover":
    if b.phase_t==0.:b.phase="windup";b.phase_t=.42
 if b.phase!="windup":n.scale=n.scale.lerp(Vector3.ONE*.65,minf(1.,dt*12.))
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
  n.basis=n.basis.orthonormalized().slerp(target,minf(1.,dt*10.)).scaled(Vector3.ONE*.65)
 n.position=Vector3(pos.x,.18+b.lift+sin(b.age*13.)*.018+(b.hit*.3),pos.y)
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
 if dead or lift_mode or cooldown>0 or not ready_play:return false
 cooldown=.34;muzzle=1.;_sound("res://assets/audio/metro/annex_latch_close.ogg",-12)
 var target:=-1;var nearest:=INF;var v:Vector3=-cam.global_basis.z
 for i in bots.size():
  var b:Dictionary=bots[i]
  if b.hp<=0:continue
  var node:Node3D=b.node;var aim:Vector3=node.to_global(Vector3(0,.35,0))-cam.position;var along:=aim.dot(v)
  if along>0 and along<nearest and along<14. and (aim-v*along).length()<.28 and _los(at,b.p):
   nearest=along;target=i
 var tip:=held.to_global(Vector3(0,.05,-.27));var end:=cam.position+v*minf(12.,nearest);var reach:=at
 if target>=0:
  var b:Dictionary=bots[target];b.hp-=1;b.hit=.32;b.awake=true;end=b.node.to_global(Vector3(0,.35,0))
  var knock:=Vector3(v.x,0,v.z).normalized();b.kick=knock*(4.8 if b.hp==0 else 3.8)
  _impact(end,knock);_sound("res://assets/audio/jobs/guard/bang.ogg",-12.)
  if b.hp==0:
   _start_ragdoll(b,knock)
   defeated+=1;_say("Зачистка завершена. Найдите тайник." if defeated==bots.size() else "Первая искра погасла",3.3)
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
func _pressure_display():
 pressure_readout=Label3D.new();pressure_readout.name="ContainmentTelemetry"
 pressure_readout.position=Vector3(0,2.61,-5.36);pressure_readout.font_size=42;pressure_readout.pixel_size=.00175
 pressure_readout.outline_size=2;stage.add_child(pressure_readout)
func _pressure_audio():
 if mute:return
 chamber_music=AudioStreamPlayer.new();chamber_music.name="ArchiveOrchestra";chamber_music.stream=load("res://assets/basement/pressure_mars.res");chamber_music.volume_db=-60;add_child(chamber_music)
 machinery=AudioStreamPlayer.new();machinery.name="Ventilation";machinery.stream=load("res://assets/audio/metro/cabin_air_loop.ogg");machinery.volume_db=-23;add_child(machinery);machinery.finished.connect(func():machinery.play());machinery.play()
func _pressure_tick(dt:float):
 var alert:=false
 for bot:Dictionary in bots:
  if bot.awake and bot.hp>0:alert=true;break
 var state:=2 if defeated==bots.size() else (1 if alert else 0)
 if state!=pressure_stage:
  pressure_stage=state;pressure_readout.text=["ИЗОЛЯЦИЯ   |   АРХИВ","ПРОРЫВ   //   НАРУШЕН ПЕРИМЕТР","ОБЪЕКТЫ: 00   |   АРХИВ ДОСТУПЕН"][state]
  pressure_readout.modulate=[Color("#8cd9d6"),Color("#ff8559"),Color("#a3e6ba")][state]
  if state==1 and not mute:
   if not chamber_music.playing:chamber_music.play()
   _sound("res://assets/audio/metro/brake_metal.ogg",-18)
 if mute:return
 var target:float=-7.5 if alert and not dead else -54.
 chamber_music.volume_db=move_toward(chamber_music.volume_db,target,dt*(48. if alert else 24.))
 if not alert and chamber_music.playing and chamber_music.volume_db<-48.:chamber_music.stop()
 machinery.volume_db=move_toward(machinery.volume_db,-29. if alert else -21.,dt*6.)
 if not alert and state!=2:
  next_knock-=dt
  if next_knock<=0:
   next_knock=11.+fmod(time,4.);_sound("res://assets/audio/jobs/guard/bang.ogg",-23)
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
 bolt=_button("РАЗРЯД",Vector2(-135,-77),Vector2(110,52),func():fire());bolt.name="Pulse"
 action=_button("К люку",Vector2(-261,-77),Vector2(115,52),func():
  if lift_mode:_descend()
  elif dead or at.distance_to(GATE)<1.9:closed.emit())
 reward_btn=_button("ЗАБРАТЬ $250",Vector2(-295,-140),Vector2(145,52),_claim)
 reward_btn.name="ArchiveReward"
 _refresh()
func _label(pos:Vector2,sz:int,c:Color)->Label:
 var l:=Label.new();l.position=pos;l.mouse_filter=MOUSE_FILTER_IGNORE;l.add_theme_font_size_override("font_size",sz);l.add_theme_color_override("font_color",c);l.add_theme_constant_override("outline_size",6);l.add_theme_color_override("font_outline_color",Color("#192b2d"));add_child(l);return l
func _button(s:String,ofs:Vector2,extent:Vector2,cb:Callable)->Button:
 var b:=Button.new();b.text=s;b.focus_mode=Control.FOCUS_NONE;add_child(b);b.set_anchors_preset(PRESET_BOTTOM_RIGHT);b.offset_left=ofs.x;b.offset_top=ofs.y;b.offset_right=ofs.x+extent.x;b.offset_bottom=ofs.y+extent.y
 var panel:=StyleBoxFlat.new();panel.bg_color=Color("#253b3bec");panel.border_color=Color("#92aa97");panel.set_border_width_all(1);panel.set_corner_radius_all(7);b.add_theme_stylebox_override("normal",panel);b.add_theme_font_size_override("font_size",17);b.pressed.connect(cb);return b
func _refresh():
 if not is_instance_valid(status):return
 status.text="ДОМ  /  УРОВЕНЬ −1     •     ГИДРОУЗЕЛ  01"
 ward.text="%s   /   %d ИЗ %d   ·   ЗДОРОВЬЕ %d/3"%[Kit.ITEMS[5],defeated,bots.size(),health]
 bolt.visible=not lift_mode;reward_btn.visible=not lift_mode and not dead and not claimed and at.distance_to(end_at)<1.6
 if lift_mode:
  action.visible=descent==0.;action.text="В лифт ↓";ward.text="АРХИВ  •  ШЛЮЗ 07";return
 action.visible=dead or at.distance_to(GATE)<1.9;action.text="Домой" if dead else "Лифт ↑"
 if time>text_timer and not dead:announce.text=""
 if is_instance_valid(pointers):pointers.queue_redraw()
func _claim():
 if lift_mode or dead or claimed or at.distance_to(end_at)>=1.6:return
 claimed=true;rewarded.emit();_say("Архив вскрыт. $250. Возвращайтесь к лифту.",5.)
func _metro_view(cell:Vector2i):
 var tunnel=Node3D.new();stage.add_child(tunnel);tunnel.position=Vector3(cell.x*4.+5.7,-.35,cell.y*4.)
 var idx:=window_views.size()
 window_views.append({"cell":cell,"node":tunnel,"offset":52.+float(idx)*30.})
 var label:=Label3D.new();label.font_size=40;label.pixel_size=.0017;label.modulate=Color("#92e1de")
 label.position=Vector3(cell.x*4.+1.81,2.7,cell.y*4.);label.rotation.y=-PI/2
 label.text="СЕРВИСНОЕ ОКНО" if observation==null else "%s • %s"%[observation.leg.row.name,observation.anchor.name]
 stage.add_child(label)
 for q in range(-2,3):
  _model("wall",tunnel.position+Vector3(3.1,0,q*4.),-PI*.5)
  _model("shell",tunnel.position+Vector3(0,-.55,q*4.))
 _light(tunnel.position+Vector3(0,3.8,0),"67a6bf",3.1,10.)
func _observed_prefix(owner:String)->String:
 return "res://assets/metro_consists/"+OBSERVED_PREFIXES.get(owner,"neutral")
func _prepare_observed_owners():
 if observation==null:return
 for rail in observation.hall_clocks.get(observation.leg.line,[]):
  for entry:Dictionary in rail.entries:
   var prefix:=_observed_prefix(entry.operator_id)
   for suffix in [".res","Pioneer.res","Service.res","Door.res"]:
    var path:String=prefix+suffix
    if observed_requests.has(path) or observed_resources.has(path):continue
    if ResourceLoader.load_threaded_request(path)==OK:observed_requests[path]=true
func _poll_observed_resources():
 for path in observed_requests.keys():
  var status:=ResourceLoader.load_threaded_get_status(path)
  if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
  if status==ResourceLoader.THREAD_LOAD_LOADED:observed_resources[path]=ResourceLoader.load_threaded_get(path)
  observed_requests.erase(path)
func _exit_tree():
 for path in observed_requests.keys():ResourceLoader.load_threaded_get(path)
 observed_requests.clear();observed_resources.clear()
func _observe_train():
 if observation==null or window_views.is_empty():return
 _poll_observed_resources()
 observation.sync(observe_game.strategy.state.time+observe_game.separated_clock)
 var chosen:Dictionary={}
 var distance:=INF
 for item:Dictionary in window_views:
  var d:=at.distance_to(Vector2(item.cell)*4.)
  if d<distance:chosen=item;distance=d
 if distance>12.:
  if is_instance_valid(observation_train):observation_train.hide()
  return
 observation_sample=observation.sample(observation.leg.line,observation.leg.side,chosen.offset)
 if observation_sample.is_empty():
  if is_instance_valid(observation_train):observation_train.hide()
  return
 var owner:String=observation_sample.operator
 var prefix:=_observed_prefix(owner)
 for suffix in [".res","Pioneer.res","Service.res","Door.res"]:
  if not observed_resources.has(prefix+suffix):return
 if not is_instance_valid(observation_train) or observation_owner!=owner:
  if is_instance_valid(observation_train):observation_train.free()
  observation_train=_build_observed_train(owner,chosen.node)
  observation_owner=owner
  train_hosts=[observation_train]
 elif observation_train.get_parent()!=chosen.node:observation_train.reparent(chosen.node,false)
 observation_train.show()
 observation_train.position=Vector3(0,0,observation_sample.projected_z)
 if observed_audible_run!=observation_sample.run_id:
  observed_audible_run=observation_sample.run_id;_sound("res://assets/audio/metro/rolling_loop.ogg",-22.)
func _build_observed_train(owner:String,host:Node3D)->Node3D:
 var train=Node3D.new();host.add_child(train);train.rotation.y=PI/2
 var prefix:=_observed_prefix(owner)
 var paint:=ShaderMaterial.new();paint.shader=load("res://assets/metro_consists/ossuary.gdshader" if owner=="outcast" else "res://assets/metro_consists/finish.gdshader");paint.set_shader_parameter("atlas",observed_resources[prefix+".res"])
 var rear:=paint.duplicate() as ShaderMaterial;rear.set_shader_parameter("front",false)
 var glass:=StandardMaterial3D.new();glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;glass.vertex_color_use_as_albedo=true;glass.vertex_color_is_srgb=true;glass.albedo_color=Color(1,1,1,.53)
 var pane:=StandardMaterial3D.new();pane.albedo_color=Color("#234956");pane.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 for i in [-1,0,1]:
  var n=MeshInstance3D.new();n.mesh=observed_resources[prefix+("Service.res" if i==0 else "Pioneer.res")];n.set_surface_override_material(0,rear if i==1 else paint);n.set_surface_override_material(1,glass)
  if i!=0:n.set_surface_override_material(2,pane)
  n.position.x=i*16.46
  if i==1:n.rotation.y=PI
  train.add_child(n)
 var source:Mesh=observed_resources[prefix+"Door.res"]
 var door_mesh:=source.duplicate() as Mesh
 door_mesh.surface_set_material(0,paint);door_mesh.surface_set_material(1,glass)
 var batch:=MultiMeshInstance3D.new();var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=door_mesh;mm.instance_count=36
 var i:=0
 for x in [-21.46,-16.46,-11.46,-5.,0.,5.,11.46,16.46,21.46]:
  for side in [-1.,1.]:
   for leaf in [-1.,1.]:
    mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,PI if (side>0)!=(leaf<0) else 0.),Vector3(x,0,side*2.343)))
    i+=1
 batch.multimesh=mm;batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;train.add_child(batch)
 return train
func _say(s:String,d:float):
 announce.text=s;text_timer=time+d
func _gui_input(e:InputEvent):
 if dead or lift_mode:return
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
