extends Control
const SceneResolution=preload("res://scripts/systems/scene_resolution.gd")
const RenderWarm=preload("res://scripts/systems/scene_render_warmup.gd")
const WARM_LAYER:=1<<18
## Preview level: underground hydraulic works. Local combat state never touches save slots.
signal closed
signal rewarded
signal descent_started
var CELLS=[Vector2i(0,1),Vector2i(0,0),Vector2i(0,-1),Vector2i(1,-1),Vector2i(2,-1),Vector2i(2,-2),Vector2i(2,-3),Vector2i(1,-3)]
const GATE=Vector2(0,5.12)
var SPAWNS=[Vector2(4.35,-4.2),Vector2(7.86,-12.16)]
const SIDES=[Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const CREAM=Color("#e9e5cd")
const GOLD=Color("#efc17d")
const GREEN=Color("#92cdba")
const Kit=preload("res://scripts/equipment/kit.gd")
const CLASSIC_MODEL=preload("res://assets/interior_combat/classic_view.res")
const LogFlight=preload("res://scripts/combat/fps_log.gd")
const DecorativeBounce=preload("res://scripts/visual/decorative_bounce.gd")
const LOG_MODEL=preload("res://assets/interior_combat/log.res")
const SPARK_MODEL=preload("res://assets/interior_combat/spark.res")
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
var log_fx:MeshInstance3D
var muzzle_fx:MeshInstance3D
var weapon_fill:OmniLight3D
var debris:Array[Dictionary]=[]
var debris_next:=0
var log_eye:=Vector3.ZERO
var log_start:=Vector3.ZERO
var log_end:=Vector3.ZERO
var log_age:=0.
var log_duration:=.12
var log_hit:=false
var log_dir:=Vector3.ZERO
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
var topology_id:=0
var end_at:=Vector2.ZERO
var lookouts:Array=[]
var floor_set:Dictionary={}
var rail_gates:Dictionary={}
var crash_tint:ColorRect
var rails=preload("res://scripts/basement/rail_passage.gd").new()
var train_hosts:Array=[]
var observe_game
var observation
var observation_owner:=""
var observation_train:Node3D
var observation_sample:Dictionary={}
var observed_resources:Dictionary={}
var observed_requests:Dictionary={}
var planned_owners:Array[String]=[]
var load_error:=""
var render_warm
var warm_fx:Node3D
var ragdoll_shapes:Dictionary={}
var warm_drawn:=0
const SFX_TO_WARM=[
 "res://assets/audio/metro/escalator_loop.ogg","res://assets/audio/metro/annex_handle_open.ogg",
 "res://assets/audio/metro/annex_latch_close.ogg","res://assets/audio/metro/cabin_air_loop.ogg",
 "res://assets/audio/metro/brake_metal.ogg","res://assets/audio/metro/rolling_loop.ogg",
 "res://assets/basement/pressure_mars.res","res://assets/audio/jobs/guard/bang.ogg",
 "res://assets/audio/sfx/stone_a.ogg","res://assets/audio/sfx/stone_b.ogg","res://assets/audio/sfx/stone_c.ogg",
]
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
var local_hint:Label
var pointers:Control
var drag_mouse:=false
var paused_input:=false
func setup(is_muted:bool,seed_value:=1,already_claimed:=false,source_game=null):
 mute=is_muted;run_seed=seed_value;claimed=already_claimed;observe_game=source_game
func _ready():
 name="HydraulicCellar";set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=MOUSE_FILTER_STOP
 var tex:=TextureRect.new();tex.set_anchors_and_offsets_preset(PRESET_FULL_RECT);tex.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;tex.mouse_filter=MOUSE_FILTER_IGNORE;add_child(tex)
 vp=SubViewport.new();vp.own_world_3d=true;vp.audio_listener_enable_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(vp);tex.texture=vp.get_texture();SceneResolution.watch(tex,vp,false,Viewport.MSAA_2X)
 stage=Node3D.new();vp.add_child(stage)
 var world:=WorldEnvironment.new();world.environment=Environment.new();var env:=world.environment
 env.background_mode=Environment.BG_COLOR;env.background_color=Color("#252c30");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#91a3b4");env.ambient_light_energy=.215;env.fog_enabled=true;env.fog_density=.008;env.fog_light_color=Color("#151e21");env.fog_sky_affect=0.;stage.add_child(world)
 cam=Camera3D.new();cam.fov=65;cam.near=.04;cam.far=100;cam.cull_mask&=~WARM_LAYER;stage.add_child(cam);cam.current=true
 var lift=Node3D.new();lift.name="LiftCab";stage.add_child(lift);lift_cab=lift;lift.position.y=CAB_HEIGHT
 _model("shell",Vector3(0,0,4),0,lift)
 for a in range(4):
  var p:=Vector3(0,0,4)+Vector3(sin(a*PI/2),0,cos(a*PI/2))*2.
  if a==2:_model("lift_frame",p,0.,lift)
  else:_model("window" if a==1 else "wall",p,a*PI/2+PI,lift)
 for y in range(0,12,3):
  _model("wall",Vector3(3.1,y,4),-PI*.5)
  _model("archive",Vector3(2.85,y+.34,4),-PI*.5)
  _light(Vector3(2.5,y+2.,4),"ec7953",1.25,4.)
 for side in [-1,1]:
  var leaf:=_model("lift_leaf",Vector3(side*.53,0,2.04),0.,lift);door_leaves.append(leaf)
  _physics_box(leaf,Vector3(0,1.25,0),Vector3(1.08,2.43,.22))
  _physics_box(lift,Vector3(side*1.52,1.48,2.0),Vector3(.94,2.95,.33))
 _model("archive",Vector3(-1.65,.45,4),PI*.5,lift)
 lift_mark=Label3D.new();lift_mark.text="АРХИВ   •   ШЛЮЗ 07";lift_mark.font_size=42;lift_mark.pixel_size=.0022;lift_mark.modulate=GOLD;lift_mark.position=Vector3(0,2.79,2.23);lift.add_child(lift_mark)
 lift_lamp=OmniLight3D.new();lift_lamp.position=Vector3(0,2.,4);lift_lamp.light_color=Color("#73c9d4");lift_lamp.light_energy=2.4;lift_lamp.omni_range=6.;lift.add_child(lift_lamp)
 cam.position=Vector3(at.x,CAB_HEIGHT+1.48,at.y);cam.rotation=Vector3(pitch,yaw,0)
 crash_tint=ColorRect.new();crash_tint.color=Color(.62,.018,.012,0.);crash_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);crash_tint.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(crash_tint)
 _hud();ready_play=true
 _say("Шлюз 07. Лифт готов к спуску.",99.)
 _sound("res://assets/audio/metro/annex_handle_open.ogg",-11)
