extends Node3D
## Entire weather state is a projection of the durable shift seed and clock.
## One batched streak draw, at most eight depth-tested puddles and one
## shadowless local lightning light. Nothing in the city scene is updated.
const SPEED_OF_SOUND:=343. # m/s at 20 C; NOAA thunder travel reference.
const REFERENCE_STRIKE_RANGE:=212.66 # metres; preserves original warning/raids timing.
const THUNDER_TRAVEL:=REFERENCE_STRIKE_RANGE/SPEED_OF_SOUND
const Watch=preload("res://scripts/jobs/guard_night.gd")
const RAIN_SHADER=preload("res://scripts/jobs/guard_rain.gdshader")
const SPLASH_SHADER=preload("res://scripts/jobs/guard_splash.gdshader")
const PUDDLE_SHADER=preload("res://scripts/jobs/guard_wet_ground.gdshader")
const GUARD_PUDDLE_SHADER=preload("res://scripts/jobs/guard_wet_ground_r11.gdshader")
var guard_yard_surface:=false
var state:Dictionary
var plan:Dictionary
var rain:=0.
var rumble:=0.
var flash:=0.
var strike:=-1
var drops:MultiMeshInstance3D
var wet:MultiMeshInstance3D
var splash:MultiMeshInstance3D
var splash_mat:ShaderMaterial
var rain_mat:ShaderMaterial
var wet_mat:ShaderMaterial
var lightning:OmniLight3D
var wind_profile:Dictionary={}
# In the booth only: last values actually submitted on each visible pass.
# Keep separate caches because droplets/splashes/puddles have different thresholds.
var last_drop_state:=Vector2(INF,INF)
var last_splash_state:=Vector2(INF,INF)
var last_wet_state:=Vector4(INF,INF,INF,INF)
var visual_sample:=0.
var last_motion_sample:=-1.
# The displayed drops sample the optically prominent diameter range, not all
# drizzle particles. The terminal velocity relation is Atlas et al. (1973),
# a fit to measured fall speeds of Gunn & Kinzer (1949).
static func drop_diameter(sample:float)->float:
 return lerpf(1.25,4.8,pow(clampf(sample,0.,1.),1.35))

static func terminal_speed(diameter_mm:float)->float:
 return 9.65-10.3*exp(-.6*diameter_mm)

static func wind_for_seed(seed_value:int,storm:bool)->Dictionary:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard/local_wind/v2",seed_value])
 var heading:=rng.randf_range(-PI,PI)
 var speed:float=(.12+pow(rng.randf(),2.3)*3.9)*(1.55 if storm else 1.)
 return {"axis":Vector2.from_angle(heading),"speed":speed,"phase":rng.randf_range(0.,TAU),"cross_phase":rng.randf_range(0.,TAU)}

# Analytic gust integration. The displacement derivative is exactly the wind
# velocity, so particles do not jump sideways when the next gust arrives or
# when the view changes. Local wind has no effect on the shift forecast.
static func wind_sample(profile:Dictionary,t:float)->Vector4:
 var axis:Vector2=profile.axis;var transverse:=Vector2(-axis.y,axis.x)
 var strength:float=profile.speed
 var w:=TAU/22.;var w2:=TAU/37.
 var p:float=profile.phase;var p2:float=profile.cross_phase
 var v:=axis*(strength*(1.+.42*sin(w*t+p)))+transverse*(strength*.46*sin(w2*t+p2))
 var u:=axis*(strength*(t+.42*(cos(p)-cos(w*t+p))/w))+transverse*(strength*.46*(cos(p2)-cos(w2*t+p2))/w2)
 return Vector4(v.x,v.y,u.x,u.y)

func _rain_motion(seconds:float)->void:
 if seconds==last_motion_sample:return
 last_motion_sample=seconds
 var airflow:=wind_sample(wind_profile,seconds)
 rain_mat.set_shader_parameter("watch_seconds",seconds)
 rain_mat.set_shader_parameter("wind_velocity",Vector2(airflow.x,airflow.y))
 rain_mat.set_shader_parameter("wind_displacement",Vector2(airflow.z,airflow.w))

func _process(_dt:float)->void:
 if not is_instance_valid(drops) or not drops.visible:return
 # Quarry exposure updates at 11 Hz, but its authoritative shift time updates
 # every physics tick. Do not quantize rain motion to those exposure samples.
 # Large differences are deliberate warm-preview/inspection snapshots.
 var current:=float(state.get("seconds",visual_sample))
 if absf(current-visual_sample)<.25:_rain_motion(current)


