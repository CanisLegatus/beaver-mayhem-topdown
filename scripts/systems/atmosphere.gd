extends Node2D
var game
var clock=0.0
var intensity=0.0
var road_lamp_strength:=0.0
var mod:CanvasModulate
const CIVILIANS=preload("res://scripts/strategy/civilian_life.gd")
const HOURS=[0.0,5.0,8.0,12.0,17.0,20.0,24.0]
const TINTS=[Color("4a608b"),Color("7485a9"),Color("ffeece"),Color.WHITE,Color("ffe4b0"),Color("a77786"),Color("4a608b")]
var lights=[]
var texture:GradientTexture2D
var ambient:AudioStreamPlayer
var refresh=0.0
var requested_lamps:Array[Vector2]=[]
var was_raining=false
var weather_cycle=-1
var rain_begins=INF
var rain_duration=0.0
func setup(g):
 game=g;z_index=3900
 mod=CanvasModulate.new();mod.color=Color.WHITE;add_child(mod)
 var gradient=Gradient.new();gradient.offsets=PackedFloat32Array([0,.35,1]);gradient.colors=PackedColorArray([Color(1,1,1,.9),Color(1,1,1,.4),Color(1,1,1,0)])
 texture=GradientTexture2D.new();texture.gradient=gradient;texture.width=256;texture.height=256;texture.fill=GradientTexture2D.FILL_RADIAL;texture.fill_from=Vector2(.5,.5);texture.fill_to=Vector2(1,.5)
 for i in range(14):
  var light=PointLight2D.new();light.texture=texture;light.texture_scale=1.4;light.energy=.85 if i>=10 else 0.0;light.color=Color("ffc982");light.visible=false;light.range_z_min=-4096;light.range_z_max=4096;add_child(light)
  light.shadow_enabled=false
  lights.append({"node":light,"life":0.0,"assigned":false})
 if DisplayServer.get_name()!="headless" and ResourceLoader.exists("res://assets/rain.wav"):
  ambient=AudioStreamPlayer.new();ambient.bus="Ambience";ambient.stream=load("res://assets/rain.wav");ambient.volume_db=-29;add_child(ambient);ambient.finished.connect(func():
   if intensity>.02 and game.mode=="playing" and not game.sound.muted:ambient.play())
func _notification(what:int)->void:
 if what==NOTIFICATION_DISABLED and is_instance_valid(ambient):ambient.stop()

func flash(pos:Vector2,color:Color,duration=.1,scale_value=1.2):
 for i in range(10,14):
  if lights[i].life<=0:
   var light=lights[i].node;light.position=pos;light.color=color;light.texture_scale=scale_value;light.visible=true;lights[i].life=duration;return
func _process(dt):
 var timings=game.perf_timings
 var started=Time.get_ticks_usec() if timings else 0
 _atmosphere_step(dt)
 if timings:timings.record("atmosphere",started)

func _atmosphere_step(dt):
 if not is_instance_valid(game.player) or not is_instance_valid(game.strategy):return
 var time=game.strategy.state.time
 clock=time
 var hour=fposmod(time+CIVILIANS.OPEN,CIVILIANS.DAY)*24.0/CIVILIANS.DAY
 var shade=Color.WHITE
 for i in range(HOURS.size()-1):
  if hour<=HOURS[i+1]:
   shade=TINTS[i].lerp(TINTS[i+1],smoothstep(HOURS[i],HOURS[i+1],hour));break
 var cycle=int(time/(CIVILIANS.DAY*2.5))
 if cycle!=weather_cycle:
  weather_cycle=cycle
  var rng=RandomNumberGenerator.new()
  rng.seed=game.world_seed+cycle*7823
  rain_begins=rng.randf_range(120,CIVILIANS.DAY*2.2)
  rain_duration=rng.randf_range(30,60)
 var rain_time=fposmod(time,CIVILIANS.DAY*2.5)-rain_begins
 intensity=smoothstep(0,5,rain_time)*(1.0-smoothstep(rain_duration-5,rain_duration,rain_time))
 mod.color=shade.lerp(shade*Color(.8,.87,.96),intensity)
 if ambient:
  if game.mode!="playing" or game.sound.muted or intensity<=.02:
   if ambient.playing:ambient.stop()
  else:
   if not ambient.playing:ambient.play()
   ambient.volume_db=lerpf(-55,-28,intensity)
 var darkness=1.0-maxf(shade.r,maxf(shade.g,shade.b))
 # Share the already-computed time of day with all road lighting.
 road_lamp_strength=smoothstep(.15,.43,darkness)
 refresh-=dt
 if refresh<=0:
  refresh=.4
  requested_lamps.clear()
  if darkness>.12:
   var candidates:Array[Vector2]=[]
   var position_now:Vector2=game.player.position
   var half:Vector2=game.view_world_half()+Vector2.ONE*205.0
   var visible_area=Rect2(position_now-half,half*2)
   if is_instance_valid(game.camera):
    var camera_center:Vector2=game.camera.get_screen_center_position()
    visible_area=visible_area.merge(Rect2(camera_center-half,half*2))
   for chunk in game.level.loaded.values():
    for building in chunk.buildings:
     var door:Vector2=building.position+building.door_position
     if visible_area.has_point(door):candidates.append(door)
   candidates.sort_custom(func(a,b):return lamp_distance(a,position_now)<lamp_distance(b,position_now))
   for i in range(mini(candidates.size(),3 if game.low_quality else 7)):requested_lamps.append(candidates[i])
 for i in range(10):
  var slot=lights[i];var lamp=slot.node
  var keeping=slot.assigned and lamp.position in requested_lamps
  lamp.energy=move_toward(lamp.energy,.72 if keeping else 0.0,dt*2.0)
  lamp.visible=lamp.energy>.001
  if not keeping and not lamp.visible:slot.assigned=false
 var assigned={}
 for i in range(10):
  if lights[i].assigned:assigned[lights[i].node.position]=true
 for point in requested_lamps:
  if assigned.has(point):continue
  for i in range(10):
   var slot=lights[i]
   if slot.assigned:continue
   slot.assigned=true;slot.node.position=point;slot.node.energy=0.0
   break
 for i in range(10,14):
  lights[i].life=maxf(0,lights[i].life-dt);lights[i].node.visible=lights[i].life>0
 if intensity>.0 or was_raining:queue_redraw()
 was_raining=intensity>.0
func lamp_distance(point:Vector2,origin:Vector2)->float:
 var distance=point.distance_to(origin)
 for i in range(10):
  if lights[i].assigned and lights[i].node.position==point:return maxf(0.0,distance-90.0)
 return distance

func _draw():
 if not is_instance_valid(game.player) or intensity<=.0:return
 var center=game.player.position
 var count=int(intensity*(45 if game.low_quality else 95))
 for i in range(count):
  var p=center+Vector2(fposmod(i*79.31+clock*80,850)-425,fposmod(i*147.71+clock*620,1300)-650)
  draw_line(p,p+Vector2(-5,16),Color(.65,.83,.87,.12+intensity*.08),1)
 # Low drifting fog, deliberately faint so windups remain readable.
 for i in range(3):
  var y=center.y+sin(clock*.03+i*2)*420
  draw_line(Vector2(center.x-500,y),Vector2(center.x+500,y-25),Color(.55,.7,.75,.025*intensity),75)
func _exit_tree():
 if ambient:ambient.stop();ambient.stream=null
