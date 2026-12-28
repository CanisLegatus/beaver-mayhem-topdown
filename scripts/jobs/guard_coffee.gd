extends Node3D
## A paid, physical hand brew. The watch owns the clock and the wallet.
const PRICE:=5
const ROUNDS:=3
const SETUP:=.70
const WET:=4.0
const DRAIN:=1.30
const DISCARD:=1.85
const SWEET:=.064
const GREY:=.215
const BAG:=preload("res://assets/jobs/guard/keeper-drip-filter.glb")
const SINK:=Vector3(.52,1.34,-4.24)
const SPOUT:=Vector3(.132,.143,0.)
var bag:Node3D
var clean_mesh:MeshInstance3D
var extract_mesh:MeshInstance3D
var bloom:MeshInstance3D
var clean:ImmediateMesh
var extract:ImmediateMesh
var clean_material:StandardMaterial3D
var extract_material:StandardMaterial3D
var bloom_material:StandardMaterial3D
var phase:="idle"
var elapsed:=0.0
var finished_pours:=0
var accurate:=0
var locked:=0
var locked_needle:=0.0
var amount:=0.0
var ending_reason:=""
var task_light:SpotLight3D

func setup()->void:
 bag=BAG.instantiate() as Node3D
 add_child(bag)
 clean=ImmediateMesh.new()
 extract=ImmediateMesh.new()
 clean_material=_water(Color(.70,.83,.85,.67))
 extract_material=_water(Color(.64,.31,.10,.85))
 clean_mesh=_mesh(clean,clean_material)
 extract_mesh=_mesh(extract,extract_material)
 var patch:=PlaneMesh.new()
 patch.size=Vector2(.035,.029)
 bloom_material=_water(Color(.23,.083,.031,.0))
 bloom=_mesh(patch,bloom_material)
 bloom.hide();bag.hide()
 # A short, shadow-free bounce from the existing warm desk lamp. It is
 # disabled on blackout and is never part of the window/yard lighting.
 task_light=SpotLight3D.new();task_light.name="CoffeeDeskBounce"
 var eye:=Vector3(1.117,1.17,-3.64)
 task_light.transform=Transform3D(Basis.looking_at(Vector3(1.409,.923,-3.846)-eye),eye)
 task_light.spot_range=.80;task_light.spot_attenuation=1.1
 task_light.spot_angle=38.;task_light.spot_angle_attenuation=.72
 task_light.light_color=Color("#ffe3b6");task_light.light_energy=0.
 add_child(task_light)

func _water(color:Color)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=color;m.roughness=.21;m.metallic=.06
 m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 m.shading_mode=BaseMaterial3D.SHADING_MODE_PER_PIXEL
 m.cull_mode=BaseMaterial3D.CULL_DISABLED
 return m