const LayoutJob=preload("res://scripts/basement/maze_layout.gd")
var build_thread:Thread
var build_phase:=0
var build_index:=0
var build_paths:Array=[]
var batch_source:Node3D
var batch_nodes:Array=[]
var maze_ready:=false
var lift_open:=0.
var door_leaves:Array[Node3D]=[]
var lift_state:="idle"
var returning:=false
var lift_mark:Label3D
var lift_audio:AudioStreamPlayer
var floor_request:Dictionary={}
var nav_target:=Vector2i(999,999)
var nav_prev:Dictionary={}
var worst_build_us:=0
var dodge_left:=0.
var dodge_cooldown:=0.
var dodge_direction:=Vector2.ZERO
const CAB_HEIGHT:=8.
const CAB_WALK:=Rect2(-1.39,2.38,2.98,3.20)
func _use_layout(data:Dictionary):
 rail_gates=data.gates;floor_set=data.dist;CELLS=data.cells;SPAWNS=data.spawns;lookouts=data.lookouts;end_at=data.end;topology_id=LayoutJob.topology_id(data);maze_generated=true
func generate_maze():
 _use_layout(LayoutJob.generate(run_seed))
func _queue_asset(path:String,loaded:Dictionary,pending:Dictionary)->void:
 if loaded.has(path) or pending.has(path):return
 if ResourceLoader.load_threaded_request(path)==OK:pending[path]=true
 else:load_error=path

func _prepare_floor():
 for id in ["shell","wall","window","arch","cabletrays","archive","intake","mite","leg","crate_contents","craft:slat_crate"]:
  _queue_asset(_asset_path(id),models,floor_request)
 for path in [rails.Art+"track.scn",rails.Art+rails.bore_style(self)+".scn"]:
  _queue_asset(path,models,floor_request)
 if not mute:
  for path:String in SFX_TO_WARM:_queue_asset(path,models,floor_request)

func _poll_assets(pending:Dictionary,loaded:Dictionary)->bool:
 # Finalize at most one threaded request in each queue per tick.
 for p in pending:
  var status:=ResourceLoader.load_threaded_get_status(p)
  if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
  if status==ResourceLoader.THREAD_LOAD_LOADED:loaded[p]=ResourceLoader.load_threaded_get(p)
  else:load_error=p
  pending.erase(p)
  break
 return pending.is_empty()

func _descend():
 if lift_state!="idle":return
 descent_started.emit()
 lift_state="descending";descent=3.5;build_phase=0;build_index=0
 build_thread=Thread.new()
 if build_thread.start(LayoutJob.generate.bind(run_seed))!=OK:
  _use_layout(LayoutJob.generate(run_seed));build_thread=null;build_phase=1
 if is_instance_valid(observe_game):observation=preload("res://scripts/transit/metro_observation.gd").obtain(observe_game)
 if not mute:
  lift_audio=AudioStreamPlayer.new();lift_audio.stream=_audio_asset("res://assets/audio/metro/escalator_loop.ogg");lift_audio.volume_db=-9;add_child(lift_audio);lift_audio.play()
 _prepare_observed_owners();_prepare_floor()
 _say("Спуск • формирование маршрута",99.)
func _pump_maze():
 if maze_ready or not load_error.is_empty():return
 var start:=Time.get_ticks_usec()
 if build_phase==0:
  if build_thread!=null and not build_thread.is_alive():
   _use_layout(build_thread.wait_to_finish());build_thread=null;build_phase=1
 if build_phase==1 and _poll_assets(floor_request,models):
  collecting=true;build_phase=2;build_index=0
 elif build_phase==2:
  for part in 4:
   if build_index>=CELLS.size() or (part>0 and Time.get_ticks_usec()-start>1600):break
   var cell:Vector2i=CELLS[build_index]
   if cell!=Vector2i(0,1):_build_cell(cell,build_index)
   _physics_cell(cell)
   build_index+=1
  if build_index==CELLS.size():
   rails.install(self);_build_end();collecting=false;build_paths=instances.keys();build_phase=3;build_index=0
 elif build_phase==3:
  if not rails.build_bore_step(models):pass
  elif build_index<build_paths.size():
   if _batch_path_step(build_paths[build_index]):build_index+=1
  else:instances.clear();build_phase=4;build_index=0
 elif build_phase==4:
  if build_index<SPAWNS.size():
   _spawn_bot(SPAWNS[build_index]);build_index+=1
  else:
   _prepare_equipment()
   _pressure_display();_pressure_audio()
   build_phase=5;build_index=0
 elif build_phase==5 and observed_requests.is_empty():
  if build_index<planned_owners.size():
   rails.prepare_train(planned_owners[build_index]);build_index+=1
  else:build_phase=6
 elif build_phase==6 and _warm_scene_step():maze_ready=true
 worst_build_us=maxi(worst_build_us,Time.get_ticks_usec()-start)
func _open_lift():
 lift_state="opening";lift_open=0.;lift_lamp.light_color=Color("#ff4a30")
 lift_mark.text="ЭТАЖ −1   •   ВЫХОД"
 if is_instance_valid(lift_audio):lift_audio.stop()
 _sound("res://assets/audio/metro/annex_handle_open.ogg",-8)
 _say("Давление выровнено. Открытие шлюза.",3.)
func _prepare_equipment():
 # Build all first-use objects behind the closed lift.

 var weapon:=MeshInstance3D.new();weapon.name="HeldClassicLauncher3D";weapon.mesh=CLASSIC_MODEL;weapon.layers=1<<19;weapon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 cam.add_child(weapon);held=weapon;weapon.scale=Vector3.ONE*.60
 muzzle_fx=MeshInstance3D.new();muzzle_fx.name="ClassicMuzzle3D";muzzle_fx.mesh=SPARK_MODEL;muzzle_fx.layers=1<<19;muzzle_fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 muzzle_fx.position=Vector3(0,0,-.367);weapon.add_child(muzzle_fx);muzzle_fx.hide()
 weapon_fill=OmniLight3D.new();weapon_fill.light_color=Color("#ffe6c0");weapon_fill.light_energy=.45;weapon_fill.omni_range=1.6;weapon_fill.light_cull_mask=1<<19;weapon_fill.position=Vector3(-.25,.25,-.2);cam.add_child(weapon_fill)
 if debris.is_empty():
  for i in 4:
   var mesh:=MeshInstance3D.new();mesh.name="CosmeticWood%d"%i;mesh.mesh=LOG_MODEL
   mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;stage.add_child(mesh);mesh.hide()
   debris.append({"mesh":mesh,"motion":DecorativeBounce.new()})
 log_fx=MeshInstance3D.new();log_fx.name="ClassicLogFlight3D";log_fx.mesh=LOG_MODEL;log_fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;stage.add_child(log_fx);log_fx.hide()
 spark_fx=MeshInstance3D.new();spark_fx.name="ClassicImpact3D";spark_fx.mesh=SPARK_MODEL;spark_fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;stage.add_child(spark_fx);spark_fx.hide()
 flash=OmniLight3D.new();flash.light_color=Color("#ffb67a");flash.light_energy=0.;flash.omni_range=3.8;stage.add_child(flash)
 held.hide();weapon_fill.hide()

