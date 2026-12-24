extends Node3D
## Cosmetic. Does not advance or pause the shift or affect wages or cards.
signal heating_started
signal sipped
var power_available:=true
const DrinkSound:=preload("res://scripts/jobs/guard_drink_sound.gd")
const CUPS_PER_KETTLE:=3
const POUR_HEAT:=.9
const KETTLE_COOL_SECONDS:=600. # After a minute away a closed kettle needs reheating.
const KETTLE:=Vector3(.656,.790,-4.082)
const CUP:=Vector3(.653,.790,-3.826)
var kettle:Node3D
var cup:Node3D
var fill:MeshInstance3D
var stream:MeshInstance3D
var steam_nodes:Array[MeshInstance3D]=[]
var steam_materials:Array[StandardMaterial3D]=[]
var liquid:StandardMaterial3D
var water:StandardMaterial3D
var chosen:="tea"
var served:="tea"
var heat:=0.
var amount:=0.
var cups_left:=CUPS_PER_KETTLE
var heated_once:=false
var heating:=false
var phase:=""
var elapsed:=0.
var timer:=0.
var foley:DrinkSound

func setup()->void:
 kettle=preload("res://assets/jobs/guard/keeper-kettle.glb").instantiate();add_child(kettle);kettle.position=KETTLE
 cup=preload("res://assets/jobs/guard/keeper-cup.glb").instantiate();add_child(cup);cup.position=CUP
 liquid=StandardMaterial3D.new();liquid.albedo_color=Color("#b96c2d");liquid.roughness=.29
 fill=_cylinder(cup,.037,.008,liquid)
 water=StandardMaterial3D.new();water.albedo_color=Color("#b9c9c7");water.roughness=.18
 water.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;water.albedo_color.a=.69
 stream=_cylinder(self,.006,1.,liquid)
 for i in range(4):
  var material:=StandardMaterial3D.new()
  material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  var puff:=MeshInstance3D.new();var mesh:=SphereMesh.new()
  mesh.radial_segments=9;mesh.rings=4;mesh.radius=.012;mesh.height=.022
  puff.mesh=mesh;puff.material_override=material;puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(puff);steam_nodes.append(puff);steam_materials.append(material)
 advance(0.)

func enable_audio(audible:Callable,outside:Callable,warning:=Callable())->void:
 if is_instance_valid(foley):return
 foley=DrinkSound.new()
 add_child(foley)
 foley.setup(audible,outside,warning)

func _cylinder(parent:Node3D,radius:float,height:float,material:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new();var mesh:=CylinderMesh.new()
 mesh.top_radius=radius;mesh.bottom_radius=radius*.81;mesh.height=height;mesh.radial_segments=12
 n.mesh=mesh;n.material_override=material;parent.add_child(n);return n

func busy()->bool:return not phase.is_empty()

func can_choose()->bool:return amount<=.05 and not busy()

func toggle_drink()->bool:
 if not can_choose():return false
 chosen="coffee" if chosen=="tea" else "tea"
 return true

func drink_caption()->String:return "Кофе" if chosen=="coffee" else "Чай"

func caption()->String:
 if phase=="pour":return "Наливаем…"
 if phase=="sip":return "Глоток…"
 if amount>.05:return "Пить кофе" if served=="coffee" else "Пить чай"
 if not power_available and heat<POUR_HEAT:return "Нет питания"
 if heating:return "Нагрев %d%%"%floori(heat*100.)
 if cups_left==0:return "Долить и греть"
 if heat>=POUR_HEAT:return "Налить кофе" if chosen=="coffee" else "Налить чай"
 return "Подогреть" if heated_once else "Чайник"

func act()->void:
 if busy():return
 if amount>.05:phase="sip";elapsed=0.
 elif heating:heating=false
 elif cups_left>0 and heat>=POUR_HEAT:
  cups_left-=1 # One serving per pour, not per sip.
  served=chosen
  liquid.albedo_color=Color("#503123" if served=="coffee" else "#b96c2d")
  stream.material_override=water if served=="coffee" else liquid
  phase="pour";elapsed=0.
 else:
  if not power_available:return
  if cups_left==0:
   cups_left=CUPS_PER_KETTLE
   heat=0.
  heating=true;heating_started.emit()

func try_touch(camera:Camera3D,at:Vector2)->bool:
 if busy():return false
 var kettle_target:=KETTLE+Vector3(0,.11,0)
 var cup_target:=CUP+Vector3(0,.06,0)
 if amount<=.05 and not camera.is_position_behind(kettle_target) and camera.unproject_position(kettle_target).distance_to(at)<=24.:
  act();return true
 if amount>.05 and not camera.is_position_behind(cup_target) and camera.unproject_position(cup_target).distance_to(at)<=24.:
  act();return true
 return false

func advance(dt:float)->void:
 timer+=dt
 if heating:
  heat=minf(1.,heat+dt/18.)
  if heat>=1.:heating=false;heated_once=true
 else:heat=maxf(0.,heat-dt/KETTLE_COOL_SECONDS)
 var before:=elapsed
 elapsed+=dt
 kettle.position=KETTLE;kettle.rotation=Vector3.ZERO
 cup.position=CUP;cup.rotation=Vector3.ZERO
 stream.hide()
 if phase=="pour":
  var tilt:=smoothstep(0.,.31,elapsed)*(1.-smoothstep(1.0,1.35,elapsed))
  kettle.position=KETTLE+Vector3(-.08,.12,.10)*tilt;kettle.rotation.z=-.66*tilt
  if elapsed>=DrinkSound.POUR_START and elapsed<DrinkSound.POUR_END:
   amount=smoothstep(DrinkSound.POUR_START,DrinkSound.POUR_END,elapsed)
   var start:=kettle.position+kettle.basis*Vector3(.12,.148,0.)
   var end:=CUP+Vector3(0.,.055,0.)
   stream.position=(start+end)*.5
   var delta:=start-end
   stream.quaternion=Quaternion(Vector3.UP,delta.normalized());stream.scale.y=delta.length();stream.show()
  if elapsed>=1.35:
   phase="";amount=1.
   if cups_left==0:heat=0.
 elif phase=="sip":
  var motion:=smoothstep(0.,DrinkSound.SIP_CONTACT,elapsed)*(1.-smoothstep(DrinkSound.SIP_RELEASE,.85,elapsed))
  cup.position=CUP+Vector3(-.09,.22,.07)*motion;cup.rotation.z=.67*motion
  if elapsed>=.85:phase="";amount=clampf(amount-.34,0.,1.);sipped.emit()
 fill.visible=amount>.05;fill.position.y=.019+.045*amount
 for i in range(steam_nodes.size()):
  var progress:=fposmod(timer*.73+float(i)*.23,1.)
  var hot:=smoothstep(.81,.98,heat)
  var alpha:=sin(progress*PI)*hot*.27
  steam_nodes[i].visible=alpha>.015
  steam_nodes[i].position=kettle.position+Vector3(.087+sin(progress*3.1+float(i))*.033,.167+progress*.21,.014*cos(progress*4.+float(i)))
  steam_nodes[i].scale=Vector3.ONE.lerp(Vector3(2.2,2.8,2.2),progress)
  steam_materials[i].albedo_color=Color(.95,.94,.87,alpha)

 if is_instance_valid(foley):
  foley.advance(dt,heat,heating,phase,before,elapsed)
