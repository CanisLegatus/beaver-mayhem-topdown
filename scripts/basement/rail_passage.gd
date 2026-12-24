extends RefCounted
## Active service that passes both ends of a continuous 260 m bore outside the far clip.
const MID:=Vector3(22.,0.,-34.)
const RANGE:=172.
const HALF_LENGTH:=25.7
const HALF_WIDTH:=2.38
const Art="res://assets/metro/tunnel_native/"
const HORN_VARIANTS=[
 preload("res://assets/basement/rail_horn.res"),
 preload("res://assets/basement/rail_horn_b.res"),
 preload("res://assets/basement/rail_horn_c.res"),
]
var room
var host:Node3D
var prev_z:=0.
var previous_run:=""
var train:Node3D
var rolling:AudioStreamPlayer3D
var horn:AudioStreamPlayer3D
var warning_run:=""
var horn_count:=0
var horn_index:=-1
var horn_bag:Array[int]=[]
var horn_rng:=RandomNumberGenerator.new()
var fallback_clock
var body:RigidBody3D
var head:RigidBody3D
var age:=0.
var deaths:=0
var recovered:=false
var fallback_owner:="neutral"
func install(r):
 room=weakref(r)
 horn_rng.randomize()
 host=Node3D.new();host.name="ContinuousRailBore";r.stage.add_child(host)
 var arch_meshes:={};var rail_xforms:Array=[]
 for i in range(-16,17):
  var z:=MID.z+i*12.
  rail_xforms.append(Transform3D(Basis(Vector3.UP,PI/2),Vector3(MID.x,.70,z)))
 # Keep full authored vaults underground, but cut *only the relevant side* of the
 # individual 4 m vault at each active passage. The rails run uninterrupted under it.
 for section in range(-16,17):
  var row:=-8+3*section
  var cuts:=[]
  for y in range(row-1,row+2):
   cuts.append(int(r.rail_gates.has(y))+2*int(r.floor_set.has(Vector2i(7,y))))
  if cuts.max()==0:
   if not arch_meshes.has(0):arch_meshes[0]=[]
   arch_meshes[0].append(Transform3D(Basis(Vector3.UP,PI/2).scaled_local(Vector3(1.,1.,1.095)),Vector3(MID.x,.70,row*4.)))
  else:
   for j in 3:
    var key:int=cuts[j]
    if not arch_meshes.has(key):arch_meshes[key]=[]
    arch_meshes[key].append(Transform3D(Basis(Vector3.UP,PI/2).scaled_local(Vector3(1./3.,1.,1.095)),Vector3(MID.x,.70,(row-1+j)*4.)))
 var style:="neutral"
 if r.observation!=null:style=str(r.observation.plan.owners.get(r.observation.anchor.id,"neutral"))
 if style not in ["neutral","redneck","spacex","beaver","outcast"]:style="neutral"
 fallback_owner=style
 var track:=_mesh(Art+"track.scn");var vault:=_mesh(Art+style+".scn")
 _batch(track,rail_xforms)
 for k:int in arch_meshes:_batch(vault if k==0 else _cut(vault,k),arch_meshes[k])
 for z in range(-148,108,24):r._light(Vector3(24.6,2.7,z),"df9b58",1.3,8.5)
 if r.observation==null:
  fallback_clock=preload("res://scripts/transit/metro_track_service.gd").new()
  var entries:Array[Dictionary]=[{"line":"service","operator_id":style,"terminal":"Депо"}]
  fallback_clock.setup(entries,0,9.)
func _mesh(path:String)->Mesh:
 var n:Node=load(path).instantiate()
 var m:MeshInstance3D=n if n is MeshInstance3D else n.find_children("*","MeshInstance3D",true,false)[0]
 var result:=m.mesh;n.free();return result
func _batch(mesh:Mesh,xforms:Array):
 var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=xforms.size()
 for i in xforms.size():mm.set_instance_transform(i,xforms[i])
 var node:=MultiMeshInstance3D.new();node.multimesh=mm;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;host.add_child(node)
