extends Node3D
## Stage outside the same guard booth. Every bag and visible visitor is
## geometry keyed to the authoritative night state, not a random animation.
var perimeter_infill:Node3D
var bags:Array[Node3D]=[]
var torn_bags:Array[Node3D]=[]
const TornRefuse=preload("res://assets/jobs/guard/raccoon/response/torn-refuse.glb")
var sack_spots:Array[Vector3]=[]
var thief:Node3D
var cast=preload("res://scripts/jobs/guard_chase_cast.gd").new()
var lamp:OmniLight3D
var street_lamp:OmniLight3D
var sack_spot:SpotLight3D
var workshop_spots:Array[SpotLight3D]=[]
var workshop_glass:StandardMaterial3D
var workshop_lens_materials:Array[StandardMaterial3D]=[]
var front_lens_materials:Array[StandardMaterial3D]=[]
var breaker_mask:=0
var rain_strength:=0.
var practical_dial:=0.
var wet_surfaces:Array[Dictionary]=[]
var last_wetness:=-1.
var rear_wet_bound:=false
var power_available:=true
var yard_spots:Array[SpotLight3D]=[]
var lighting_time:=0.0
var sack_moon_sheen:StandardMaterial3D
var ground:StandardMaterial3D
var prev_stage:=""
var last_held_at:=-1.0
var last_held_id:=-1
var last_held_yaw:=0.0
var flee_sample:Dictionary={}
var flash:=0.0
var recovery:Dictionary={}
var lamp_glass:StandardMaterial3D
var render_key:=[]
var relight_at:=-1.0
var visual_updates:=0
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Finish=preload("res://scripts/jobs/guard_yard_finish_r12.gd")
const Urban=preload("res://scripts/jobs/guard_urban_finish_r13.gd")
const GuardSky=preload("res://scripts/jobs/guard_sky.gd")
const Windows=preload("res://scripts/jobs/guard_neighborhood_lights.gd")
# Authored street spans z=-24.60..-18.70; asphalt/district sidewalk,
# express lanes and pedestrian path cannot contain a building footprint.
const ROAD_NORTH_EDGE:=-24.60
var residential_blocks:Array[Node3D]=[]
var residential_windows:=Windows.new()
var watch_duration:=Watch.DURATION
var watch_clock_profile:=0
var _last_solar_fraction:=-1.
var _last_darkness:=0.
const SACK_Z:=-10.3
const MAX_BAGS:=6
const OPEN_LINE:=-16.1
const FENCE_D:=.195
const PICKUP_ALIGNMENT:=.36
# Actual top surfaces measured on waste-yard.glb, not the scene's Y=0 datum.
const HEAP_FLOOR:=.061
const PAVING_FLOOR:=.0395
const FRONT_HEAP_SETBACK:=.15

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

func _sack_yaw(id:int)->float:return 0.0 if id<3 else PI

func _reset_sack(id:int)->void:
 var sack:=bags[id]
 sack.position=sack_spots[id]
 sack.rotation=Vector3(0.,_sack_yaw(id),0.)

var traffic:Node3D
var traffic_glow:StandardMaterial3D
var beams:Array[SpotLight3D]=[]
var road_spill:MeshInstance3D
var headlamp_air:Node3D

func update_traffic(seconds:float)->void:
 var period:=floori(seconds/66.)
 var within:=fposmod(seconds,66.)-(17.5+float(posmod(period*17,25)))
 traffic.visible=within>=0.0 and within<=5.2
 if not traffic.visible:
  headlamp_air.visible=false
  road_spill.visible=false
  for beam in beams:beam.visible=false
  return
 var east:=period%2==0
 traffic.position=Vector3(lerpf(-19.,19.,within/5.2)*(1. if east else -1.),.08,-20.56 if east else -22.84)
 traffic.rotation.y=0.0 if east else PI
 var light_up:=power_available and darkness(seconds)>.27
 traffic_glow.emission_enabled=light_up
 traffic_glow.emission_energy_multiplier=2.4 if light_up else 0.
 headlamp_air.visible=light_up
 road_spill.visible=light_up
 for beam in beams:beam.visible=light_up