func _arrive():
 # Same camera and same cab floor; the only transition is the physical door.
 lift_state="open";lift_mode=false;_camera()
 if is_instance_valid(machinery):machinery.play()
 _say("Найдите архивный тайник. Боезапас ∞.",4.)

func _warm_scene_step()->bool:
 if render_warm==null:
  var views:Array[Dictionary]=[]
  var start:=Vector3(0.,1.48,.65)
  views.append({"name":"opening","eye":start,"toward":start+Vector3(.1,0.,-1.)})
  # Real generated branch and enemy, rather than cameras that may be inside rock.
  var encounter:Vector2=SPAWNS[0]
  var cell:=Vector2i((encounter/4.).round())
  var pos:=Vector3(encounter.x+.9,1.36,encounter.y+1.15)
  views.append({"name":"spider and branch %s"%cell,"eye":pos,"toward":Vector3(encounter.x,.4,encounter.y)})
  var cache:=Vector3(end_at.x+1.2,1.55,end_at.y+1.1)
  views.append({"name":"archive","eye":cache,"toward":Vector3(end_at.x,.55,end_at.y)})
  views.append({"name":"launcher, muzzle, projectile and impact","eye":start,"toward":start+Vector3.FORWARD,
   "mask":cam.cull_mask|WARM_LAYER,"enter":_warm_armament.bind(start),"restore":_clear_warm_armament})
  for owner:String in planned_owners:
   var train:Node3D=rails.trains[owner].node
   views.append({"name":"consist "+owner,"eye":Vector3(24.85,1.6,15.),"toward":Vector3(22.,1.4,-30.),
    "enter":_warm_train.bind(train,true),"restore":_warm_train.bind(train,false)})
  render_warm=RenderWarm.new()
  render_warm.setup(self,vp,cam,views)
 var complete:bool=render_warm.step()
 warm_drawn=render_warm.drawn
 return complete

func _warm_train(actor:Node3D,active:bool)->void:
 if not is_instance_valid(actor):return
 actor.position=rails.MID+Vector3(0.,.91,0. if active else -rails.RANGE)
 actor.visible=active

func _warm_armament(eye:Vector3)->void:
 # Same imported meshes/materials, only in the staging camera's layer; never
 # visible or interactive from the live lift, even while the player turns.
 warm_fx=Node3D.new();stage.add_child(warm_fx);warm_fx.position=eye
 var positions:=[Vector3(.09,-.225,-.625),Vector3(.09,-.225,-.845),Vector3(-.14,-.25,-1.23),Vector3(.21,-.25,-1.75)]
 var meshes:=[CLASSIC_MODEL,SPARK_MODEL,LOG_MODEL,SPARK_MODEL]
 var scales:=[.60,.60,1.,.85]
 for i in meshes.size():
  var probe:=MeshInstance3D.new()
  probe.mesh=meshes[i];probe.position=positions[i];probe.scale=Vector3.ONE*scales[i]
  probe.layers=WARM_LAYER;probe.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;warm_fx.add_child(probe)
 var lamp:=OmniLight3D.new();lamp.light_cull_mask=WARM_LAYER;lamp.light_color=Color("#ffb67a")
 lamp.light_energy=3.2;lamp.omni_range=3.8;lamp.position=positions.back();warm_fx.add_child(lamp)

func _clear_warm_armament()->void:
 if is_instance_valid(warm_fx):warm_fx.queue_free()
 warm_fx=null

func _spawn_bot(s:Vector2):
 var n:=_model("mite",Vector3(s.x,.45,s.y),-PI*.5 if bots.is_empty() else 0.)
 var legs:Array=[]
 for side in [-1,1]:
  for k in range(3):
   var leg:=_model("leg",Vector3(side*.29,.35,-.24+k*.22),0,n)
   leg.scale.x=side;legs.append(leg)
 n.scale=Vector3.ONE*.65
 # The authored hulls and mirrored limbs are invariant at this physical scale.
 # Keep the actual shapes, not a forced first-hit mesh readback and convex bake.
 if ragdoll_shapes.is_empty():
  ragdoll_shapes["core"]=_convex_part(n,legs)
  ragdoll_shapes["left"]=_convex_part(legs[0])
  ragdoll_shapes["right"]=_convex_part(legs[3])
 bots.append({"p":s,"node":n,"hp":2,"awake":false,"hit":0.0,"legs":legs,"age":0.0,"phase":"idle","phase_t":0.0,"lift":0.0,"tilt":0.0,"kick":Vector3.ZERO,"vy":0.0,"spin":Vector3.ZERO,"joint_w":PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]),"parts":n.find_children("*","MeshInstance3D",true,false),"falling":false,"wall_seen":false,"dash_seen":false})
func _asset_path(id:String)->String:
 return "res://assets/interior_craft/"+id.trim_prefix("craft:")+".scn" if id.begins_with("craft:") else "res://assets/basement/sump_"+id+".scn"
func _model(id:String,p:Vector3,angle:=0.,parent:Node3D=null)->Node3D:
 var path:=_asset_path(id)
 if not models.has(path):models[path]=load(path)
 if collecting and parent==null:
  var pile:Array=instances.get(path,[]);pile.append(Transform3D(Basis(Vector3.UP,angle),p));instances[path]=pile;return null
 var obj:Node3D=models[path].instantiate();obj.position=p;obj.rotation.y=angle;(stage if parent==null else parent).add_child(obj);return obj
func _batch_path_step(path:String)->bool:
 # One surface group per render tick; no all-room upload when doors open.
 if not is_instance_valid(batch_source):
  batch_source=models[path].instantiate()
  batch_nodes.assign(batch_source.find_children("*","MeshInstance3D",true,false))
  if batch_source is MeshInstance3D:batch_nodes.append(batch_source)
  return false
 if batch_nodes.is_empty():
  batch_source.free();batch_source=null;return true
 var n:MeshInstance3D=batch_nodes.pop_back()
 var adjust:=n.transform
 var parent:=n.get_parent()
 while parent!=null and parent!=batch_source:
  if parent is Node3D:adjust=parent.transform*adjust
  parent=parent.get_parent()
 # Each 24m cluster has its own bounds. The renderer can now reject rooms outside
 # the corridor/frustum, rather than submitting the entire maze for every arch bolt.
 var clusters:Dictionary={}
 for t:Transform3D in instances[path]:
  var key:=Vector2i(floori(t.origin.x/24.),floori(t.origin.z/24.))
  if not clusters.has(key):clusters[key]=[]
  clusters[key].append(t*adjust)
 for group:Array in clusters.values():
  var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=n.mesh;mm.instance_count=group.size()
  for i in group.size():mm.set_instance_transform(i,group[i])
  var batch:=MultiMeshInstance3D.new();batch.multimesh=mm;batch.visibility_range_end=47.;batch.visibility_range_end_margin=3.;batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;stage.add_child(batch)
 return false
