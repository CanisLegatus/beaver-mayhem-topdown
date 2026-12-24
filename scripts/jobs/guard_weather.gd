extends Node3D
## Entire weather state is a projection of the durable shift seed and clock.
## One batched streak draw, at most eight depth-tested puddles and one
## shadowless local lightning light. Nothing in the city scene is updated.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const RAIN_SHADER=preload("res://scripts/jobs/guard_rain.gdshader")
const PUDDLE_SHADER=preload("res://scripts/jobs/guard_wet_ground.gdshader")
var state:Dictionary
var plan:Dictionary
var rain:=0.
var rumble:=0.
var flash:=0.
var strike:=-1
var drops:MultiMeshInstance3D
var wet:MultiMeshInstance3D
var rain_mat:ShaderMaterial
var wet_mat:ShaderMaterial
var lightning:OmniLight3D

static func forecast(seed_value:int)->Dictionary:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard/weather/v1",seed_value])
 var mood:=rng.randi_range(0,99)
 if mood<38:return {"kind":"clear","start":0.0,"end":0.0,"strikes":[]}
 var start:=rng.randf_range(38.,308.)
 var end:=minf(699.,start+rng.randf_range(154.,330.))
 var kind:="rain" if mood<73 else "storm"
 var strikes:Array[float]=[]
 if kind=="storm":
  var t:=start+rng.randf_range(12.,27.)
  while t<end-10.:
   strikes.append(t);t+=rng.randf_range(29.,61.)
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
   # Only one restrained 120ms flash; separate finite thunder wave.
   lightning_flash=maxf(lightning_flash,(1.-smoothstep(0.,.12,delta))*.70)
   rumbles=maxf(rumbles,smoothstep(.6,.9,delta)*(1.-smoothstep(3.,6.8,delta)))
 # Encode visual flash and current strike separately; wetness is sampled
 # independently so standing water stays briefly after the rain.
 return Vector4(r,rumbles,lightning_flash,float(current))

static func step_heard(n:Dictionary,rain_amount:float,rumble_amount:float,outside:bool)->bool:
 if Watch.visitor_style(n)!="rush":return false
 var score:=Watch.step_gain_db(n)-(0. if outside else 6.)-rain_amount*14.-rumble_amount*20.
 return score>=-18.

static func step_mask_db(rain_amount:float,rumble_amount:float)->float:
 return rain_amount*12.+rumble_amount*21.

func setup(n:Dictionary,high:bool)->void:
 state=n;plan=forecast(int(n.get("seed",0)))
 if plan.kind=="clear":return
 rain_mat=ShaderMaterial.new();rain_mat.shader=RAIN_SHADER
 var quad:=QuadMesh.new();quad.size=Vector2(.016,.44)
 var rng:=RandomNumberGenerator.new();rng.seed=70649
 var rain_points:Array[Transform3D]=[]
 for i in (260 if high else 132):
  var at:=Vector3(rng.randf_range(-10.6,10.6),rng.randf_range(.15,5.25),rng.randf_range(-22.,-4.9))
  var basis:=Basis(Vector3.BACK,rng.randf_range(-.27,-.14)).scaled(Vector3(rng.randf_range(.65,1.15),rng.randf_range(.57,1.5),1))
  rain_points.append(Transform3D(basis,at))
 drops=_batch("YardRain",quad,rain_mat,rain_points,AABB(Vector3(-13.,-1.,-24.),Vector3(26.,8.,20.)))
 wet_mat=ShaderMaterial.new();wet_mat.shader=PUDDLE_SHADER
 var plane:=PlaneMesh.new();plane.size=Vector2(1.,1.)
 var ponds:Array[Transform3D]=[]
 for row:Vector4 in [Vector4(-1.65,-7.95,1.72,.59),Vector4(1.62,-9.41,1.72,.92),Vector4(-2.44,-11.74,2.25,1.11),
  Vector4(1.18,-13.02,1.38,.83),Vector4(-.69,-15.08,2.28,.97),Vector4(3.21,-17.87,2.34,1.05),
  Vector4(1.36,-20.32,2.7,.74),Vector4(-4.4,-20.64,4.2,1.17)]:
  var y:=.047 if row.y> -19. else .074
  ponds.append(Transform3D(Basis(Vector3.UP,rng.randf_range(-.7,.7)).scaled(Vector3(row.z,1.,row.w)),Vector3(row.x,y,row.y)))
 wet=_batch("RainPuddles",plane,wet_mat,ponds,AABB(Vector3(-8.,0.,-24.),Vector3(16.,1.,18.)))
 lightning=OmniLight3D.new();lightning.name="DistantLightning"
 lightning.position=Vector3(-3.3,7.5,-11.9);lightning.light_color=Color("#abc6ff")
 lightning.omni_range=19.;lightning.shadow_enabled=false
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
 if drops.visible:
  rain_mat.set_shader_parameter("watch_seconds",seconds)
  rain_mat.set_shader_parameter("rain_amount",rain)
 var damp:=smoothstep(float(plan.start),float(plan.start)+30.,seconds)*(1.-smoothstep(float(plan.end),float(plan.end)+40.,seconds))
 wet.visible=damp>.01
 if wet.visible:
  wet_mat.set_shader_parameter("watch_seconds",seconds)
  wet_mat.set_shader_parameter("wetness",damp)
  wet_mat.set_shader_parameter("rain_amount",rain)
 lightning.visible=flash>.005
 if lightning.visible:lightning.light_energy=flash*.53