func _mesh(mesh:Mesh,mat:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new()
 n.mesh=mesh;n.material_override=mat
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(n)
 return n

func active()->bool:return phase in ["setup","pour","drain"]
func spoiled()->bool:return phase=="spoiled"
func disposing()->bool:return phase=="discard"
func showing_qte()->bool:return phase=="pour"
func playable()->bool:return showing_qte() and locked==0

func camera_pose(cup_at:Vector3)->Transform3D:
 var target:=cup_at+Vector3(-.118,.135,-.028)
 var eye:=cup_at+Vector3(-.403,.538,.404)
 return Transform3D(Basis.looking_at(target-eye),eye)

func light(enabled:bool)->void:
 task_light.light_energy=.81 if enabled else 0.

func begin()->bool:
 if phase!="idle":return false
 finished_pours=0;accurate=0;locked=0;amount=0.0
 ending_reason=""
 _phase("setup")
 return true

func needle()->float:
 if locked!=0:return locked_needle
 # Sweep direction and pace differ each pour; every full window crosses all grades.
 var pace:float=[1.93,2.24,2.51][finished_pours]
 var start:float=[.04,1.98,.12][finished_pours]
 return 1.0-absf(fposmod(start+elapsed*pace,2.0)-1.0)

static func grade(mark:float)->int:
 var distance:=absf(mark-.5)
 if distance<=SWEET:return 2
 if distance<=GREY:return 1
 return -1

func latch()->bool:
 if not playable():return false
 locked_needle=needle()
 locked=grade(locked_needle)
 if locked<0:
  spoil("Мимо. Пролив сорван.")
 elif locked==2:accurate+=1
 return true

func spoil(reason:String)->void:
 if not active():return
 ending_reason=reason
 amount=maxf(.045,amount)
 _phase("spoiled")

func discard()->bool:
 if not spoiled():return false
 _phase("discard")
 return true

func _phase(next:String)->void:
 phase=next;elapsed=0.0
 if next=="pour":
  locked=0;locked_needle=0.0

func advance(dt:float)->void:
 # Preserve unused frame time at a phase boundary. A successful water pass is
 # precisely WET seconds in active game time, rather than one frame longer.
 var remains:=maxf(0.0,dt)
 while remains>0.000001:
  var duration:float=SETUP if phase=="setup" else WET if phase=="pour" else DRAIN if phase=="drain" else DISCARD if phase=="discard" else INF
  var slice:=minf(remains,maxf(0.0,duration-elapsed))
  elapsed+=slice;remains-=slice
  if phase=="pour":
   amount=maxf(amount,(finished_pours+smoothstep(.06,WET,elapsed)*.32)/float(ROUNDS))
  elif phase=="drain":
   amount=(finished_pours+lerpf(.32,1.0,smoothstep(0.0,DRAIN,elapsed)))/float(ROUNDS)
  if elapsed<duration-0.000001:return
  match phase:
   "setup":_phase("pour")
   "pour":
    if locked==0:spoil("Не успел попасть в зону пролива.")
    else:_phase("drain")
   "drain":
    finished_pours+=1
    if finished_pours<ROUNDS:_phase("pour")
    elif accurate>0:_phase("ready")
    else:spoil("Все проливы неточные. Нужен хотя бы один точный.")
   "discard":
    amount=0.0;_phase("idle")
   _:return

static func orbit_angle(seconds:float)->float:
 var u:=clampf(seconds/WET,0.,1.)
 # Ease in and out so the spout never snaps when it stops to let water drain.
 return TAU*u*u*(3.0-2.0*u)

static func orbit_offset(seconds:float)->Vector3:
 var a:=orbit_angle(seconds)
 return Vector3(.015*cos(a),.0014*sin(a*2.0),.015*sin(a))

func _tube(target:ImmediateMesh,start:Vector3,finish:Vector3,radius:float,bend:float,pulse:float)->void:
 # Gravity shapes the falling line, while a traveling ripple changes its outline.
 var previous:=PackedVector3Array()
 var direction:=(finish-start).normalized()
 var x:=direction.cross(Vector3.FORWARD).normalized()
 if x.length_squared()<.5:x=Vector3.RIGHT
 var z:=direction.cross(x).normalized()
 target.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 for j in 9:
  var f:=float(j)/8.0
  var centre:=start.lerp(finish,f)+Vector3(0,bend*sin(f*PI),.003*sin(f*9.0+pulse)*sin(f*PI))
  var thickness:=radius*lerpf(1.,.62,f)*(1.0+.17*sin(f*18.-pulse))
  var row:=PackedVector3Array()
  for w in 7:
   var a:=float(w)*TAU/7.
   row.append(centre+thickness*(x*cos(a)+z*sin(a)))
  if j>0:
   for w in 7:
    var k:=(w+1)%7
    for p:Vector3 in [previous[w],row[w],row[k],previous[w],row[k],previous[k]]:
     var side:=(p-centre).slide(direction).normalized()
     target.surface_set_normal(side)
     target.surface_add_vertex(p)
  previous=row
 target.surface_end()

func render(kettle:Node3D,cup:Node3D,fill:MeshInstance3D,base_kettle:Vector3,base_cup:Vector3,clock:float)->void:
 clean.clear_surfaces();extract.clear_surfaces()
 var bag_shift:=smoothstep(0.,SETUP,elapsed) if phase=="setup" else 1.0
 if phase in ["ready","spoiled"]:bag_shift=1.0-smoothstep(.22,.74,elapsed)
 if not disposing():
  base_cup+=Vector3(-.010,0.,.011)*bag_shift
  cup.position=base_cup
 bag.visible=active() or (phase=="spoiled" and elapsed<.65) or (phase=="ready" and elapsed<.65)
 var retract:=smoothstep(.12,.65,elapsed) if phase in ["ready","spoiled"] else 0.0
 var open:=smoothstep(.0,.52,elapsed) if phase=="setup" else 1.0
 var settle:=1.-open
 bag.position=base_cup+Vector3(.105*retract-.075*settle,.085+.039*sin(PI*retract)+.046*settle,-.022*retract+.067*settle)
 bag.rotation=Vector3(.29*settle,.73*settle,-.49*retract+.32*settle)
 bag.scale=Vector3(lerpf(.76,1.,open),1.,lerpf(.64,1.,open))
 var extract_amount:=amount
 bloom.hide()
 if active():
  var lift:=smoothstep(0.,SETUP,elapsed) if phase=="setup" else 1.0
  var tilt_mix:=lift
  if phase=="drain":
   tilt_mix=1.0-smoothstep(0.,.28,elapsed)
   if finished_pours<ROUNDS-1:
    tilt_mix=maxf(tilt_mix,smoothstep(DRAIN-.30,DRAIN,elapsed))
    lift=.55+.45*tilt_mix
   else:lift=1.0-smoothstep(.15,DRAIN-.18,elapsed)
  var wet:=phase=="pour"
  var pass_time:=elapsed if wet else 0.0
  var a:=orbit_angle(pass_time)
  var wobble:=orbit_offset(pass_time)
  var touch:=base_cup+Vector3(0,.085-.007,0)+wobble
  var drain_start:=base_cup+Vector3(0,.057,0)
  var drain_end:=base_cup+Vector3(0,.019+.041*amount,0)
  var wanted_spout:=base_cup+Vector3(-.015,.26,-.006)+wobble
  var tilt:=-.54*tilt_mix
  kettle.rotation=Vector3(.040*sin(a)*lift,0.,tilt)
  kettle.position=base_kettle.lerp(wanted_spout-kettle.basis*SPOUT,lift)
  if wet:
   _tube(clean,kettle.position+kettle.basis*SPOUT,touch,.00245,.012,clock*22.)
  if wet or phase=="drain":
   bloom.show()
   bloom.position=base_cup+Vector3(0,.0763+.002*sin(a),0)
   bloom.rotation.y=a*.45
   bloom_material.albedo_color.a=.74 if wet else lerpf(.74,.04,smoothstep(0.,DRAIN,elapsed))
  if (wet and elapsed>.31) or (phase=="drain" and (elapsed<.77 or sin(elapsed*38.)>.53)):
   var strength:=.00155 if wet else lerpf(.00161,.00054,elapsed/DRAIN)
   var end:=drain_end if wet or elapsed<.77 else drain_start.lerp(drain_end,clampf(elapsed/DRAIN,.1,1.))
   _tube(extract,drain_start,end,strength,.0,clock*24.)
 elif disposing():
  var move:=smoothstep(0.0,.62,elapsed)
  var return_cup:=smoothstep(1.34,DISCARD,elapsed)
  var tilt:=smoothstep(.58,.78,elapsed)*(1.0-smoothstep(1.19,1.46,elapsed))
  cup.position=base_cup.lerp(SINK,move*(1.0-return_cup))+Vector3(0,.069*sin(move*PI),0)
  cup.rotation.x=-1.24*tilt
  if elapsed>=.76 and elapsed<1.26:
   var rim:=cup.position+cup.basis*Vector3(0,.084,-.041)
   _tube(extract,rim,rim+Vector3(.012,-.30,-.20),.0058*(1.-smoothstep(.90,1.27,elapsed))+.0005,.029,clock*25.)
  extract_amount=amount*(1.0-smoothstep(.72,1.24,elapsed))
 fill.visible=extract_amount>.012
 fill.position.y=.019+.041*extract_amount

func warm_preview(at:Vector3,enabled:bool)->void:
 bag.position=at+Vector3(0,.085,0);bag.rotation=Vector3.ZERO;bag.scale=Vector3.ONE;bag.visible=enabled
 if not enabled:
  clean.clear_surfaces();extract.clear_surfaces();bloom.hide()
  return
 _tube(clean,at+Vector3(-.01,.26,0),at+Vector3(0,.076,0),.0025,.012,1.)
 _tube(extract,at+Vector3(0,.057,0),at+Vector3(0,.021,0),.0014,0.,1.)
 bloom.position=at+Vector3(0,.077,0);bloom_material.albedo_color.a=.35;bloom.show()