static func forecast(seed_value:int,duration:float=Watch.DURATION)->Dictionary:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard/weather/v1",seed_value])
 var mood:=rng.randi_range(0,99)
 if mood<38:return {"kind":"clear","start":0.0,"end":0.0,"strikes":[]}
 # Preserve the forecast distribution and number of possible strikes across
 # the same civil evening when shifting the wall-clock shift from 12 to 16 min.
 var stretch:=duration/720.
 var start:=rng.randf_range(38.,308.)*stretch
 var end:=minf(699.*stretch,start+rng.randf_range(154.,330.)*stretch)
 var kind:="rain" if mood<73 else "storm"
 var strikes:Array[float]=[]
 if kind=="storm":
  var t:=start+rng.randf_range(12.,27.)*stretch
  while t<end-10.*stretch:
   strikes.append(t);t+=rng.randf_range(29.,61.)*stretch
 return {"kind":kind,"start":start,"end":end,"strikes":strikes}

static func snapshot(forecast_data:Dictionary,seconds:float)->Vector4:
 var a:=float(forecast_data.start)
 var b:=float(forecast_data.end)
 if forecast_data.kind=="clear" or seconds<a or seconds>b+40.:return Vector4(0.,0.,0.,-1.)
 var r:=smoothstep(a,a+12.,seconds)*(1.-smoothstep(b-18.,b,seconds))
 if forecast_data.kind=="rain":r*=.71
 var lightning_flash:=0.
 var rumbles:=0.
 var current:=-1
 for i in forecast_data.strikes.size():
  var delta:=seconds-float(forecast_data.strikes[i])
  if delta>=0.0 and delta<7.:
   current=i
   # A leader/return sequence with two weaker sub-second strokes.
   # The independently scheduled audible wave and threat mask are unchanged.
   var first:float=(1.-smoothstep(0.,.078,delta))*.70
   var second:=0. if delta<.105 else .43*(1.-smoothstep(.105,.165,delta))
   var third:=0. if delta<.213 else .24*(1.-smoothstep(.213,.264,delta))
   lightning_flash=maxf(lightning_flash,maxf(first,maxf(second,third)))
   rumbles=maxf(rumbles,smoothstep(THUNDER_TRAVEL-.02,THUNDER_TRAVEL+.28,delta)*(1.-smoothstep(3.,6.8,delta)))
 # Encode visual flash and current strike separately; wetness is sampled
 # independently so standing water stays briefly after the rain.
 return Vector4(r,rumbles,lightning_flash,float(current))

static func step_heard(n:Dictionary,rain_amount:float,rumble_amount:float,outside:bool)->bool:
 if Watch.visitor_style(n)!="rush":return false
 var score:=Watch.step_gain_db(n)-(0. if outside else 6.)-rain_amount*14.-rumble_amount*20.
 return score>=-18.

static func step_mask_db(rain_amount:float,rumble_amount:float)->float:
 return rain_amount*12.+rumble_amount*21.