func _light(p:Vector3,c:String,energy:float,r:float):
 var l:=OmniLight3D.new();l.position=p;l.light_color=Color(c);l.light_energy=energy;l.omni_range=r;l.omni_attenuation=1.15;l.shadow_enabled=false;l.distance_fade_enabled=true;l.distance_fade_begin=12.;l.distance_fade_length=6.;stage.add_child(l)
func _placard(pos:Vector3,rot:float,txt:String,col:String,px:float,font_sz:int):
 var t:=Label3D.new();t.text=txt;t.font_size=font_sz;t.pixel_size=px;t.modulate=Color(col);t.outline_size=1;t.position=pos;t.rotation.y=rot;stage.add_child(t)
func _build_cell(cell:Vector2i,i:int):
 var p:=Vector3(cell.x*4.,0,cell.y*4.)
 if cell.x in [5,6]:return
 _model("shell",p)
 var sideways:bool=cell+Vector2i.LEFT in CELLS and cell+Vector2i.RIGHT in CELLS
 _model("cabletrays",p+Vector3(.80,2.63,0),PI*.5 if sideways else 0.)
 _model("arch",p+Vector3(0,0,-.8),PI*.5 if sideways else 0.)
 for side:Vector2i in SIDES:
  if floor_set.has(cell+side) and LayoutJob.linked(cell,cell+side,rail_gates):continue
  var d:=Vector3(side.x,0,side.y);var angle:=atan2(-d.x,-d.z);var here:=p+d*2.
  _model("wall",here,angle)
 var section:=posmod(floori(float(cell.x+3)/4.)+floori(float(-cell.y)/4.)+run_seed,3)
 if cell==Vector2i.ZERO or (section!=0 and posmod(cell.x+cell.y,4)==0):
  _light(p+Vector3(0,2.36,0),"74bac8" if section==1 else "ffa45b",1.9,5.5)
 if (cell.x==4 and rail_gates.has(cell.y)) or (cell.x==7 and floor_set.has(cell)):
  var face:=1. if cell.x==4 else -1.
  var portal:=p+Vector3(face*1.98,0,0)
  var wall_path:=_asset_path("wall")
  for panel in [[-.65,.205],[2.65,.85]]:
   var lining:=Transform3D(Basis(Vector3.UP,-face*PI*.5).scaled_local(Vector3(1.,panel[1],1.)),portal+Vector3.UP*panel[0])
   var pile:Array=instances.get(wall_path,[]);pile.append(lining);instances[wall_path]=pile
  _placard(p+Vector3(face*.4,2.42,0),-face*PI*.5,"ПУТЬ 07   /   ПРОПУСТИ СОСТАВ","ffd488",.0017,32)
  _light(p+Vector3(face,2.47,0),"ffb66d",2.5,5.)
 for side:Vector2i in SIDES:
  if floor_set.has(cell+side) and LayoutJob.linked(cell,cell+side,rail_gates):continue
  var rot:=atan2(-float(side.x),-float(side.y))
  if i%3==1:
   _model("archive",p+Vector3(side.x*1.72,.60,side.y*1.72),rot);break
  elif i%3==2:
   _model("intake",p+Vector3(side.x*1.62,.45,side.y*1.62),rot);break
func _build_end():
 _model("craft:slat_crate",Vector3(end_at.x,0,end_at.y),0)
 _model("crate_contents",Vector3(end_at.x,.1,end_at.y),0)
 _placard(Vector3(end_at.x,1.6,end_at.y),0.,"АРХИВНЫЙ ТАЙНИК  •  $250","f4bf72",.0022,48)
func _prop(id:String,p:Vector2,r:float,box:Vector2):
 _model(id,Vector3(p.x,0,p.y),r);blocks.append(Rect2(p-box*.5,box))
func _in_floor(p:Vector2)->bool:
 return floor_set.has(_tile(p))
func _clear(p:Vector2,rad:float)->bool:
 if absf(p.x-18.)<rad+.12 and not rail_gates.has(_tile(p).y):return false
 if absf(p.y-2.04)<rad+.11 and (lift_state!="open" or absf(p.x)>1.03-rad):return false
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
func _move_input()->Vector2:
 var keys:=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
 return observe_game.move_input() if _shared_hud() else (stick+keys).limit_length()
func _cab_walk(v:Vector2,dt:float)->void:
 var d:=(Vector2(cos(yaw),-sin(yaw))*v.x-_forward()*v.y).limit_length()*2.2*dt
 var from:=at
 at=(at+d).clamp(CAB_WALK.position,CAB_WALK.end)
 _footsteps(at.distance_to(from))
func _turn_keys(dt:float)->void:
 if Input.is_key_pressed(KEY_LEFT):yaw+=dt*1.6
 if Input.is_key_pressed(KEY_RIGHT):yaw-=dt*1.6
func walk(v:Vector2,dt:float):
 var right:=Vector2(cos(yaw),-sin(yaw))
 var d:=(right*v.x-_forward()*v.y).limit_length()*3.05*dt
 var from:=at
 if _clear(at+Vector2(d.x,0),.24):at.x+=d.x
 if _clear(at+Vector2(0,d.y),.24):at.y+=d.y
 _footsteps(at.distance_to(from))
func _footsteps(dist:float)->void:
 gait+=dist*5.2;last_step+=dist
 if last_step>=1.12:
  last_step=0.;foot_sample=(foot_sample+1)%3;_sound("res://assets/audio/sfx/stone_"+["a","b","c"][foot_sample]+".ogg",-14.)
func _camera():
 if is_instance_valid(rails.body):return
 var options=observe_game.get("graphics") if is_instance_valid(observe_game) else null
 var pain:=maxf(0.,hurt-1.12) if options==null or options.interior_motion else 0.
 cam.position=Vector3(at.x,1.48+sin(gait)*.015,at.y)
 cam.rotation=Vector3(pitch+pain*.07*sin(time*35.),yaw,pain*.045)
 if not is_instance_valid(held):return
 var armed:=field_combat_available()
 held.visible=armed;weapon_fill.visible=armed
 held.position=Vector3(.090+sin(gait*.5)*.008,-.225+sin(gait)*.004,-.625+muzzle*.055)
 held.rotation=Vector3(.090+muzzle*.045,-.04,.025+sin(gait*.5)*.008)
 muzzle_fx.visible=armed and muzzle>.60