func setup(_high_quality:=true)->void:
 var facility:=preload("res://assets/jobs/guard/waste-yard.glb").instantiate()
 facility.name="waste-yard"
 # Lossless packaging split: original foliage geometry stays under the
 # exact authored yard root, with the same transforms and materials.
 var foliage:=preload("res://assets/jobs/guard/waste-yard-r11-foliage.glb").instantiate()
 foliage.name="R11Foliage"
 facility.add_child(foliage)
 add_child(facility)
 Finish.front(facility)
 Urban.apply(facility)
 perimeter_infill=load("res://assets/jobs/guard/keeper-perimeter-r14.glb").instantiate()
 perimeter_infill.name="GuardR14SolidSideFence";add_child(perimeter_infill)
 Finish.apply(perimeter_infill)
 # Place the wide block between the two baked workshops, not across the lane
 # or inside their envelopes. The smaller second block occupies the rear row.
 residential_blocks.append(Urban.mount_near(self,0,Vector3(-.60,0,-28.30),Vector3.ONE*.84,.025))
 residential_blocks.append(Urban.mount_near(self,1,Vector3(10.3,0,-34.2),Vector3(.68,1.08,.72),-.035))
 for i:int in residential_blocks.size():residential_windows.attach_tenement(residential_blocks[i],i)
 # Each curved pole and lens is authored in the yard GLB. Lights
 # sit in their actual heads; no duplicate proxy poles or floating lenses.
 lamp=OmniLight3D.new();lamp.position=Vector3(2.36,3.35,-9.55);lamp.light_color=Color("#ffc984")
 lamp.name="CourtyardWarmPool";lamp.omni_range=6.4;lamp.omni_attenuation=1.13;add_child(lamp)
 lamp_glass=_mat("#fed99a",.44)
 lamp_glass.emission_enabled=true;lamp_glass.emission=Color("#ffb062")
 _split_front_lenses(facility)
 # Street-left pool and the small actual gate head. The existing two SpotLight
 # budget is retained; the right street fixture is a single local omni.
 _yard_spot(Vector3(-7.21,3.70,-19.58),Vector3(-4.75,.10,-16.90),Color("#ffe0ae"),39.)
 _yard_spot(Vector3(5.18,2.31,-18.43),Vector3(5.1,.03,-17.29),Color("#ffd7a0"),48.)
 street_lamp=OmniLight3D.new();street_lamp.name="RightStreetPole";street_lamp.position=Vector3(7.21,3.70,-19.58)
 street_lamp.light_color=Color("#ffcf90");street_lamp.omni_range=4.8;street_lamp.omni_attenuation=1.65;street_lamp.shadow_enabled=false
 add_child(street_lamp)
 # Directional part of the central practical creates a warm pool at the
 # actual six-sack pad, separate from the soft surrounding omnidirectional fill.
 sack_spot=SpotLight3D.new();sack_spot.name="CentralPoleDownlight"
 sack_spot.position=Vector3(2.36,3.35,-9.55)
 sack_spot.basis=Basis.looking_at(Vector3(.0,.06,-10.65)-sack_spot.position)
 sack_spot.light_color=Color("#ffd5a1");sack_spot.spot_range=6.2;sack_spot.spot_angle=40.;sack_spot.spot_attenuation=1.06
 sack_spot.shadow_enabled=false;add_child(sack_spot)
 _bind_wet_surfaces(facility)
 _refresh_yard_lights()
 traffic=preload("res://assets/jobs/guard/passing-car.glb").instantiate();add_child(traffic);traffic.hide()
 # A single road-aligned two-triangle feathered spill makes the moving light
 # pools readable from the guard's side view even with the cheap mobile preset.
 road_spill=MeshInstance3D.new();var strip:=PlaneMesh.new();strip.size=Vector2(7.5,3.8)
 road_spill.mesh=strip;road_spill.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var sh:=Shader.new()
 sh.code="""shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
varying float along;
void vertex(){along=VERTEX.x/7.5+.5;}
void fragment() {
 float t=along;
 float z=(UV.y-.5)*3.8; float width=mix(.18,1.14,t);
 float spread=max(exp(-pow((z-.53)/width,2.0)),exp(-pow((z+.53)/width,2.0)));
 float alpha=spread*smoothstep(0.0,.07,t)*(1.0-smoothstep(.18,1.0,t));
 ALBEDO=vec3(1.0,.74,.38); ALPHA=.44*alpha;
}"""
 var strip_mat:=ShaderMaterial.new();strip_mat.shader=sh;road_spill.material_override=strip_mat
 traffic.add_child(road_spill);road_spill.position=Vector3(5.96,.018,0);road_spill.hide()
 # Sub-pixel lenses vanish edge-on through the booth window. Two soft
 # feathered low-beam ribbons show lit dust above the asphalt from the side;
 # no volumetric pass, transparency layers or shadow maps across the yard.
 headlamp_air=Node3D.new();traffic.add_child(headlamp_air);headlamp_air.hide()
 var air_shader:=Shader.new()
 air_shader.code="""shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
varying float t; varying float h;
void vertex(){
 t=clamp(VERTEX.x/7.0+.5,0.,1.); h=VERTEX.y;
 VERTEX.y=h*mix(.16,1.45,t)-.40*t;
}
void fragment(){
 float feather=exp(-10.0*h*h)*(1.0-smoothstep(.35,.5,abs(h)));
 float fade=pow(max(1.0-t,0.0),1.35)*smoothstep(0.,.028,t);
 ALBEDO=mix(vec3(.96,.80,.52),vec3(.68,.53,.34),t);
 ALPHA=.28*feather*fade;
}"""
 var veil_mat:=ShaderMaterial.new();veil_mat.shader=air_shader
 var veil_shape:=QuadMesh.new();veil_shape.size=Vector2(7.,1.)
 for side in [-1,1]:
  var veil:=MeshInstance3D.new();veil.mesh=veil_shape;veil.material_override=veil_mat
  veil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  veil.position=Vector3(5.62,.76,.53*side);headlamp_air.add_child(veil)
 traffic_glow=_mat("#ffe4a3")
 traffic_glow.emission_enabled=true;traffic_glow.emission=Color("#ffe3a3")
 for side in [-1,1]:
  _box(traffic,Vector3(2.13,.77,.53*side),Vector3(.09,.17,.34),traffic_glow)
  _box(traffic,Vector3(1.989,.76,.737*side),Vector3(.31,.11,.06),traffic_glow)
  if side==1 and not _high_quality:continue
  var beam:=SpotLight3D.new();beam.position=Vector3(2.16,.728,.53*side if _high_quality else 0.)
  beam.shadow_enabled=false;beam.visible=false
  beam.rotation_degrees=Vector3(-8,-90,0);beam.light_color=Color("#ffe1a3")
  beam.light_energy=3.0 if _high_quality else 4.;beam.spot_range=12.;beam.spot_angle=24. if _high_quality else 30.;traffic.add_child(beam);beams.append(beam)
 for i in range(MAX_BAGS):
  var row:=i/3
  # Stagger the real meshes half a slot; the two rows do not interpenetrate.
  var x:float=float(i%3-1)*.70+(.15 if row==0 else -.20)
  # Put both rows on the raised cloth/earth bed; the first stance needs
  # an extra 15 cm so the front shoe is clear of its sloped leading edge.
  var at:=Vector3(x,HEAP_FLOOR,SACK_Z-(FRONT_HEAP_SETBACK if i<3 else .57))
  sack_spots.append(at)
  var obj:Node3D=cast.make_ground_sack()
  add_child(obj)
  # Reuse the authored sack texture as an extremely faint night adaptation
  # layer, not a light source. This only touches stationary bags, never NPCs.
  var sack_mesh:=obj as MeshInstance3D
  if sack_mesh==null:
   var sack_meshes:=obj.find_children("*","MeshInstance3D",true,false)
   if not sack_meshes.is_empty():sack_mesh=sack_meshes[0] as MeshInstance3D
  if sack_mesh is MeshInstance3D:
   if not sack_moon_sheen:
    var original:Material=sack_mesh.get_active_material(0)
    if original is StandardMaterial3D:
     sack_moon_sheen=original.duplicate() as StandardMaterial3D
     sack_moon_sheen.emission_enabled=true
     sack_moon_sheen.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
     sack_moon_sheen.emission_texture=sack_moon_sheen.albedo_texture
     sack_moon_sheen.emission=Color("#52677b")
     sack_moon_sheen.emission_energy_multiplier=0.
   if sack_moon_sheen:sack_mesh.material_override=sack_moon_sheen
  # Grip is a real world-space feature of the same mesh used in the hand.
  var grip:=Marker3D.new();grip.name="PickupGrip";obj.add_child(grip)
  grip.position=cast.ground_sack_grip_local()
  bags.append(obj);_reset_sack(i)
  var heap:=TornRefuse.instantiate() as Node3D;heap.name="TornRefuse%02d"%i;add_child(heap)
  heap.position=at;heap.rotation.y=float(i)*.83;heap.hide();torn_bags.append(heap)
 thief=cast.make_thief(self);thief.hide()