func setup(n:Dictionary,high:bool,quarry:=false)->void:
 state=n
 guard_yard_surface=not quarry
 plan=forecast(int(n.get("seed",0)),clampf(float(n.get("checkin",{}).get("duration",Watch.DURATION)),720.,Watch.DURATION))
 if guard_yard_surface:set_process(false)
 if plan.kind=="clear":return
 wind_profile=wind_for_seed(int(n.get("seed",0)),plan.kind=="storm")
 rain_mat=ShaderMaterial.new();rain_mat.shader=RAIN_SHADER
 var quad:=QuadMesh.new();quad.size=Vector2(.008,1.)
 rain_mat.set_shader_parameter("quarry",quarry)
 var rng:=RandomNumberGenerator.new();rng.seed=70649
 var rain_points:Array[Transform3D]=[]
 for i in (520 if high else 252):
  var at:=Vector3(rng.randf_range(-16.,16.) if quarry else rng.randf_range(-10.6,10.6),rng.randf_range(.15,6.65),rng.randf_range(-27.,5.) if quarry else rng.randf_range(-23.,5.8))
  # Preserve the former random stream for the unchanged wetness/splash layout.
  var _retired_tilt:=rng.randf_range(-.27,-.14)
  var basis:=Basis.from_scale(Vector3(rng.randf_range(.65,1.15),rng.randf_range(.85,1.15),1))
  rain_points.append(Transform3D(basis,at))
 drops=_batch("YardRain",quad,rain_mat,rain_points,AABB(Vector3(-17.,-1.,-29.),Vector3(36.,8.,35.)) if quarry else AABB(Vector3(-13.,-1.,-25.),Vector3(26.,8.,32.)))
 wet_mat=ShaderMaterial.new();wet_mat.shader=GUARD_PUDDLE_SHADER if guard_yard_surface else PUDDLE_SHADER
 var plane:=PlaneMesh.new();plane.size=Vector2(1.,1.)
 var ponds:Array[Transform3D]=[]
 var wet_points:=[Vector4(.42,-7.90,2.02,.91),Vector4(-1.65,-7.95,1.72,.59),Vector4(1.62,-9.41,1.72,.92),Vector4(-2.44,-11.74,2.25,1.11),
  Vector4(1.18,-13.02,1.38,.83),Vector4(-.69,-15.08,2.28,.97),Vector4(3.21,-17.87,2.34,1.05),
  Vector4(1.36,-20.32,2.7,.74),Vector4(-4.4,-20.64,4.2,1.17),Vector4(-3.65,1.38,1.65,.72),Vector4(-4.25,4.85,1.48,.77),Vector4(4.75,2.95,1.36,.62),Vector4(-.91,2.35,1.2,.73),Vector4(5.55,5.25,.84,.59)]
 if quarry:wet_points=[Vector4(4.21,-.37,1.83,.56),Vector4(-2.31,-.85,1.72,.59),Vector4(7.2,1.4,1.46,1.27),Vector4(-6.34,-1.69,1.11,.75)]
 for row:Vector4 in wet_points:
  var y:=.027 if guard_yard_surface and row.y>-.6 else (.047 if row.y> -19. else (.078 if guard_yard_surface else .074))
  ponds.append(Transform3D(Basis(Vector3.UP,rng.randf_range(-.7,.7)).scaled(Vector3(row.z,1.,row.w)),Vector3(row.x,y,row.y)))
 wet=_batch("RainPuddles",plane,wet_mat,ponds,AABB(Vector3(-9.,0.,-4.),Vector3(18.,1.,8.)) if quarry else AABB(Vector3(-8.,0.,-24.),Vector3(16.,1.,30.)))
 var damp_patch:=MeshInstance3D.new();damp_patch.name="DampPavingSkin"
 damp_patch.mesh=plane;damp_patch.position=Vector3(0.,.044,-12.15);damp_patch.scale=Vector3(8.7,1.,12.6)
 if quarry:damp_patch.position=Vector3(5.,.04,-.65);damp_patch.scale=Vector3(4.,1.,2.)
 damp_patch.material_override=wet_mat;damp_patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var damp_skin:=wet_mat.duplicate() as ShaderMaterial;damp_skin.set_shader_parameter("broad_wetness",true)
 damp_patch.material_override=damp_skin;wet.add_child(damp_patch)
 if guard_yard_surface:damp_patch.hide() # actual PBR hardstanding owns broad wetness
 splash_mat=ShaderMaterial.new();splash_mat.shader=SPLASH_SHADER
 var impacts:Array[Transform3D]=[]
 # One cheap batch on the two hardstanding areas; not a physics particle per drop.
 for i in (130 if high else 54):
  var rear:=i%4==0
  var x:=rng.randf_range(-4.0,4.0) if rear else rng.randf_range(-6.3,6.3)
  var z:=rng.randf_range(-.55,5.30) if rear else rng.randf_range(-18.9,-5.7)
  if quarry:
   x=rng.randf_range(3.0,9.0) if rear else rng.randf_range(-9.,-2.7)
   z=rng.randf_range(-2.8,4.45)
  var r:=rng.randf_range(.085,.20)
  impacts.append(Transform3D(Basis.from_scale(Vector3(r,1.,r)),Vector3(x,.027 if guard_yard_surface and rear else .049,z)))
 splash=_batch("RainImpactRings",plane,splash_mat,impacts,AABB(Vector3(-11.,0.,-4.),Vector3(22.,1.,8.)) if quarry else AABB(Vector3(-7.,0.,-20.),Vector3(14.,1.,27.)))
 lightning=OmniLight3D.new();lightning.name="DistantLightning"
 lightning.position=Vector3(-8.,12.5,-16.);lightning.light_color=Color("#c5d6ff")
 lightning.omni_range=63.;lightning.omni_attenuation=.72;lightning.shadow_enabled=false
 add_child(lightning)
 observe(n.seconds)

func _batch(id:String,mesh:Mesh,mat:Material,poses:Array[Transform3D],bounds:AABB)->MultiMeshInstance3D:
 var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh
 mm.instance_count=poses.size();mm.custom_aabb=bounds
 for i in poses.size():mm.set_instance_transform(i,poses[i])
 var node:=MultiMeshInstance3D.new();node.name=id;node.multimesh=mm;node.material_override=mat
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node)
 return node

