extends Node3D
## Stage outside the same guard booth. Every bag and visible visitor is
## geometry keyed to the authoritative night state, not a random animation.
var bags:Array[Node3D]=[]
var sack_spots:Array[Vector3]=[]
var thief:Node3D
var thief_legs:Array[Node3D]=[]
var thief_arms:Array[Node3D]=[]
var dogs:Array[Node3D]=[]
var lamp:OmniLight3D
var ground:StandardMaterial3D
var prev_stage:=""
var flee_from:=Vector3.ZERO
var escape_from:=Vector3.ZERO
var flee_index:=-1
var flash:=0.0
var recovery:Dictionary={}
var lamp_glass:StandardMaterial3D
var render_key:=[]
var relight_at:=-1.0
var visual_updates:=0
const Watch=preload("res://scripts/jobs/guard_night.gd")
const SACK_Z:=-10.3
const SACK_CENTER:=Vector3(0,0,SACK_Z)
const MAX_BAGS:=6
const OPEN_LINE:=-16.1
const FENCE_D:=.195

func _mat(c:String,roughness:=.88)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=Color(c);m.roughness=roughness
 return m

func textured(file:String,tint:String,frequency:=1.0,roughness:=.88)->StandardMaterial3D:
 var m:=_mat(tint,roughness)
 var path:="res://assets/jobs/guard/"+file+".png"
 if ResourceLoader.exists(path):m.albedo_texture=load(path)
 m.uv1_triplanar=true
 m.uv1_scale=Vector3.ONE*frequency
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return m

func _batch(poses:Array[Transform3D],m:Material)->void:
 if poses.is_empty():return
 var mesh:=BoxMesh.new()
 var batch:=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=mesh
 batch.instance_count=poses.size()
 for i in poses.size():batch.set_instance_transform(i,poses[i])
 var inst:=MultiMeshInstance3D.new();inst.multimesh=batch;inst.material_override=m;add_child(inst)