# Two fixtures and the existing yard lamp; all non-shadowed and localized.
# No emissive ground plane or increased global exposure.
func _yard_spot(at:Vector3,target:Vector3,tint:Color,angle:float)->void:
 var spot:=SpotLight3D.new()
 spot.name="YardFloodlight";spot.position=at;spot.basis=Basis.looking_at(target-at)
 spot.light_color=tint;spot.spot_angle=angle;spot.spot_range=7.6
 spot.spot_attenuation=1.55;spot.shadow_enabled=false
 add_child(spot);yard_spots.append(spot)

# A local material override preserves authored PBR normal maps and applies
# physical wet-darkening/roughness on actual road and courtyard surfaces.
# Existing packed materials shared by other scenes are never mutated.
func _bind_wet_surfaces(root:Node)->void:
 Finish.apply(root)
 for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  var label:=String(mesh.name).to_lower()
  if not (label.contains("front station") or label.contains("rear continuous hardstand")):continue
  if mesh.has_meta("yard_r11_wet"):continue
  for i in mesh.mesh.get_surface_count():
   var original:=mesh.get_active_material(i) as StandardMaterial3D
   if original==null:continue
   var name:=original.resource_name.to_lower()
   if not (name.contains("utility concrete") or name.contains("asphalt aggregate") or name.contains("stained plinth")):continue
   var m:=original.duplicate() as StandardMaterial3D
   mesh.set_surface_override_material(i,m)
   wet_surfaces.append({"material":m,"rough":m.roughness,"color":m.albedo_color})
  mesh.set_meta("yard_r11_wet",true)

func set_yard_wetness(value:float)->void:
 var damp:=clampf(value,0.,1.)
 if not rear_wet_bound:
  var parent:=get_parent()
  if is_instance_valid(parent):
   for candidate:Node in parent.find_children("*","MeshInstance3D",true,false):
    if String(candidate.name).to_lower().contains("rear continuous hardstand"):
     # This imported mesh belongs to the actual supply court.
     _bind_wet_surfaces(candidate.get_parent());rear_wet_bound=true;break
 if absf(damp-last_wetness)<.025:return
 last_wetness=damp
 for row:Dictionary in wet_surfaces:
  var m:StandardMaterial3D=row.material
  m.roughness=lerpf(float(row.rough),.27,damp)
  m.albedo_color=Color(row.color)*Color.WHITE.lerp(Color("#aeb6bf"),damp*.48)