func _physics_process(dt:float):
 if not ready_play or not is_visible_in_tree() or paused_input:return
 time+=dt
 if lift_mode:
  _turn_keys(dt)
  _cab_walk(_move_input(),dt)
  _poll_assets(observed_requests,observed_resources)
  if lift_state=="descending":
   _pump_maze()
   descent=maxf(0.,descent-dt)
   var t:=1.-descent/3.5;var down:=CAB_HEIGHT*(1.-t*t*(3.-2.*t))
   lift_cab.position.y=down;cam.position.y=1.48+down
   lift_mark.text="СПУСК   •   −%02d М"%roundi(CAB_HEIGHT-down)
   if descent==0.:
    lift_state="waiting";lift_mark.text="СТОП   •   ШЛЮЗ"
  elif lift_state=="waiting":
   _pump_maze()
   if not load_error.is_empty():
    lift_state="load_failed";lift_mark.text="ШЛЮЗ НЕДОСТУПЕН"
    _say("Не удалось загрузить подвал. Вернитесь домой.",99.)
   elif maze_ready:_open_lift()
  elif lift_state=="return_close":
   lift_open=maxf(0.,lift_open-dt/.95)
   for i in 2:door_leaves[i].position.x=(1. if i==1 else -1.)*(.53+1.11*smoothstep(0.,1.,lift_open))
   if lift_open<=0.:
    lift_state="returning";descent=3.5;lift_mark.text="ПОДЪЁМ"
    if is_instance_valid(lift_audio):lift_audio.play()
  elif lift_state=="returning":
   descent=maxf(0.,descent-dt)
   var t:=1.-descent/3.5;var up:=CAB_HEIGHT*t*t*(3.-2.*t)
   lift_cab.position.y=up;cam.position.y=1.48+up
   if descent==0.:closed.emit();return
  elif lift_state=="opening":
   lift_open=minf(1.,lift_open+dt/.95)
   for i in 2:door_leaves[i].position.x=(1. if i==1 else -1.)*(.53+1.11*smoothstep(0.,1.,lift_open))
   if lift_open>=1.:_arrive()
  if lift_mode:
   cam.position=Vector3(at.x,1.48+lift_cab.position.y+sin(gait)*.015,at.y)
   cam.rotation=Vector3(pitch,yaw,0.)
  _refresh();return
 rails.step(dt)
 if is_instance_valid(rails.body):crash_tint.color.a=lerpf(.52,.11,smoothstep(0.,2.1,rails.age))
 cooldown=maxf(0.,cooldown-dt);hurt=maxf(0.,hurt-dt);muzzle=maxf(0.,muzzle-dt*7.)
 _advance_log(dt);_advance_debris(dt)
 flash_time=maxf(0.,flash_time-dt);flash.light_energy=flash_time*20.
 if is_instance_valid(spark_fx):
  spark_fx.scale=Vector3.ONE*(1.+(.16-flash_time)*4.);spark_fx.visible=flash_time>0.
 if not dead:
  var input:=_move_input()
  dodge_cooldown=maxf(0.,dodge_cooldown-dt)
  if dodge_left>0.:
   dodge_left=maxf(0.,dodge_left-dt);walk(dodge_direction,dt*2.7)
  else:walk(input,dt)
  _turn_keys(dt)
 _refresh_navigation()
 for i in bots.size():_advance_enemy(i,dt)
 _pressure_tick(dt);_camera();_refresh();queue_redraw()
func _slide(p:Vector2,v:Vector2,rad:float)->Vector2:
 if _clear(p+Vector2(v.x,0),rad):p.x+=v.x
 if _clear(p+Vector2(0,v.y),rad):p.y+=v.y
 return p
func _tile(p:Vector2)->Vector2i:return Vector2i(floori((p.x+2.)/4.),floori((p.y+2.)/4.))
func _refresh_navigation():
 var target:=_tile(at)
 if target==nav_target:return
 nav_target=target;nav_prev.clear();nav_prev[target]=target
 var queue:Array[Vector2i]=[target];var head:=0
 while head<queue.size():
  var cell:=queue[head];head+=1
  for d:Vector2i in SIDES:
   var n:Vector2i=cell+d
   if floor_set.has(n) and LayoutJob.linked(cell,n,rail_gates) and not nav_prev.has(n):nav_prev[n]=cell;queue.append(n)
func _chase_vector(pos:Vector2,seen:bool)->Vector2:
 if seen:return pos.direction_to(at)
 var here:=_tile(pos)
 var next:Vector2i=nav_prev.get(here,here)
 var target:=Vector2(next)*4.
 if next==here:return pos.direction_to(at)
 # Route through the aperture centre. Avoid diagonally cutting a wall at corners.
 var delta:=Vector2(next-here);var center:=Vector2(here)*4.
 var cross:=Vector2(-delta.y,delta.x);var error:=cross.dot(center-pos)
 return (cross*error*3.+delta*1.7).normalized() if absf(error)>.15 else pos.direction_to(target)