func observe(seconds:float)->void:
 var sampled:=snapshot(plan,seconds);rain=sampled.x;rumble=sampled.y;flash=sampled.z;strike=int(sampled.w)
 if not is_instance_valid(drops):return
 drops.visible=rain>.01
 if guard_yard_surface and is_processing()!=drops.visible:set_process(drops.visible)
 var rf:=Vector2(rain,flash)
 if drops.visible:
  visual_sample=seconds;_rain_motion(seconds)
  if not guard_yard_surface or rf!=last_drop_state:
   rain_mat.set_shader_parameter("rain_amount",rain)
   rain_mat.set_shader_parameter("flash",flash)
   last_drop_state=rf
 splash.visible=rain>.06
 if splash.visible:
  splash_mat.set_shader_parameter("time_seconds",seconds)
  if not guard_yard_surface or rf!=last_splash_state:
   splash_mat.set_shader_parameter("rain_amount",rain)
   splash_mat.set_shader_parameter("flash",flash)
   last_splash_state=rf
 var damp:=smoothstep(float(plan.start),float(plan.start)+30.,seconds)*(1.-smoothstep(float(plan.end),float(plan.end)+40.,seconds))
 if guard_yard_surface and get_parent().has_method("set_yard_conditions"):get_parent().set_yard_conditions(damp,rain)
 wet.visible=damp>.01
 if wet.visible:
  if guard_yard_surface:
   # The second broad material is permanently hidden in the guard yard;
   # actual pavement already receives dampness via set_yard_conditions.
   wet_mat.set_shader_parameter("watch_seconds",seconds)
   var power:float=get_parent().practical_dial if get_parent().power_available else 0.
   var frame:=Vector4(damp,rain,flash,power)
   if frame!=last_wet_state:
    wet_mat.set_shader_parameter("wetness",damp)
    wet_mat.set_shader_parameter("rain_amount",rain)
    wet_mat.set_shader_parameter("flash",flash)
    wet_mat.set_shader_parameter("lamp_power",power)
    last_wet_state=frame
  else:
   for m:ShaderMaterial in [wet_mat,wet.get_child(0).material_override]:
    m.set_shader_parameter("watch_seconds",seconds)
    m.set_shader_parameter("wetness",damp)
    m.set_shader_parameter("rain_amount",rain)
    m.set_shader_parameter("flash",flash)
 lightning.visible=flash>.005
 if lightning.visible:lightning.light_energy=flash*1.10

# A loading-only projection. Use the actual mounted materials and MultiMeshes
# with representative nonzero values: showing the dry nodes alone leaves the
# transparent wet/splash passes and the storm light unused on first gameplay.
func begin_render_warmup()->Dictionary:
 if not is_instance_valid(drops):return {}
 var saved:Dictionary={"nodes":[],"params":[],"energy":lightning.light_energy}
 for n:Node3D in [drops,wet,splash,lightning]:saved.nodes.append([n,n.visible])
 var sample_time:float=float(plan.start)+31.
 var flow:=wind_sample(wind_profile,sample_time)
 var pulse:=.65 if plan.kind=="storm" else 0.
 var rain_sample:=.85
 var yard=get_parent()
 if guard_yard_surface and yard.has_method("set_yard_conditions"):
  saved["yard"]=[yard.last_wetness,yard.rain_strength]
  yard.set_yard_conditions(.8,rain_sample)
 _warm_uniforms(saved.params,rain_mat,{"watch_seconds":sample_time,"rain_amount":rain_sample,"flash":pulse,
  "wind_velocity":Vector2(flow.x,flow.y),"wind_displacement":Vector2(flow.z,flow.w)})
 _warm_uniforms(saved.params,splash_mat,{"time_seconds":sample_time,"rain_amount":rain_sample,"flash":pulse})
 for m:ShaderMaterial in [wet_mat,wet.get_child(0).material_override]:
  _warm_uniforms(saved.params,m,{"watch_seconds":sample_time,"wetness":.8,"rain_amount":rain_sample,"flash":pulse})
  if guard_yard_surface:_warm_uniforms(saved.params,m,{"lamp_power":1.})
 drops.show();wet.show();splash.show()
 lightning.visible=pulse>0.;lightning.light_energy=pulse*1.10
 return saved

func _warm_uniforms(saved:Array,material:ShaderMaterial,values:Dictionary)->void:
 for parameter:String in values:
  saved.append([material,parameter,material.get_shader_parameter(parameter)])
  material.set_shader_parameter(parameter,values[parameter])

func end_render_warmup(saved:Dictionary)->void:
 if saved.is_empty():return
 for row:Array in saved.params:row[0].set_shader_parameter(row[1],row[2])
 for row:Array in saved.nodes:row[0].visible=row[1]
 lightning.light_energy=saved.energy
 if saved.has("yard"):
  var yard=get_parent()
  yard.set_yard_conditions(maxf(0.,float(saved.yard[0])),float(saved.yard[1]))
  yard.last_wetness=saved.yard[0]