func set_power_available(enabled:bool)->void:
 if enabled==power_available:return
 power_available=enabled
 _refresh_yard_lights()
 if is_instance_valid(traffic):update_traffic(lighting_time)

func set_yard_conditions(damp:float,rain:float)->void:
 rain_strength=clampf(rain,0.,1.)
 set_yard_wetness(damp)
 # Breakers, not rainfall, now own all practical light states. Avoid
 # re-submitting identical light/material commands on every rain frame.

func _lathe(parent:Node3D,levels:Array[Vector2],mat:Material,label:String)->void:
 # Small spun enamel shade / recessed diffuser on the actual workshop wall.
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var n:=20
 for row in range(levels.size()-1):
  for i in n:
   var a:=TAU*float(i)/n;var b:=TAU*float(i+1)/n
   var lo:=levels[row];var hi:=levels[row+1]
   var p:=Vector3(cos(a)*lo.y,lo.x,sin(a)*lo.y)
   var q:=Vector3(cos(b)*lo.y,lo.x,sin(b)*lo.y)
   var r:=Vector3(cos(b)*hi.y,hi.x,sin(b)*hi.y)
   var u:=Vector3(cos(a)*hi.y,hi.x,sin(a)*hi.y)
   for v:Vector3 in [p,q,r,p,r,u]:st.add_vertex(v)
 st.generate_normals()
 var mesh:=MeshInstance3D.new();mesh.name=label;mesh.mesh=st.commit();mesh.material_override=mat
 mesh.set_meta("guard_walk_collider",true) # actual fixture above reach
 parent.add_child(mesh)

func register_rear_lights(props:Node)->void:
 if not workshop_spots.is_empty() or not is_instance_valid(props.rear_extensions):return
 var ext:=props.rear_extensions as Node3D
 workshop_glass=_mat("#ffdfae",.45);workshop_glass.emission_enabled=true;workshop_glass.emission=Color("#ffb877")
 var enamel:=_mat("#3a4843",.60);enamel.metallic=.24;enamel.cull_mode=BaseMaterial3D.CULL_DISABLED
 workshop_glass.cull_mode=BaseMaterial3D.CULL_DISABLED
 for side:int in [-1,1]:
  var fixture:=Node3D.new();fixture.name="WorkshopEnamelFixture_"+str(side);ext.add_child(fixture)
  # Local coordinates of the side workshop walls. The two fixtures remain
  # in the rear district and follow its own visibility/prewarm/culling.
  fixture.position=Vector3(side*6.37,2.50,.90 if side<0 else -.24)
  _lathe(fixture,[Vector2(.16,.045),Vector2(.10,.095),Vector2(.035,.18),Vector2(-.025,.205),Vector2(-.045,.18)],enamel,"SpunWorkshopShade")
  var lens_material:StandardMaterial3D=workshop_glass if side<0 else workshop_glass.duplicate()
  workshop_lens_materials.append(lens_material)
  _lathe(fixture,[Vector2(-.045,.177),Vector2(-.078,.12),Vector2(-.087,0.)],lens_material,"OpalWorkshopLens")
  var light:=SpotLight3D.new();fixture.add_child(light);light.position.y=-.088
  light.name="WorkshopWarmPool";light.light_color=Color("#ffd0a1");light.spot_range=5.2;light.spot_angle=48.;light.spot_attenuation=1.10
  light.shadow_enabled=false
  var direction:=Vector3(-side*.65,-1.,.20);light.basis=Basis.looking_at(direction)
  workshop_spots.append(light)
 if is_instance_valid(props.court_light):
  props.court_light.omni_range=4.4;props.court_light.omni_attenuation=1.05
 _refresh_yard_lights()

func set_breakers(mask:int)->void:
 if breaker_mask==mask:return
 breaker_mask=mask
 _refresh_yard_lights()

func _circuit(index:int)->bool:
 return power_available and (breaker_mask&(1<<index))!=0

func _split_front_lenses(facility:Node3D)->void:
 # Original GLB combined four physical fixture lenses in one mesh. Partition
 # only its source triangles by actual pole sockets; each now has a material
 # with independent emission and the same authored geometry/UVs.
 var lens:=facility.find_child("Fixture Glass*",true,false) as MeshInstance3D
 if not is_instance_valid(lens):return
 var arrays:Array=lens.mesh.surface_get_arrays(0)
 var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
 var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
 var sockets:Array[Vector3]=[Vector3(2.36,3.35,-9.55),Vector3(-7.21,3.70,-19.58),Vector3(5.18,2.31,-18.43),Vector3(7.21,3.70,-19.58)]
 var groups:Array=[PackedInt32Array(),PackedInt32Array(),PackedInt32Array(),PackedInt32Array()]
 for k in range(0,indices.size(),3):
  var at:Vector3=(verts[indices[k]]+verts[indices[k+1]]+verts[indices[k+2]])/3.
  var closest:=0;var dist:=INF
  for i in sockets.size():
   var score:=at.distance_squared_to(sockets[i])
   if score<dist:dist=score;closest=i
  groups[closest].append(indices[k]);groups[closest].append(indices[k+1]);groups[closest].append(indices[k+2])
 for i in sockets.size():
  var m:StandardMaterial3D=lamp_glass if i==0 else lamp_glass.duplicate()
  front_lens_materials.append(m)
  if groups[i].is_empty():continue
  var source:=arrays.duplicate()
  source[Mesh.ARRAY_INDEX]=groups[i]
  var authored:=ArrayMesh.new();authored.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source)
  var node:=MeshInstance3D.new();node.name="IndividualFixtureLens_%d"%i
  node.mesh=authored;node.material_override=m;lens.add_child(node)
 lens.mesh=null