func _advance_enemy(i:int,dt:float):
 var b:Dictionary=bots[i];var n:Node3D=b.node;var pos:Vector2=b.p
 b.age+=dt;b.hit=maxf(0.,float(b.hit)-dt);b.phase_t=maxf(0.,float(b.phase_t)-dt)
 if b.hp<=0:
  _collapse(b,dt);return
 var dist:=pos.distance_to(at);var seen:=dist<10. and _los(pos,at)
 if (seen or dist<7.) and not b.awake:
  b.awake=true;b.phase="seek_wall";b.phase_t=.65
 var direction:=_chase_vector(pos,seen);var side:=Vector2(0,1) if i==0 else Vector2(1,0)
 var tile:=_tile(pos)
 var best:=INF
 for d:Vector2i in SIDES:
  if tile+d in CELLS:continue
  var dist_wall:=absf((Vector2(tile)*4.+Vector2(d)*1.49-pos).dot(Vector2(d)))
  if dist_wall<best:side=Vector2(d);best=dist_wall
 if b.phase=="wall_run" and b.has("wall_side"):side=b.wall_side;tile=b.wall_tile
 var anchor:=Vector2(tile)*4.+side*1.49
 var tangent:=Vector2(-side.y,side.x)
 var move:=Vector2.ZERO;var roll_goal:=0.;var lift_goal:=0.
 if b.hit>0. or b.kick.length()>.12:
  move=Vector2(b.kick.x,b.kick.z)*dt;b.kick*=exp(-dt*11.)
  b.phase="windup";b.phase_t=.55;lift_goal=0.
 elif b.awake:
  match b.phase:
   "seek_wall":
    move=pos.direction_to(anchor)*minf(pos.distance_to(anchor),4.8*dt) if seen else direction*4.4*dt
    if best==INF:b.phase="windup";b.phase_t=.2
    elif pos.distance_to(anchor)<.11:
     b.phase="wall_run";b.phase_t=.85;b.wall_side=side;b.wall_tile=tile
    elif b.phase_t==0.:b.phase="windup";b.phase_t=.22
   "wall_run":
    # Contact point stays on the modeled interior wall; movement is tangent, not free flight.
    roll_goal=PI*.5;lift_goal=1.03+.23*sin(b.age*6.2)
    var goal:=anchor+tangent*clampf((at-anchor).dot(tangent),-1.42,1.42)
    var correction:=goal-pos
    move=tangent*clampf(correction.dot(tangent),-2.7*dt,2.7*dt)+side*clampf((anchor-pos).dot(side),-dt*4.,dt*4.)
    b.wall_seen=true
    if b.phase_t==0. or dist<1.6:b.phase="windup";b.phase_t=.20
   "windup":
    # A hostile recoil precedes the burst; half-second dodge/read window.
    n.scale=Vector3(.65,.60+sin(b.age*31.)*.02,.65)
    if b.phase_t==0.:b.phase="dash";b.phase_t=.75;_sound("res://assets/audio/sfx/stone_c.ogg",-18)
   "dash":
    move=direction*minf(6.7*dt,maxf(0.,dist-.55));b.dash_seen=true
    if b.phase_t==0. or dist<1.1:b.phase="recover";b.phase_t=.20
   "recover":
    if b.phase_t==0.:b.phase="windup";b.phase_t=.26
 if b.phase!="windup":n.scale=n.scale.lerp(Vector3.ONE*.65,minf(1.,dt*12.))
 pos=_slide(pos,move,.28);b.p=pos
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
 var recoil_arc:=sin(clampf(float(b.hit)/.32,0.,1.)*PI)*.36
 n.position=Vector3(pos.x,.18+b.lift+sin(b.age*13.)*.018+recoil_arc,pos.y)
 if b.hit>0.:n.rotate_object_local(Vector3.RIGHT,-recoil_arc*.8)
 for j in b.legs.size():
  var leg:Node3D=b.legs[j];var cycle:float=b.age*(19. if b.phase=="dash" or b.phase=="wall_run" else 7.)+float(j%3)*PI*.7+float(j/3)*PI
  var pace:=.50 if move.length()>.005 else .08
  leg.rotation.x=sin(cycle)*pace;leg.rotation.z=cos(cycle)*pace*.67
func _physics_box(parent:Node3D,p:Vector3,dims:Vector3):
 var body:=StaticBody3D.new();body.collision_layer=1;body.collision_mask=2;parent.add_child(body);body.position=p
 var col:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=dims;col.shape=sh;body.add_child(col)
func _physics_cell(cell:Vector2i):
 var p:=Vector3(cell.x*4.,0,cell.y*4.)
 _physics_box(stage,p+Vector3(0,-.10,0),Vector3(4.,.20,4.))
 _physics_box(stage,p+Vector3(0,3.2,0),Vector3(4.,.20,4.))
 for side:Vector2i in SIDES:
  if not floor_set.has(cell+side) or not LayoutJob.linked(cell,cell+side,rail_gates):
   var d:=Vector3(side.x,0,side.y)
   _physics_box(stage,p+Vector3(0,1.55,0)+d*2.,Vector3(.17,3.1,4.) if side.x!=0 else Vector3(4.,3.1,.17))
func _part_basis(visual:Node3D)->Basis:
 var rot:=visual.global_basis.orthonormalized()
 if rot.determinant()<0.:rot.x=-rot.x
 return rot

func _convex_part(visual:Node3D,excluded:Array=[])->ConvexPolygonShape3D:
 # Generate independent convex collision from the actual optimized imported vertices.
 var frame:=Transform3D(_part_basis(visual),visual.global_position).affine_inverse()
 var points:=PackedVector3Array()
 for mesh:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
  var include:=true
  for root:Node3D in excluded:
   if mesh==root or root.is_ancestor_of(mesh):include=false;break
  if not include:continue
  var rel:=frame*mesh.global_transform
  for surface in mesh.mesh.get_surface_count():
   var vs:PackedVector3Array=mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
   for vertex:Vector3 in vs:points.append(rel*vertex)
 var hull:=ConvexPolygonShape3D.new();hull.points=points
 return hull

func _part_body(visual:Node3D,mass_:float,hull:ConvexPolygonShape3D)->RigidBody3D:
 var rigid:=RigidBody3D.new();rigid.mass=mass_;rigid.collision_layer=2;rigid.collision_mask=3
 rigid.linear_damp=.75;rigid.angular_damp=1.6;rigid.continuous_cd=true;rigid.can_sleep=true
 var mat:=PhysicsMaterial.new();mat.friction=.86;mat.bounce=.14;rigid.physics_material_override=mat
 stage.add_child(rigid);rigid.global_transform=Transform3D(_part_basis(visual),visual.global_position)
 visual.reparent(rigid,true)
 var shape:=CollisionShape3D.new();shape.shape=hull;rigid.add_child(shape)
 return rigid

func _start_ragdoll(b:Dictionary,dir:Vector3):
 var visuals:Array=b.legs
 var n:Node3D=b.node;var bodies:Array[RigidBody3D]=[]
 # Detach the leg visuals before building the hull collider, then bind 6 pin pivots.
 for leg:Node3D in visuals:leg.reparent(stage,true)
 var core:=_part_body(n,2.4,ragdoll_shapes.core);bodies.append(core)
 var joints:Array[HingeJoint3D]=[];var anchors:=PackedVector3Array()
 for j in visuals.size():
  var leg:Node3D=visuals[j];var limb:=_part_body(leg,.20,ragdoll_shapes.left if j<3 else ragdoll_shapes.right);bodies.append(limb)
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
 if dead or lift_mode or cooldown>0 or not ready_play or not field_combat_available():return false
 cooldown=.34;muzzle=1.;_sound("res://assets/audio/metro/annex_latch_close.ogg",-12)
 var target:=-1;var nearest:=INF;var v:=LogFlight.sight(cam)
 var wall:=LogFlight.trace(stage.get_world_3d().direct_space_state,cam.global_position,v,14.)
 var reach:=cam.global_position.distance_to(wall.end)
 for i in bots.size():
  var b:Dictionary=bots[i]
  if b.hp<=0:continue
  var node:Node3D=b.node;var aim:Vector3=node.to_global(Vector3(0,.35,0))-cam.position;var along:=aim.dot(v)
  if along>0 and along<nearest and along<reach and (aim-v*along).length()<.28 and _los(at,b.p):
   nearest=along;target=i
 var tip:=muzzle_fx.global_position;var end:=cam.position+v*minf(12.,minf(nearest,reach));var knock:=Vector3(v.x,0,v.z).normalized()
 if target>=0:
  var b:Dictionary=bots[target];b.hp-=1;b.hit=.32;b.awake=true;end=b.node.to_global(Vector3(0,.35,0))
  b.kick=knock*(4.8 if b.hp==0 else 13.5)
  if b.hp==0:
   _start_ragdoll(b,knock)
   defeated+=1;_say("Зачистка завершена. Найдите тайник." if defeated==bots.size() else "Первая искра погасла",3.3)
  else:_say("Полено попало",.7)
 else:
  for i in range(1,mini(80,ceili(reach/.15))):
   var q:=cam.position+v*(float(i)*.15)
   if q.y<.03 or q.y>3.04 or not _clear(Vector2(q.x,q.z),0.):end=q-v*.16;break
 log_eye=cam.position;_launch_log(tip,end,target>=0,knock);return target>=0