func _box(p:Node3D,at:Vector3,size:Vector3,m:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new()
 var shape:=BoxMesh.new();shape.size=size;n.mesh=shape
 n.position=at;n.material_override=m;p.add_child(n);return n

func _ball(p:Node3D,at:Vector3,size:Vector3,m:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new()
 var shape:=SphereMesh.new();shape.radius=.5;shape.height=1.0;shape.radial_segments=12;shape.rings=7
 n.mesh=shape;n.scale=size;n.position=at;n.material_override=m;p.add_child(n);return n

func _sack(i:int,dark:Material,seam:Material)->Node3D:
 var n:=Node3D.new();add_child(n)
 var shade:float=1.0+float(i%3)*.10
 _ball(n,Vector3(0,.24,0),Vector3(.67,.47,.62)*shade,dark)
 _ball(n,Vector3(-.095,.36,.016),Vector3(.44,.32,.46)*shade,dark)
 _ball(n,Vector3(-.027,.52,.006),Vector3(.23,.22,.24),dark)
 var tie:=_box(n,Vector3(-.036,.52,.019),Vector3(.24,.033,.25),seam)
 tie.rotation.z=-.12
 var folded:=_box(n,Vector3(-.15,.51,.055),Vector3(.09,.022,.042),seam)
 folded.rotation.z=.43
 return n

func _thief(coat:Material,boots:Material,fuzz:Material,pale:Material)->Node3D:
 var n:=Node3D.new();add_child(n)
 _ball(n,Vector3(0,.66,0),Vector3(.47,.67,.40),coat)
 _ball(n,Vector3(0,1.08,-.035),Vector3(.42,.40,.39),fuzz)
 for side in [-1,1]:
  _ball(n,Vector3(.155*side,1.255,-.01),Vector3(.13,.14,.12),fuzz)
  _box(n,Vector3(.079*side,1.13,-.218),Vector3(.085,.074,.032),boots)
  _box(n,Vector3(.047*side,.988,-.217),Vector3(.05,.074,.041),pale)
  var leg:=Node3D.new();leg.position=Vector3(.12*side,.46,0);n.add_child(leg)
  _box(leg,Vector3(0,-.19,0),Vector3(.128,.38,.147),boots)
  _box(leg,Vector3(0,-.39,-.06),Vector3(.145,.105,.22),boots);thief_legs.append(leg)
  var arm:=Node3D.new();arm.position=Vector3(.215*side,.81,0);n.add_child(arm)
  _ball(arm,Vector3(0,-.19,.01),Vector3(.14,.37,.15),coat);thief_arms.append(arm)
 _ball(n,Vector3(0,.28,.26),Vector3(.34,.11,.44),boots)
 return n

func _dog(body:Material,pale:Material)->Node3D:
 var n:=Node3D.new();add_child(n)
 _ball(n,Vector3(0,.27,0),Vector3(.29,.34,.61),body)
 _ball(n,Vector3(0,.40,-.28),Vector3(.22,.25,.24),body)
 _ball(n,Vector3(0,.36,-.395),Vector3(.14,.13,.16),pale)
 for x in [-.102,.102]:
  for z in [-.17,.17]:_box(n,Vector3(x,.124,z),Vector3(.08,.248,.082),body)
  _box(n,Vector3(x,.52,-.27),Vector3(.072,.11,.072),body)
 _box(n,Vector3(0,.33,.32),Vector3(.08,.08,.23),body)
 return n

var traffic:Node3D
var traffic_glow:StandardMaterial3D
var beams:Array[SpotLight3D]=[]

func update_traffic(seconds:float)->void:
 var period:=floori(seconds/66.)
 var within:=fposmod(seconds,66.)-(17.5+float(posmod(period*17,25)))
 traffic.visible=within>=0.0 and within<=5.2
 if not traffic.visible:return
 var east:=period%2==0
 traffic.position=Vector3(lerpf(-19.,19.,within/5.2)*(1. if east else -1.),.08,-20.56 if east else -22.84)
 traffic.rotation.y=0.0 if east else PI
 var light_up:=darkness(seconds)>.14
 traffic_glow.emission_energy_multiplier=1.95 if light_up else .10
 for beam in beams:beam.visible=light_up

func setup(_high_quality:=true)->void:
 add_child(preload("res://assets/jobs/guard/waste-yard.glb").instantiate())
 var burlap:=textured("burlap","#e5d7ae",1.65)
 var rope:=_mat("#b79c62")
 var coat:=_mat("#58616c")
 var fur:=_mat("#79442e")
 var boot:=_mat("#342925")
 var pale:=_mat("#eddfba")
 var dog_mat:=_mat("#3a251f")
 lamp=OmniLight3D.new();lamp.position=Vector3(2.36,3.37,-9.60);lamp.light_color=Color("#ffc984")
 lamp.omni_range=10.5;lamp.omni_attenuation=1.24;add_child(lamp)
 lamp_glass=_mat("#fed99a",.44)
 lamp_glass.emission_enabled=true;lamp_glass.emission=Color("#ffb062")
 _box(self,Vector3(2.36,3.34,-9.60),Vector3(.32,.026,.13),lamp_glass)
 traffic=preload("res://assets/jobs/guard/passing-car.glb").instantiate();add_child(traffic);traffic.hide()
 traffic_glow=_mat("#ffe4a3")
 traffic_glow.emission_enabled=true;traffic_glow.emission=Color("#ffe3a3")
 for side in [-1,1]:
  _box(traffic,Vector3(2.129,.76,.53*side),Vector3(.035,.12,.19),traffic_glow)
  if side==1 and not _high_quality:continue
  var beam:=SpotLight3D.new();beam.position=Vector3(2.16,.728,.53*side)
  beam.rotation_degrees=Vector3(-8,-90,0);beam.light_color=Color("#ffe1a3")
  beam.light_energy=2.66;beam.spot_range=9.7;beam.spot_angle=29;traffic.add_child(beam);beams.append(beam)
 for i in range(MAX_BAGS):
  var row:=i/3
  var x:float=float(i%3-1)*.70+.14*row
  var at:=Vector3(x,0,SACK_Z-float(row)*.57)
  sack_spots.append(at)
  var obj:=_sack(i,burlap,rope);bags.append(obj);obj.position=at
 thief=_thief(coat,boot,fur,pale);thief.hide()
 for i in range(2):
  var hound:=_dog(dog_mat,pale);hounds_reset(hound);dogs.append(hound)

func hounds_reset(dog:Node3D)->void:
 dog.hide()

func darkness(real_seconds:float)->float:
 # Express lighting in simulated minutes after 20:00. Squaring the
 # active-time scale would otherwise make the new 12-minute shift dawn early.
 var minutes:=780.0*clampf(real_seconds/Watch.DURATION,0.0,1.0)
 return smoothstep(25.0,169.0,minutes)*(1.0-smoothstep(535.0,755.0,minutes))

func light_for(real_seconds:float)->Color:
 var start:=Color("#e2af7a")
 var moon:=Color("#5685b3")
 var dawn:=Color("#e8bc83")
 var minutes:=780.0*clampf(real_seconds/Watch.DURATION,0.0,1.0)
 return start.lerp(moon,smoothstep(25.0,169.0,minutes)).lerp(dawn,smoothstep(535.0,755.0,minutes))

func visitor_entrance(index:int)->Vector3:
 var side:float=-1.0 if index%2==0 else 1.0
 return Vector3(side*(4.35+float(index%3)*.70),0,OPEN_LINE-double_alt(index)*1.8)

func double_alt(index:int)->float:return float(index%2)

func visitor_exit(index:int)->Vector3:
 var side:float=-1.0 if index%2==0 else 1.0
 return Vector3(side*(5.2+float((index+1)%3)*.53),0,-18.0)

func arc(from:Vector3,to:Vector3,prog:float,bend:float)->Vector3:
 var p:=clampf(prog,0.0,1.0)
 var at:=from.lerp(to,p)
 at.x+=sin(p*PI)*bend
 return at

func observe(n:Dictionary,dt:float)->void:
 var seconds:float=n.get("seconds",0.0)
 update_traffic(seconds)
 var stage:=str(n.get("stage","quiet"))
 var index:=int(n.get("index",0))
 var lost:=clampi(int(n.get("lost",0)),0,MAX_BAGS)
 var progress:=clampf(float(n.get("progress",0.0)),0.0,1.0)
 var bag_id:=mini(lost,MAX_BAGS-1)
 var from:=visitor_entrance(index)
 var toward:=sack_spots[bag_id]+Vector3(0,0,.33)
 var exit:=visitor_exit(index)
 if absf(seconds-relight_at)>.12 or relight_at<0.0:
  relight_at=seconds
  var d:=darkness(seconds)
  lamp.light_energy=lerpf(.43,1.59,d)
  lamp_glass.emission_energy_multiplier=lerpf(.38,1.42,d)
 flash=move_toward(flash,0.0,dt*1.6)
 if flash>0.01:lamp.light_energy=maxf(lamp.light_energy,1.0+flash*.58)
 if stage=="flee" and prev_stage=="carry" and lost<MAX_BAGS:
  var picked:Node3D=bags[bag_id]
  var at:Vector3=picked.position
  var settle:=Vector3(at.x,0,at.z)
  recovery={"id":bag_id,"from":at,"ground":settle,"tail":clampf(settle.distance_to(sack_spots[bag_id])/3.5,.32,2.2),"elapsed":0.0}
 var key:=[stage,index,lost]
 if key!=render_key:
  render_key=key;visual_updates+=1
  for i in range(MAX_BAGS):
   bags[i].visible=i>=lost
   if i!=int(recovery.get("id",-1)):
    bags[i].position=sack_spots[i]
    bags[i].rotation=Vector3.ZERO
 var moving:=stage in ["approach","carry","flee","escaped"]
 thief.visible=moving
 var speed:=1.0 if stage=="approach" or stage=="carry" else 1.65
 var before:=thief.position
 var position_next:=from
 match stage:
  "approach":position_next=arc(from,toward,progress,.15)
  "carry":position_next=arc(toward,exit,progress,-.35)
  "flee":
   if prev_stage!="flee" or flee_index!=index:
    flee_from=before;flee_index=index
    if not before.is_finite() or is_zero_approx(before.length_squared()):flee_from=toward
   position_next=arc(flee_from,exit,progress,.45)
  "escaped":
   if prev_stage!="escaped":escape_from=exit
   position_next=escape_from+Vector3(signf(exit.x)*progress*.7,0,-progress*2.15)
 if moving:
  var gait:=sin(seconds*16.0*speed)
  thief.position=position_next+Vector3(0,absf(gait)*.04,0)
  var direction:=Vector3(position_next.x-before.x,0,position_next.z-before.z)
  if direction.length_squared()>.0001:thief.rotation.y=lerp_angle(thief.rotation.y,atan2(-direction.x,-direction.z),clampf(dt*14.0,0.0,1.0))
  for i in range(2):
   thief_legs[i].rotation.x=gait*.48*(1.0 if i==0 else -1.0)
   thief_arms[i].rotation.x=-.48 if stage=="carry" else -thief_legs[i].rotation.x*.48
 if stage=="carry" and lost<MAX_BAGS:
  bags[bag_id].position=thief.position+thief.basis*Vector3(.28,.28,-.20)
  bags[bag_id].rotation.z=sin(seconds*13.0)*.10
 var dogs_running:bool=stage=="flee" and n.get("last")=="dogs"
 for i in range(dogs.size()):
  var hound:=dogs[i]
  hound.visible=dogs_running
  if dogs_running:
   var lead:=arc(Vector3(1.18+float(i)*.56,0,-5.7),thief.position+Vector3(.38*float(i),0,1.15),minf(1.0,progress*1.8),.24)
   hound.position=lead+Vector3(0,absf(sin(seconds*23.0+float(i)))*.09,0)
   var direction:=hound.position.direction_to(thief.position)
   if direction.length_squared()>.01:hound.rotation.y=atan2(-direction.x,-direction.z)
 if not recovery.is_empty():
  var id:int=recovery.id
  recovery.elapsed+=dt
  var elapsed:float=recovery.elapsed
  var dropping:=.32
  if id<lost or elapsed>=dropping+float(recovery.tail) or stage=="carry":
   recovery.clear()
   bags[id].position=sack_spots[id]
   bags[id].rotation=Vector3.ZERO
  else:
   var sack:Node3D=bags[id]
   if elapsed<dropping:
    var ratio:=clampf(elapsed/dropping,0.0,1.0)
    sack.position=Vector3(recovery.from).lerp(recovery.ground,ratio*ratio)+Vector3(0,sin(ratio*PI)*.10,0)
    sack.rotation.z=ratio*-.30
   else:
    var ratio:=clampf((elapsed-dropping)/float(recovery.tail),0.0,1.0)
    sack.position=Vector3(recovery.ground).lerp(sack_spots[id],smoothstep(0.0,1.0,ratio))
    sack.position.y=absf(sin(ratio*PI*3.0))*.06*(1.0-ratio)
    sack.rotation.z=-.30*(1.0-ratio)
 if stage=="flee" and prev_stage!="flee" and n.get("last")=="bang":flash=1.0
 prev_stage=stage