func _set_practical(light:Light3D,live:bool,energy:float)->void:
 if not is_instance_valid(light):return
 if light.light_cull_mask!=1:light.light_cull_mask=1
 if light.visible!=live:light.visible=live
 var target:=energy if live else 0.
 if not is_equal_approx(light.light_energy,target):light.light_energy=target

func _refresh_yard_lights()->void:
 if not is_instance_valid(lamp):return
 # No dusk automation: every energized breaker runs its actual fixture,
 # even in daylight. Central omni and focused pool share one physical lamp.
 practical_dial=1. if _circuit(0) else 0.
 _set_practical(lamp,_circuit(0),3.75)
 _set_practical(sack_spot,_circuit(0),3.35)
 _set_practical(street_lamp,_circuit(3),2.15)
 for i in yard_spots.size():_set_practical(yard_spots[i],_circuit(i+1),5.4 if i==0 else 3.8)
 for i in workshop_spots.size():_set_practical(workshop_spots[i],_circuit(i+4),4.2)
 for i in front_lens_materials.size():
  var energy:=2.15 if _circuit(i) else 0.
  if front_lens_materials[i].emission_energy_multiplier!=energy:front_lens_materials[i].emission_energy_multiplier=energy
 for i in workshop_lens_materials.size():
  var energy:=2.1 if _circuit(i+4) else 0.
  if workshop_lens_materials[i].emission_energy_multiplier!=energy:workshop_lens_materials[i].emission_energy_multiplier=energy
 if sack_moon_sheen and sack_moon_sheen.emission_energy_multiplier!=0.:sack_moon_sheen.emission_energy_multiplier=0.

func civil_fraction(real_seconds:float)->float:
 return Watch.civil_fraction(real_seconds,watch_duration,watch_clock_profile)

func darkness(real_seconds:float)->float:
 return darkness_at_fraction(civil_fraction(real_seconds))

func darkness_at_fraction(fraction:float)->float:
 # Yard windows, traffic and room lighting ask for the same ephemeris sample
 # during one rendered update. Memoize the exact fraction, never a time bin.
 if fraction!=_last_solar_fraction:
  _last_solar_fraction=fraction
  _last_darkness=GuardSky.solar_darkness(fraction)
 return _last_darkness

func light_for(real_seconds:float)->Color:
 var f:=civil_fraction(real_seconds)
 var twilight:=Color("#e2af7a") if f<.36 else Color("#e8bc83")
 return twilight.lerp(Color("#5685b3"),darkness_at_fraction(f))

func visitor_entrance(index:int)->Vector3:
 var side:float=-1.0 if index%2==0 else 1.0
 # The offset solid screen conceals this exterior route; every visitor
 # genuinely walks around the corner and through the side access.
 return Vector3(side*(8.48+float(index%3)*.035),PAVING_FLOOR,-18.41+float(index%3)*.07)

func visitor_exit(index:int)->Vector3:
 var side:float=-1.0 if index%2==0 else 1.0
 return Vector3(side*(8.48+float((index+1)%3)*.035),PAVING_FLOOR,-17.20-float(index%3)*.07)

func visitor_escape(exit:Vector3,progress:float)->Vector3:
 # Exterior recess runs north, between the actual two solid panels.
 return exit+Vector3(signf(exit.x)*.10*progress,0.,-1.54*progress)

# A safe aisle threads *between* the two steel hoppers, then skirts the sacks.
# Distances, not equal waypoint durations, determine progression/speed. The
# final straight aligns the planted feet to the captured grip at the same spot.
# Same approach and retreat geometry serves the single visitor and radio
# actors. Climb occupies a real arc over the solid corrugated top rail;
# each side uses the original covered outside path, never a hidden gap.
const CLIMB_FIRST:=1
const CLIMB_LAST:=7
const CLIMB_LINE:=-16.23
const CLIMB_WALL_X:=8.0
const CLIMB_TOP:=1.83
func _approach_points(gate:Vector3,sack:Vector3,bend:float,alignment:float)->PackedVector3Array:
 var flank:=signf(gate.x)
 var lane:=CLIMB_LINE+float(clampi(roundi((absf(gate.x)-8.515)/.035),-1,1))*.50
 var a:=Vector3(flank*(1.55+bend*.23),PAVING_FLOOR,-15.58)
 var b:=Vector3(flank*(1.44+bend*.22),PAVING_FLOOR,-11.65)
 var c:=Vector3(flank*1.54,PAVING_FLOOR,sack.z+alignment)
 var lead:=Vector3(sack.x,PAVING_FLOOR,sack.z+alignment)
 # Root is below the pelvis. Hands pull on top rail before pelvis moves
 # across; tucked feet clear the crest before landing inside.
 return PackedVector3Array([gate,
  Vector3(flank*8.52,PAVING_FLOOR,lane),
  Vector3(flank*8.43,.47,lane),
  Vector3(flank*8.34,1.02,lane),
  Vector3(flank*8.06,1.47,lane),
  Vector3(flank*7.68,1.36,lane),
  Vector3(flank*7.51,.59,lane),
  Vector3(flank*7.40,PAVING_FLOOR,lane),
  a,b,c,lead,sack])