func _cut(mesh:Mesh,mask:int)->Mesh:
 var out:=ArrayMesh.new()
 for s in mesh.get_surface_count():
  var a:=mesh.surface_get_arrays(s);var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var orig:PackedInt32Array=a[Mesh.ARRAY_INDEX]
  if orig.is_empty():
   orig.resize(vertices.size())
   for j in orig.size():orig[j]=j
  var idx:=PackedInt32Array()
  for j in range(0,orig.size(),3):
   var c:Vector3=(vertices[orig[j]]+vertices[orig[j+1]]+vertices[orig[j+2]])/3.
   if c.y<2.6 and c.y>-.9 and ((mask&1 and c.z< -1.6) or (mask&2 and c.z>1.6)):continue
   idx.append(orig[j]);idx.append(orig[j+1]);idx.append(orig[j+2])
  if idx.is_empty():continue
  a[Mesh.ARRAY_INDEX]=idx;out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);out.surface_set_material(out.get_surface_count()-1,mesh.surface_get_material(s))
 return out
func step(dt:float):
 var r=room.get_ref()
 if r==null:return
 if is_instance_valid(body):_death_camera(dt,r)
 var clock
 if r.observation!=null:
  r.observation.sync(r.observe_game.strategy.state.time+r.observe_game.separated_clock)
  var pair:Array=r.observation.hall_clocks.get(r.observation.leg.line,[])
  if pair.is_empty():return
  clock=pair[r.observation.leg.side]
 else:
  fallback_clock.step(dt);clock=fallback_clock
 if clock.current.is_empty() or clock.stage!=3:
  previous_run=""
  warning_run=""
  if is_instance_valid(train):train.hide()
  if is_instance_valid(rolling) and rolling.playing:rolling.stop()
  return
 var id:=str(clock.current.run_id);var owner:=str(clock.current.operator_id)
 var prefix:String=r._observed_prefix(owner)
 for suffix in [".res","Door.res","Pioneer.res","Service.res"]:
  if not r.observed_resources.has(prefix+suffix):return
 if not is_instance_valid(train) or r.observation_owner!=owner:
  if is_instance_valid(train):train.free()
  train=r._build_observed_train(owner,host);r.observation_owner=owner;r.observation_train=train;r.train_hosts=[train]
  if not r.mute:
   rolling=AudioStreamPlayer3D.new();rolling.name="TrainRumble"
   var bed:AudioStreamOggVorbis=load("res://assets/audio/metro/rolling_loop.ogg").duplicate()
   bed.loop=true;rolling.stream=bed;rolling.max_distance=210.;rolling.unit_size=36.;rolling.max_db=-3.;rolling.volume_db=-1.;rolling.bus="Ambience";train.add_child(rolling)
   horn=AudioStreamPlayer3D.new();horn.name="TrackWarningHorn";horn.position=Vector3(-HALF_LENGTH,1.35,0.);horn.max_distance=180.;horn.unit_size=65.;horn.volume_db=2.;horn.max_db=-1.;horn.bus="SFX";train.add_child(horn)
  for side in [-1,1]:
   var lamp:=SpotLight3D.new();lamp.position=Vector3(-26.,1.35,side*1.35);lamp.rotation.y=PI/2;lamp.spot_range=36.;lamp.spot_angle=25.;lamp.light_energy=3.;lamp.light_color=Color("#ffe3a2");lamp.shadow_enabled=false;train.add_child(lamp)
 var z:float=MID.z+lerpf(-RANGE,RANGE,1.-clock.tail/clock.TAIL)
 train.position=Vector3(MID.x,.91,z);train.show()
 r.observation_sample={"run_id":id,"operator":owner,"projected_z":z}
 if previous_run!=id:
  prev_z=z
  if is_instance_valid(rolling):rolling.play()
  if is_instance_valid(horn):
   horn.stream=HORN_VARIANTS[_choose_horn()]
 if is_instance_valid(rolling):
  # The nearest car, not the center of the whole consist, drives the rolling sound.
  rolling.position.x=clampf(z-r.at.y,-HALF_LENGTH,HALF_LENGTH)
 if not r.dead and warning_run!=id and warning_due(r.at,z):
  if is_instance_valid(horn):
   horn.play();warning_run=id;horn_count+=1
 if not r.dead and touched(r.at,prev_z,z):_strike(r)
 previous_run=id;prev_z=z