func _launch_log(a:Vector3,b:Vector3,hit:bool,dir:Vector3):
 # Visual projectile only. Existing fictional combat ray, hit timing, cooldown,
 # damage, and ragdoll remain authoritative and unchanged.
 log_start=a;log_end=b;log_age=0.;log_duration=LogFlight.duration(a,b);log_hit=hit;log_dir=dir
 log_fx.show();_position_log(0.)
func _position_log(t:float):
 log_fx.global_position=LogFlight.position_at(log_start,log_end,t)
 var axis:=log_end-log_start
 if axis.length_squared()>.0001:
  var dir:=axis.normalized()
  log_fx.look_at(log_fx.global_position+dir,Vector3.RIGHT if absf(dir.dot(Vector3.UP))>.97 else Vector3.UP)
  log_fx.rotate_object_local(Vector3.FORWARD,t*TAU*.45)
func _advance_log(dt:float):
 if not is_instance_valid(log_fx) or not log_fx.visible:return
 log_age+=dt;var t:=minf(1.,log_age/log_duration);_position_log(t)
 if t>=1.:
  log_fx.hide()
  if log_hit:
   _impact(log_end,log_dir);_sound("res://assets/audio/jobs/guard/bang.ogg",-12.)
   _start_debris(log_end,LogFlight.rebound(log_dir,Vector3.ZERO,true))
  else:
   var dir:=log_eye.direction_to(log_end)
   var space:=stage.get_world_3d().direct_space_state
   var contact:=space.intersect_ray(PhysicsRayQueryParameters3D.create(log_eye,log_end+dir*.42,1))
   if not contact.is_empty():
    var normal:Vector3=contact.normal;var pos:Vector3=contact.position+normal*.085
    _impact(pos,normal);_sound("res://assets/audio/sfx/stone_b.ogg",-14.)
    _start_debris(pos,LogFlight.rebound(dir,normal),1)
   else:_start_debris(log_end,LogFlight.rebound(dir,Vector3.ZERO))
func _start_debris(pos:Vector3,velocity:Vector3,count:=0)->void:
 var row:Dictionary=debris[debris_next];debris_next=(debris_next+1)%debris.size()
 row.motion.kick(pos,velocity);row.motion.bounces=count
 row.mesh.global_position=pos;row.mesh.global_basis=log_fx.global_basis;row.mesh.scale=Vector3.ONE;row.mesh.show()
func _advance_debris(dt:float)->void:
 var space:=stage.get_world_3d().direct_space_state
 for row in debris:
  var mesh:MeshInstance3D=row.mesh
  if not mesh.visible:continue
  var previous:int=row.motion.bounces
  if not row.motion.step(space,dt):mesh.hide();continue
  mesh.global_position=row.motion.position
  if row.motion.bounces<3:mesh.rotate_object_local(Vector3(.8,.6,.35).normalized(),dt*4.5)
  mesh.scale=Vector3.ONE*(smoothstep(0.,.16,row.motion.ttl))
  if previous<row.motion.bounces and row.motion.normal.y>.65:
   _sound("res://assets/audio/sfx/stone_a.ogg",-21.-float(previous)*3.)
func _impact(p:Vector3,_dir:Vector3):
 flash_at=p;flash.position=p;flash_time=.16;flash.light_energy=3.2
 spark_fx.position=p;spark_fx.scale=Vector3.ONE*.85;spark_fx.show()
func _pressure_display():
 pressure_readout=Label3D.new();pressure_readout.name="ContainmentTelemetry"
 pressure_readout.position=Vector3(0,2.61,-5.36);pressure_readout.font_size=42;pressure_readout.pixel_size=.00175
 pressure_readout.outline_size=2;stage.add_child(pressure_readout)
func _pressure_audio():
 if mute:return
 chamber_music=AudioStreamPlayer.new();chamber_music.name="ArchiveOrchestra";chamber_music.stream=_audio_asset("res://assets/basement/pressure_mars.res");chamber_music.volume_db=-60;add_child(chamber_music)
 machinery=AudioStreamPlayer.new();machinery.name="Ventilation";machinery.stream=_audio_asset("res://assets/audio/metro/cabin_air_loop.ogg");machinery.volume_db=-23;add_child(machinery);machinery.finished.connect(func():machinery.play())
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
func _audio_asset(path:String)->AudioStream:
 if not models.has(path):models[path]=load(path)
 return models[path] as AudioStream

func _sound(path:String,db:float,loop:=false):
 if mute:return
 var snd:=AudioStreamPlayer.new();snd.stream=_audio_asset(path);if not snd.stream:snd.free();return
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
 local_hint=_label(Vector2(24,0),14,CREAM);local_hint.set_anchors_preset(PRESET_BOTTOM_LEFT,true);local_hint.position=Vector2(24,size.y-32);local_hint.text="ЛЕВЫЙ ПАЛЕЦ: ШАГ   /   ПРАВЫЙ: ВЗГЛЯД";local_hint.grow_vertical=GROW_DIRECTION_BEGIN
 bolt=_button("ВЫСТРЕЛ",Vector2(-135,-77),Vector2(110,52),func():fire());bolt.name="Pulse"
 action=_button("К люку",Vector2(-261,-77),Vector2(115,52),func():
  interact())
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
 var shared:=_shared_hud()
 status.visible=not shared;ward.visible=not shared;local_hint.visible=not shared
 if shared:
  announce.position=Vector2(0,size.y*.18);announce.size.x=size.x;announce.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 else:
  announce.position=Vector2(24,71);announce.size.x=0;announce.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
 status.text="ДОМ  /  УРОВЕНЬ −1     •     ГИДРОУЗЕЛ  01"
 ward.text="%s   /   %d ИЗ %d   ·   ЗДОРОВЬЕ %d/3"%[Kit.CLASSIC_NAME if field_combat_available() else "Без оружия",defeated,bots.size(),health]
 bolt.visible=field_combat_available() and not _shared_hud();reward_btn.visible=not _shared_hud() and not lift_mode and not dead and not claimed and at.distance_to(end_at)<1.6
 if lift_mode:
  action.visible=lift_state in ["idle","load_failed"] and not _shared_hud();action.text="Домой" if lift_state=="load_failed" else "Спуск ↓";ward.text="АРХИВ  •  ШЛЮЗ 07";return
 action.visible=not _shared_hud() and ((dead and (not is_instance_valid(rails.body) or rails.age>=2.1)) or at.distance_to(GATE)<1.3);action.text="Домой" if dead else "Лифт ↑"
 if time>text_timer and not dead:announce.text=""
 if is_instance_valid(pointers):pointers.queue_redraw()