# Static geometry for a gate/sack/steering combination is shared by the
# animation's position, facing probes and radio wave. Limit the ring to
# 16 shapes: neither a long shift nor debug routes grow memory indefinitely.
class VisitorRouteShape:
 var points:PackedVector3Array
 var segments:=PackedFloat64Array()
 var total:=0.
 var climb_total:=0.
 var side:=0.

const ROUTE_SHAPES_MAX:=16
var _route_shapes:Dictionary={}
var _route_keys:Array[Array]=[]
var _route_replace:=0

func _visitor_shape(gate:Vector3,sack:Vector3,bend:float,alignment:float)->VisitorRouteShape:
 # Full precision values form the key. Never quantize alignments or time.
 var key:=[gate,sack,bend,alignment]
 var shape:VisitorRouteShape=_route_shapes.get(key)
 if shape!=null:return shape
 shape=VisitorRouteShape.new()
 shape.side=signf(gate.x)
 var points:=_approach_points(gate,sack,bend,alignment)
 shape.points=points
 var segments:=PackedFloat64Array()
 segments.resize(points.size())
 var total:=0.
 var climb_total:=0.
 for i in range(1,points.size()):
  var segment:=points[i-1].distance_to(points[i])
  segments[i]=segment
  total+=segment
  if i>CLIMB_FIRST and i<=CLIMB_LAST:climb_total+=segment
 shape.segments=segments;shape.total=total;shape.climb_total=climb_total
 if _route_keys.size()<ROUTE_SHAPES_MAX:_route_keys.append(key)
 else:
  _route_shapes.erase(_route_keys[_route_replace])
  _route_keys[_route_replace]=key
  _route_replace=(_route_replace+1)%ROUTE_SHAPES_MAX
 _route_shapes[key]=shape
 return shape

func visitor_route_sample(gate:Vector3,sack:Vector3,p:float,bend:float,alignment:=0.0)->Dictionary:
 var shape:=_visitor_shape(gate,sack,bend,alignment)
 var left:=clampf(p,0.,1.)*shape.total
 var points:=shape.points
 var segments:=shape.segments
 var climbed:=0.
 for i in range(1,segments.size()):
  var segment:=segments[i]
  if segment<.0001:continue
  if left<segment:
   var place:=points[i-1].lerp(points[i],left/segment)
   var phase:=-1.
   if i>CLIMB_FIRST and i<=CLIMB_LAST:phase=clampf((climbed+left)/shape.climb_total,0.,1.)
   return {"position":place,"climb":phase,"side":shape.side}
  if i>CLIMB_FIRST and i<=CLIMB_LAST:climbed+=segment
  left-=segment
 return {"position":sack,"climb":-1.,"side":shape.side}

func visitor_route(gate:Vector3,sack:Vector3,p:float,bend:float,alignment:=0.0)->Vector3:
 return visitor_route_sample(gate,sack,p,bend,alignment).position

func _begin_sack_recovery(id:int,at:Vector3,yaw:float)->void:
 var on_heap:=absf(at.x)<=1.20 and at.z>=-11.42 and at.z<=-9.91
 var settle:=Vector3(at.x,HEAP_FLOOR if on_heap else PAVING_FLOOR,at.z)
 recovery={"id":id,"from":at,"ground":settle,"tail":clampf(settle.distance_to(sack_spots[id])/3.5,.32,2.2),"yaw":yaw}

func _start_flee(n:Dictionary,id:int,toward:Vector3,exit:Vector3,exit_bend:float,alignment:float)->void:
 flee_sample=Watch.interrupted_phase(n)
 if flee_sample.get("leg")!="carry" or not flee_sample.has_contact or n.lost>=MAX_BAGS:return
 if last_held_id==id and absf(last_held_at-float(n.started))<.00001:
  _begin_sack_recovery(id,bags[id].position,last_held_yaw)
  return
 # A saved flee or a hitch can reach us without a frame that drew contact.
 # Reconstruct the last pickup pose instead of dropping a prop from its pile.
 var previous:=thief.transform
 if flee_sample.is_lifting:
  thief.position=toward
  thief.rotation.y=_sack_yaw(id)
  _begin_sack_recovery(id,to_local(cast.sample_pickup_drop_world(thief,flee_sample.pickup_elapsed)),thief.rotation.y)
 else:
  var p:float=flee_sample.carry_progress
  thief.position=visitor_route(exit,toward,1.-p,exit_bend,alignment)
  var a:=visitor_route(exit,toward,1.-maxf(0.,p-.005),exit_bend,alignment)
  var b:=visitor_route(exit,toward,1.-minf(1.,p+.005),exit_bend,alignment)
  var direction:=b-a
  var turn:=atan2(-direction.x,-direction.z)
  var w:=smoothstep(0.,.04,p)
  thief.rotation.y=lerp_angle(_sack_yaw(id),turn,w)
  var traveled:=p*_visitor_shape(exit,toward,exit_bend,alignment).total
  _begin_sack_recovery(id,to_local(cast.sample_carry_drop_world(thief,traveled)),thief.rotation.y)
 thief.transform=previous

