extends SceneTree
## Actual imported game rig, never a stand-in. Optional native gallery captures.
const Motion=preload("res://scripts/jobs/zhuchka_motion.gd")
const Rig=preload("res://assets/jobs/guard/zhuchka-rigged.glb")
const LowRig=preload("res://assets/jobs/guard/zhuchka-rigged-low.glb")
var checks:=0
var failures:=0
var dog:Node3D
var motion:Node3D
var sk:Skeleton3D
var camera:Camera3D
var desk:MeshInstance3D
var lamp:OmniLight3D
var path:=""
var contacts:Array[Vector3]=[]
var podium:Node3D
var poses={}
var head_poses={}
var arrivals:Array[StringName]=[]
var low:=false

func _initialize()->void:_run.call_deferred()

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL Zhuchka: ",label)

func _frames(n:=4)->void:
 for _i in range(n):await process_frame

func _step(count:int)->void:
 for _i in range(count):motion._evaluate(1./60.)

func _box(parent:Node3D,at:Vector3,dims:Vector3,color:Color)->MeshInstance3D:
 var mesh:=BoxMesh.new();mesh.size=dims
 var mat:=StandardMaterial3D.new();mat.albedo_color=color
 var node:=MeshInstance3D.new();node.mesh=mesh;node.material_override=mat
 parent.add_child(node);node.position=at
 return node

func _make_stage()->void:
 podium=Node3D.new();root.add_child(podium)
 motion=Motion.new();podium.add_child(motion)
 dog=(LowRig if low else Rig).instantiate();motion.add_child(dog)
 var skeletons:=dog.find_children("*","Skeleton3D",true,false)
 sk=skeletons[0]
 motion.trace_paws=true
 check(motion.configure(sk,low),"imported skeleton configures the live animator")
 motion.set_process(false)
 motion.paw_contact.connect(func(world_point:Vector3):contacts.append(world_point))
 motion.mark_reached.connect(func(mark:StringName):arrivals.append(mark))
 camera=Camera3D.new();podium.add_child(camera);camera.current=true
 var env:=WorldEnvironment.new()
 var room:=Environment.new()
 room.background_mode=Environment.BG_COLOR;room.background_color=Color("#162420")
 room.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 room.ambient_light_color=Color("#b4b1a1");room.ambient_light_energy=.55
 env.environment=room;podium.add_child(env)
 _box(podium,Vector3(0,-.02,0),Vector3(4.,.04,4.),Color("#493327"))
 var window:=OmniLight3D.new();window.position=Vector3(-.43,.93,-.7)
 window.light_color=Color("#91c6ee");window.light_energy=.78;window.omni_range=2.;podium.add_child(window)
 lamp=OmniLight3D.new();lamp.position=Vector3(.58,.85,.64)
 lamp.light_color=Color("#ffce89");lamp.light_energy=2.2;lamp.omni_range=2.4
 lamp.shadow_enabled=true;podium.add_child(lamp)
 desk=_box(podium,Vector3(.448,.365,0),Vector3(.245,.023,.34),Color("#744f37"));desk.hide()

func _at(n:StringName)->Vector3:
 return sk.get_bone_global_pose(sk.find_bone(n)).origin

func _snap(name:String,at:Vector3,direction:Vector3,fov:float)->void:
 if path.is_empty() or DisplayServer.get_name()=="headless":return
 camera.fov=fov;camera.look_at_from_position(at,direction)
 await _frames()
 await RenderingServer.frame_post_draw
 var shot:=root.get_texture().get_image()
 check(shot.save_png(path.path_join(name+".png"))==OK,"wrote actual Godot image "+name)