func _shared_hud()->bool:
 return is_instance_valid(observe_game) and observe_game.has_method("shared_3d_field_room") and observe_game.shared_3d_field_room()==self
func field_action_text()->String:
 if dead:return "" if is_instance_valid(rails.body) and rails.age<2.1 else "Домой"
 if lift_mode:return "Домой" if lift_state=="load_failed" else "Спуск ↓" if lift_state=="idle" else ""
 if not claimed and at.distance_to(end_at)<1.6:return "Забрать $250"
 if at.distance_to(GATE)<1.3:return "Лифт ↑"
 return ""
func field_action_token()->String:return "cellar:"+field_action_text()
func field_hud_available()->bool:return is_visible_in_tree()
func field_health()->Vector2:return Vector2(health,3.)
func field_heal()->bool:
 if dead or health>=3:return false
 health=3;return true
func interact():
 if dead:
  if not is_instance_valid(rails.body) or rails.age>=2.1:closed.emit()
 elif lift_mode:
  if lift_state=="idle":_descend()
  elif lift_state=="load_failed":closed.emit()
 elif not claimed and at.distance_to(end_at)<1.6:_claim()
 elif at.distance_to(GATE)<1.3:
  lift_mode=true;lift_state="return_close";dodge_left=0.;held.hide();weapon_fill.hide();log_fx.hide()
  for row in debris:row.mesh.hide()
  lift_mark.text="ЗАКРЫТИЕ";_sound("res://assets/audio/metro/annex_latch_close.ogg",-9)
func field_held_id()->String:
 if lift_mode or dead:return ""
 if not _shared_hud():return Kit.CLASSIC_ID
 var id:String=observe_game.equipment.held_id()
 return id if id==Kit.CLASSIC_ID else ""
func field_combat_available()->bool:return field_held_id()==Kit.CLASSIC_ID
func field_combat_press():
 if field_combat_available():fire()
func field_look(d:Vector2):look(d)
func field_dodge()->bool:
 if lift_mode or dead or dodge_cooldown>0.:return false
 var direction:Vector2=observe_game.move_input() if _shared_hud() else stick
 dodge_direction=direction.normalized() if direction.length()>.12 else Vector2.DOWN
 dodge_left=.18;dodge_cooldown=1.1
 _sound("res://assets/audio/sfx/stone_b.ogg",-13.)
 return true
func _claim():
 if lift_mode or dead or claimed or at.distance_to(end_at)>=1.6:return
 claimed=true;rewarded.emit();_say("Архив вскрыт. $250. Возвращайтесь к лифту.",5.)
func _observed_prefix(owner:String)->String:
 return "res://assets/metro_consists/"+OBSERVED_PREFIXES.get(owner,"neutral")
func _prepare_observed_owners():
 if observation!=null:
  # Only the actual leg, including either direction's reversal pocket.
  for rail in observation.hall_clocks.get(observation.leg.line,[]):
   var entries:Array=rail.entries.duplicate()
   entries.append(rail.current);entries.append(rail.pocket)
   for entry:Dictionary in entries:
    var owner:=str(entry.get("operator_id",""))
    if not owner.is_empty() and not planned_owners.has(owner):planned_owners.append(owner)
 # Prebuild every shipped operator, including service changes within this visit.
 # This does not spawn trains or modify the live timetable.
 for owner:String in OBSERVED_PREFIXES:
  if not planned_owners.has(owner):planned_owners.append(owner)
 for owner:String in planned_owners:
  var prefix:=_observed_prefix(owner)
  for suffix in [".res","Pioneer.res","Service.res","Door.res"]:
   _queue_asset(prefix+suffix,observed_resources,observed_requests)
  _queue_asset(_rail_shader_path(owner),observed_resources,observed_requests)

func _rail_shader_path(owner:String)->String:
 return "res://assets/metro_consists/ossuary.gdshader" if owner=="outcast" else "res://assets/metro_consists/finish.gdshader"

func _exit_tree():
 if render_warm!=null:render_warm.close()
 if is_instance_valid(batch_source):batch_source.free();batch_source=null
 batch_nodes.clear()
 if build_thread!=null:build_thread.wait_to_finish();build_thread=null
 for path in floor_request.keys():ResourceLoader.load_threaded_get(path)
 floor_request.clear()
 for path in observed_requests.keys():ResourceLoader.load_threaded_get(path)
 observed_requests.clear();observed_resources.clear()
func _build_observed_train(owner:String,host:Node3D)->Node3D:
 var train=Node3D.new();host.add_child(train);train.rotation.y=PI/2
 var prefix:=_observed_prefix(owner)
 var paint:=ShaderMaterial.new();paint.shader=observed_resources[_rail_shader_path(owner)];paint.set_shader_parameter("atlas",observed_resources[prefix+".res"])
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
 if dead:return
 if e is InputEventScreenTouch:
  if e.pressed:
   if e.position.x<size.x*.45 and mov_id<0 and not _shared_hud():mov_id=e.index;origin=e.position
   elif e.position.x>=size.x*.45 and look_id<0:look_id=e.index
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
 yaw-=d.x*.005;pitch=clampf(pitch-d.y*.0045,-1.05,1.05)
 if lift_mode:cam.rotation=Vector3(pitch,yaw,0)
 else:_camera()
func _input(e:InputEvent):
 if not ready_play or not is_visible_in_tree():return
 if e is InputEventKey and e.pressed and not e.echo:
  if e.keycode==KEY_ESCAPE:closed.emit();get_viewport().set_input_as_handled()
  elif e.keycode==KEY_SPACE:fire();get_viewport().set_input_as_handled()
func _notification(w:int):
 if w in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:stick=Vector2.ZERO;mov_id=-1;look_id=-1;drag_mouse=false;paused_input=true
 elif w in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:paused_input=false