func observe(n:Dictionary,dt:float)->void:
 var seconds:float=n.get("seconds",0.0)
 watch_duration=clampf(float(n.get("checkin",{}).get("duration",Watch.DURATION)),720.,Watch.DURATION)
 watch_clock_profile=int(n.get("clock_profile",0))
 var sun_fraction:=civil_fraction(seconds)
 residential_windows.observe(sun_fraction,1.-darkness_at_fraction(sun_fraction))
 update_traffic(seconds)
 var stage:=str(n.get("stage","quiet"))
 var index:=int(n.get("index",0))
 var lost:=clampi(int(n.get("lost",0)),0,MAX_BAGS)
 var progress:=clampf(float(n.get("progress",0.0)),0.0,1.0)
 var bag_id:=int(n.get("current_bag",Watch.next_bag(n)))
 var mask:=Watch.sack_mask(n)
 var profile:Array=[]
 if n.get("schema",1)==2 and index<n.raids.size():profile=n.raids[index]
 var from:=visitor_entrance(index if profile.is_empty() else int(profile[3]))
 var facing:=_sack_yaw(bag_id)
 var sack_grip:Vector3=sack_spots[bag_id]+Basis(Vector3.UP,facing)*cast.ground_sack_grip_local()
 var toward:=sack_grip-Basis(Vector3.UP,facing)*cast.pickup_grasp_local()
 toward.y=HEAP_FLOOR
 var alignment:=PICKUP_ALIGNMENT if bag_id<3 else -PICKUP_ALIGNMENT
 var approach_bend:=.15 if profile.is_empty() else float(profile[5])*.01
 var exit_bend:=-.35 if profile.is_empty() else float(profile[6])*.01
 var exit:=visitor_exit(index if profile.is_empty() else int(profile[4]))
 var phase:=Watch.pickup_phase(n) if stage=="carry" else {}
 var cast_stage:="pickup" if phase.get("is_lifting",false) else stage
 var holds:=bool(phase.get("has_contact",false))
 var carry_p:=float(phase.get("carry_progress",0.))
 var cast_p:=progress
 if stage=="carry":cast_p=float(phase.pickup_progress) if cast_stage=="pickup" else carry_p
 if absf(seconds-relight_at)>.12 or relight_at<0.0:
  relight_at=seconds
  lighting_time=seconds
  _refresh_yard_lights()
 flash=move_toward(flash,0.0,dt*1.6)
 if _circuit(0) and flash>0.01:lamp.light_energy=maxf(lamp.light_energy,1.0+flash*.58)
 var destroyed:Array=n.get("raccoons",{}).get("destroyed_sacks",[])
 var key:=[stage,index,lost,holds,mask,destroyed.duplicate()]
 if key!=render_key:
  if stage=="flee":
   _start_flee(n,bag_id,toward,exit,exit_bend,alignment)
   if n.last in ["salt_miss","dogs_miss"]:recovery.clear()
  else:flee_sample={}
  render_key=key;visual_updates+=1
  for i in range(MAX_BAGS):
   bags[i].visible=(mask&(1<<i))==0 and not (holds and i==bag_id)
   torn_bags[i].visible=i in destroyed and (mask&(1<<i))!=0
   if i!=int(recovery.get("id",-1)):_reset_sack(i)
 var salt_hit:bool=stage=="flee" and n.last=="salt_hit"
 var film_t:=maxf(0.,seconds-float(n.started)) if salt_hit else 0.
 # Free feet during recovery; accelerate along the EXISTING authored route only once upright.
 var route_p:=progress
 if salt_hit:
  var duration:=float(Watch.LENGTH.flee)
  route_p=.052*smoothstep(0.,.37,film_t)+.948*smoothstep(1.05,duration,film_t)
 var salt_miss:bool=stage=="flee" and n.last=="salt_miss"
 var dog_miss:bool=stage=="flee" and n.last=="dogs_miss"
 var sprinting:bool=stage=="carry" and n.has("sprint_at")
 if salt_miss or dog_miss:bags[bag_id].hide()
 var moving:=stage in ["approach","carry","flee","escaped"]
 thief.visible=moving
 var before:=thief.position
 var position_next:=from
 var route:Dictionary={}
 var outgoing:=stage!="approach"
 match stage:
  "approach":route=visitor_route_sample(from,toward,progress,approach_bend,alignment)
  "carry":route=visitor_route_sample(exit,toward,1.-carry_p,exit_bend,alignment)
  "flee":
   if flee_sample.get("leg")=="approach":
    route=visitor_route_sample(from,toward,float(flee_sample.approach_progress)*(1.-progress),approach_bend,alignment)
   else:
    route=visitor_route_sample(exit,toward,(1.-float(flee_sample.get("carry_progress",0.)))*(1.-route_p),exit_bend,alignment)
  "escaped":
   position_next=visitor_escape(exit,progress)
 var climb:=float(route.get("climb",-1.))
 if not route.is_empty():position_next=route.position
 if moving:
  thief.position=position_next
  if salt_hit and climb<0.:
   thief.position.y+=.36*sin(PI*clampf(film_t/.43,0.,1.))+.047*sin(PI*clampf((film_t-.43)/.16,0.,1.))
  if salt_miss and climb<0.:thief.position.y+=.21*sin(clampf(progress*7.,0.,1.)*PI)
  var direction:=Vector3(position_next.x-before.x,0,position_next.z-before.z)
  if climb>=0.:
   var travel:=Vector3(float(route.side)*(1. if outgoing else -1.),0.,0.)
   thief.rotation.y=atan2(-travel.x,-travel.z)
  elif cast_stage=="pickup":thief.rotation.y=facing
  elif direction.length_squared()>.0001:
   var target_yaw:=atan2(-direction.x,-direction.z)
   if stage=="approach":target_yaw=lerp_angle(facing,target_yaw,smoothstep(.15,.55,position_next.distance_to(toward)))
   thief.rotation.y=lerp_angle(thief.rotation.y,target_yaw,clampf(dt*14.0,0.0,1.0))
 var final_m:=position_next.distance_to(toward)
 var remaining:=final_m if stage=="approach" and final_m<=absf(alignment)+.0001 and absf(position_next.x-toward.x)<.001 else -1.
 # A loud runner jogs in the open, then settles into the authored ankle
 # placement before grabbing the sack. Slow visitors keep the quiet sneak.
 if stage=="approach" and Watch.visitor_style(n)=="rush" and final_m>1.55:cast_stage="jog"
 var chase_label:="dogs_slow" if n.get("last")=="dogs" and n.get("dog_slow",false) else str(n.get("last",""))
 var search:bool=not n.get("finished",false) and seconds<float(n.get("dog_search_until",-1.))
 cast.tick("escaped" if salt_miss or sprinting or dog_miss else cast_stage,chase_label,cast_p,dt,thief,self,float(phase.get("pickup_elapsed",-1.)),holds,remaining,true,search,n.get("dog_search_slow",false)==true)
 # Rotate the existing skinned actor, not an impostor. No second actor or ragdoll spawn.
 var skin:Node3D=thief.get_child(0)
 var weight:float=smoothstep(.03,.41,film_t)*(1.-smoothstep(.59,1.11,film_t)) if salt_hit and climb<0. else 0.
 skin.basis=Basis(Vector3.FORWARD,-1.34*weight)*Basis(Vector3.RIGHT,-.21*weight)*Basis(Vector3.UP,PI*.5)
 if climb>=0.:
  cast.pose_fence_climb(climb if not outgoing else 1.-climb,(CLIMB_WALL_X*float(route.side)-position_next.x)*float(route.side)*(1. if outgoing else -1.),CLIMB_TOP-position_next.y,holds or salt_miss or dog_miss)
 elif salt_hit and film_t<1.17:cast.pose_salt_recovery(film_t)
 if holds and lost<MAX_BAGS:
  # No double draw at contact. Keep the hidden ground prop's origin at the
  # actual hand pose so a live interruption drops it from the correct place.
  bags[bag_id].position=to_local(cast.held_sack_world_anchor())
  last_held_at=seconds;last_held_id=bag_id;last_held_yaw=thief.rotation.y
 if not recovery.is_empty():
  var id:int=recovery.id
  var elapsed:=seconds-float(n.started)
  var dropping:=.32
  if (mask&(1<<id))!=0 or stage!="flee" or elapsed>=dropping+float(recovery.tail):
   recovery.clear()
   _reset_sack(id)
  else:
   var sack:=bags[id]
   if elapsed<dropping:
    var ratio:=clampf(elapsed/dropping,0.0,1.0)
    sack.position=Vector3(recovery.from).lerp(recovery.ground,ratio*ratio)+Vector3(0,sin(ratio*PI)*.10,0)
    sack.rotation=Vector3(0.,float(recovery.yaw),ratio*-.30)
   else:
    var ratio:=clampf((elapsed-dropping)/float(recovery.tail),0.0,1.0)
    sack.position=Vector3(recovery.ground).lerp(sack_spots[id],smoothstep(0.0,1.0,ratio))
    sack.position.y+=absf(sin(ratio*PI*3.0))*.06*(1.0-ratio)
    sack.rotation=Vector3(0.,lerp_angle(float(recovery.yaw),_sack_yaw(id),ratio),-.30*(1.0-ratio))
 if stage=="flee" and prev_stage!="flee" and n.get("last")=="bang":flash=1.0
 prev_stage=stage