func _run()->void:
 root.size=Vector2i(1280,720)
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):path=arg.trim_prefix("capture=")
  if arg=="low":low=true
 _make_stage()
 check(sk.get_bone_count()==38,"38 actual articulate BoneDry bones")
 check(sk.get_bone_parent(sk.find_bone("head"))==sk.find_bone("neck"),"BoneDry hierarchy survives Godot import")
 var shoulder_rest:=sk.get_bone_global_rest(sk.find_bone("upper_fore_L")).origin
 var eye_rest:=sk.get_bone_global_rest(sk.find_bone("eye_L")).origin
 check(shoulder_rest.distance_to(Vector3(.096,.438,-.083))<.0002,"stable physical paw-chain scale across body presets")
 check(eye_rest.distance_to(Vector3(.266,.635,-.0527))<.0002,"stable seated gaze and lid pivot across body presets")
 var skin_parts:=dog.find_children("*","MeshInstance3D",true,false)
 var coat:=sk.find_child("hounds_coat",true,false) as MeshInstance3D
 var fur:=sk.find_child("FurDetail",true,false) as MeshInstance3D
 check(skin_parts.size()<=2 and coat!=null and coat.skin!=null and coat.mesh.get_surface_count()<=15,"one skinned core and optional fiber shell")
 var iris:StandardMaterial3D
 var nose:StandardMaterial3D
 for surface in coat.mesh.get_surface_count():
  var material:=coat.mesh.surface_get_material(surface) as StandardMaterial3D
  if material==null:continue
  if material.resource_name.begins_with("iris"):iris=material
  if material.resource_name.begins_with("nasal_leather"):nose=material
 check(iris!=null and iris.albedo_texture!=null,"real Godot iris has the final brown pigment and pupil texture")
 check(nose!=null and nose.normal_enabled and nose.normal_texture!=null and nose.roughness_texture!=null,"real Godot nose exposes tactile normal and damp roughness")
 if low:
  check(fur!=null and fur.skin!=null and not fur.visible and coat.mesh.surface_get_array_index_len(0)==6000,"low hides its optional skinned fur and uses 2000 triangle coat")
  fur.show();check(fur.visible and fur.mesh.surface_get_array_index_len(0)==1344,"explicit high fur overrides low silhouette")
 else:
  check(fur!=null and fur.skin!=null and fur.visible,"optional fiber shell also follows the rig")
  motion.set_quality(true);check(not fur.visible,"low quality disables geometry fur")
  motion.set_quality(false);check(fur.visible,"close mode restores geometry fur")
 var imported_lods:Array=coat.mesh.get("_surfaces")[0].get("lods",[])
 check(imported_lods.size()>=4 and imported_lods[1].size()>imported_lods[3].size(),"native skinned LODs have progressive real index buffers")
 var binds:Array[int]=[]
 for i in coat.skin.get_bind_count():
  if coat.skin.get_bind_name(i) in [&"lid_L",&"lid_R"]:binds.append(i)
 var skin_arrays:Array=coat.mesh.surface_get_arrays(0)
 var joints:PackedInt32Array=skin_arrays[Mesh.ARRAY_BONES]
 var strengths:PackedFloat32Array=skin_arrays[Mesh.ARRAY_WEIGHTS]
 var lid_vertices:=[0,0]
 for i in joints.size():
  var side:=binds.find(joints[i])
  if side>=0 and strengths[i]>.20:lid_vertices[side]+=1
 check(lid_vertices[0]>2 and lid_vertices[1]>2,"independent lid bones animate visible upper socket vertices")
 var lid_normal:=_at(&"lid_L")
 motion.play_cue(&"blink")
 _step(6)
 check(_at(&"lid_L").y<lid_normal.y-.006,"real blink lowers upper eyelid")
 _step(8)
 for bone:StringName in [&"ear_L",&"ear_R",&"eye_L",&"eye_R",&"jaw",&"lid_L",&"lid_R",&"tail_03",&"lumbar"]:
  check(sk.find_bone(bone)>=0,"independent facial/body joint "+str(bone))
 var start:Vector3=_at(&"paw_fore_L")
 var thorax:Vector3=_at(&"thorax")
 _step(53)
 check(_at(&"paw_fore_L").distance_to(start)<.0001 and _at(&"thorax").distance_to(thorax)>.001,"independent respiration preserves ground contact")
 await _snap("01-standing",Vector3(.86,.61,1.08),Vector3(-.035,.36,0),50.)
 await _snap("02-portrait",Vector3(.68,.65,.27),Vector3(.27,.615,0),31.)
 motion.set_pose(&"lying")
 _step(90)
 check(float(motion._lid_rest)>.20 and float(motion._lid_rest)<.30,"quiet lying has a soft partial eyelid, not a closed blink")
 var head_index:=sk.find_bone(&"head")
 var head_start:=sk.get_bone_global_pose(head_index)
 var up_local:=head_start.basis.inverse()*Vector3.UP
 var rest_y:=up_local.dot(head_start.affine_inverse()*_at(&"lid_L"))
 motion.play_cue(&"ear_left",1.)
 _step(12)
 var attentive_y:=up_local.dot(sk.get_bone_global_pose(head_index).affine_inverse()*_at(&"lid_L"))
 check(float(motion._lid_rest)<.17 and attentive_y>rest_y+.0004,"sensed attention actually opens the rested upper lid")
 motion.look_at_target(dog.to_global(Vector3(.82,.43,-.25)))
 _step(18)
 check(float(motion._eye_yaw)>0.12,"gaze responds toward the real supplied player mark")
 motion.set_pose(&"standing")
 _step(70)
 for pose:StringName in [&"sitting",&"lying",&"sleeping",&"standing"]:
  motion.set_pose(pose)
  _step(74)
  poses[pose]=_at(&"pelvis").y
  head_poses[pose]=_at(&"head").y
  for chain:Array in motion.CHAINS:
   var p:=_at(chain[3])
   check(p.is_finite() and is_equal_approx(p.y,.033),str(pose)+" stable grounded foot "+str(chain[3]))
  if pose==&"sleeping":
   await _snap("03-sleeping",Vector3(.72,.54,.87),Vector3(-.01,.20,0),49.)
  if pose==&"lying":
   await _snap("04-lying-lamp",Vector3(.75,.51,.86),Vector3(-.01,.21,0),44.)
 check(float(poses.standing)-float(poses.sleeping)>.23 and float(poses.sitting)<float(poses.standing)-.18,"independent authored torso poses")
 check(float(head_poses.standing)-float(head_poses.sleeping)>.23,"head follows torso to actual sleeping height")
 motion.set_pose(&"sitting");_step(62)
 desk.show()
 for z in [-.16,0.,.16]:
  contacts.clear()
  var target:=dog.to_global(Vector3(.356,.39,z))
  motion.set_paw_target(target)
  motion.play_cue(&"card_paw",1.)
  _step(37)
  check(contacts.size()==1 and contacts[0].distance_to(target)<.01,"touches real slot at Z "+str(z))
  check(_at(&"lower_fore_L").y<_at(&"upper_fore_L").y-.025,"paw-on-felt does not form an upside-down elbow")
  if is_zero_approx(z):
   await _snap("05-card-paw",Vector3(.84,.59,.65),Vector3(.07,.37,0),43.)
  _step(57)
  check(contacts.size()==1,"no duplicate paw contact at Z "+str(z))
 motion.set_paw_target(dog.to_global(Vector3(.356,.39,0.)))
 motion.play_cue(&"card_rest")
 _step(140)
 var head:=sk.find_bone("head")
 var snout_local:=sk.get_bone_global_rest(head).affine_inverse()*Vector3(.381,.588,0.)
 var snout:=sk.get_bone_global_pose(head)*snout_local
 check(snout.y>.385 and snout.y<.465,"bored head actually reaches the tray with eye clearance")
 motion.cancel_cue(&"card_rest")
 desk.hide()
 motion.set_pose(&"standing");_step(60)
 var home:=motion.global_position
 var target:=home+Vector3(.23,0,0.)
 check(not motion.go_to_mark(&"player",home+Vector3(0,0,.4)),"rejects route through furnishings")
 check(motion.go_to_mark(&"player",target),"validated short attention path")
 var previous:=sk.to_global(_at(&"paw_fore_R"))
 var planted:=true
 for i in range(90):
  _step(1)
  # This right forepaw stays on its ground contact until phase .42.
  var now:=sk.to_global(_at(&"paw_fore_R"))
  if i<36 and not now.is_equal_approx(previous):planted=false
  previous=now
 _step(78)
 check(planted,"stance foot remains fixed in world coordinates during root motion")
 check(motion.global_position.distance_to(target)<.001 and arrivals==[&"player"],"arrives at exact attention mark once")
 check(motion.go_to_mark(&"bed",home),"bed route available without snapping")
 _step(220)
 check(motion.global_position.distance_to(home)<.001 and arrivals==[&"player",&"bed"],"short back route returns to original bed")
 lamp.hide()
 motion.set_pose(&"lying");_step(70)
 await _snap("06-window-only",Vector3(.67,.52,-.65),Vector3(-.018,.24,0),52.)
 var t0:=Time.get_ticks_usec()
 _step(180)
 print("Zhuchka headless CPU animation only us/update: ",(Time.get_ticks_usec()-t0)/180.0)
 print("Zhuchka motion: ",checks-failures,"/",checks," ",DisplayServer.get_name())
 podium.queue_free();await _frames();quit(1 if failures>0 else 0)