func _choose_horn()->int:
 # A shuffled bag plays every recording once in each group of three, with no
 # repeat across bag boundaries. The selection is made only for a new run.
 if horn_bag.is_empty():
  horn_bag.assign([0,1,2])
  for i in range(horn_bag.size()-1,0,-1):
   var j:=horn_rng.randi_range(0,i)
   var item:=horn_bag[i];horn_bag[i]=horn_bag[j];horn_bag[j]=item
  if horn_bag.back()==horn_index:
   var item:=horn_bag[0];horn_bag[0]=horn_bag[-1];horn_bag[-1]=item
 horn_index=horn_bag.pop_back()
 return horn_index
static func warning_due(at:Vector2,center_z:float)->bool:
 # The front of the consist is approaching at +Z; never signal a player on
 # the safe shoulder or a train already past them. Limit to a meaningful range.
 var distance:=at.y-(center_z+HALF_LENGTH)
 return absf(at.x-MID.x)<HALF_WIDTH+.21 and distance>0. and distance<=105.
static func touched(at:Vector2,last:float,now:float)->bool:
 return absf(at.x-MID.x)<HALF_WIDTH+.21 and at.y>=minf(last,now)-HALF_LENGTH-.21 and at.y<=maxf(last,now)+HALF_LENGTH+.21
func _part(r,p:Vector3,radius:float,mass_:float)->RigidBody3D:
 var b:=RigidBody3D.new();b.mass=mass_;b.collision_layer=4;b.collision_mask=1;b.continuous_cd=true;b.angular_damp=.8
 var col:=CollisionShape3D.new();var sh:=SphereShape3D.new();sh.radius=radius;col.shape=sh;b.add_child(col)
 var mat:=PhysicsMaterial.new();mat.bounce=.27;mat.friction=.72;b.physics_material_override=mat
 r.stage.add_child(b);b.position=p;return b
func _strike(r):
 if r.dead:return
 r.dead=true;r.health=0;r.hurt=1.6;r.stick=Vector2.ZERO;deaths+=1
 if is_instance_valid(r.held):r.held.hide();r.weapon_fill.hide()
 var p:=Vector3(r.at.x,.85,r.at.y);var sign_:float=1. if r.at.x>=MID.x else -1.
 body=_part(r,p,.32,9.);head=_part(r,p+Vector3(0,.61,0),.21,3.)
 var hips:=_part(r,p-Vector3(0,.45,0),.25,5.)
 for limb:RigidBody3D in [head,hips]:
  var j:=PinJoint3D.new();r.stage.add_child(j);j.position=(body.position+limb.position)*.5
  j.node_a=j.get_path_to(body);j.node_b=j.get_path_to(limb)
 for piece:RigidBody3D in [body,head,hips]:
  piece.linear_velocity=Vector3(sign_*6.4,4.0,12.);piece.angular_velocity=Vector3(2.,.65,-sign_*2.6)
 age=0.;r._say("Удар состава",2.)
func _death_camera(dt:float,r):
 age+=dt
 r.cam.position=head.position
 var settle:=1.-exp(-3.2*dt)
 r.cam.rotation.z=lerp_angle(r.cam.rotation.z,clampf(body.rotation.z,-1.05,1.05),settle)
 r.cam.rotation.x=lerpf(r.cam.rotation.x,clampf(head.rotation.x,-.75,.65),settle)
 if age>=2.1 and not recovered:
  recovered=true
  # Returning to the world destroys this viewport: do so after the basement's
  # current physics tick has finished querying its World3D.
  _recover.call_deferred(r)
func _recover(r):
 if not is_instance_valid(r):return
 var g=r.observe_game
 if is_instance_valid(g) and is_instance_valid(g.player) and g.has_method("finish_death_presentation"):
  r.closed.emit()
  g.player.damage(maxi(99999,g.player.max_hp))
  if is_instance_valid(g.death_presentation):
   g.death_presentation.complete=true
   g.finish_death_presentation(g.death_presentation)
 else:r._say("Домой",99.)
