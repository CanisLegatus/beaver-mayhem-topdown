extends SceneTree
# Original character-paw animation with a rigid decorative prop. Everything
# authored offline: no bone solving and no animation generation in the game.
func _initialize():
 var args=OS.get_cmdline_user_args()
 var state=GLTFState.new();var d=GLTFDocument.new()
 assert(d.append_from_file(args[0],state)==OK)
 var scene=d.generate_scene(state)
 var model:=Node3D.new();model.name="SaltKeeper"
 var rig:=Skeleton3D.new();rig.name="Armature";model.add_child(rig);rig.owner=model
 var names=["Prop","LeftSleeve","LeftWrist","LeftPads","RightSleeve","RightWrist","RightPads"]
 var pivots:Array[Vector3]=[Vector3.ZERO]
 for side in [-1,1]:
  var station:=.068 if side==-1 else -.216
  pivots.append(Vector3(side*.22,-.16,station+.21))
  pivots.append(Vector3(side*.103,-.088,station+.073))
  pivots.append(Vector3(side*.065,-.035,station-.005))
 for i in names.size():
  rig.add_bone(names[i]);var parent:int=[-1,0,1,2,0,4,5][i]
  rig.set_bone_parent(i,parent)
  rig.set_bone_rest(i,Transform3D(Basis.IDENTITY,pivots[i]-(pivots[parent] if parent>=0 else Vector3.ZERO)))
 rig.reset_bone_poses()
 var skin:=rig.create_skin_from_rest_transforms()
 var slots:Dictionary={}
 var R:=Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,PI/2.)
 var nweighted:=0
 for child in scene.find_children("*","MeshInstance3D",true,false):
  for i in child.mesh.get_surface_count():
   var mat:StandardMaterial3D=child.mesh.surface_get_material(i)
   var key=mat.resource_name
   if key in ["sleeve","cuff","walnut","heartwood","fur","paw","claw"]:
    mat.albedo_texture=load("res://assets/jobs/guard/pine.png" if key in ["walnut","heartwood"] else "res://assets/jobs/guard/burlap.png")
    mat.uv1_triplanar=true;mat.uv1_scale=Vector3(3.2,3.8,1.3) if key in ["walnut","heartwood"] else Vector3(3.8,3.8,3.8)
    mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    mat.albedo_color=mat.albedo_color.lightened(.20)
   if key=="patina":mat.roughness=.52
   if not slots.has(key):
    var tool=SurfaceTool.new();tool.begin(Mesh.PRIMITIVE_TRIANGLES);tool.set_material(mat);slots[key]=tool
   var tool:SurfaceTool=slots[key]
   var arr:Array=child.mesh.surface_get_arrays(i)
   var indices:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
   var label:=str(child.name)
   for idx:int in indices:
    var v:Vector3=R*arr[Mesh.ARRAY_VERTEX][idx]
    var side:=1 if v.x<0 else 4
    var nameskin:=label.begins_with("coat_sleeve") or label.begins_with("stitched_cuff") or label.begins_with("paw_wrist") or label.begins_with("folded_digit") or label.begins_with("worn_claw") or label.begins_with("cuff_darning")
    var bone_a:=0;var bone_b:=0;var wb:=0.
    if nameskin:
     nweighted+=1
     if label.begins_with("coat_sleeve"):
      bone_a=side;bone_b=side+1
      wb=.52*(1.-smoothstep(.09,.19,absf(v.x)))
     elif label.begins_with("folded_digit") or label.begins_with("worn_claw"):
      bone_a=side+1;bone_b=side+2;wb=clampf(.55+(0.075-absf(v.x))*12.,.40,.98)
     elif label.begins_with("paw_wrist"):
      bone_a=side;bone_b=side+1;wb=clampf(.82+(.1-absf(v.x))*6.,.4,1.)
     else:
      bone_a=side;bone_b=side+1;wb=.45
    tool.set_bones(PackedInt32Array([bone_a,bone_b,0,0]))
    tool.set_weights(PackedFloat32Array([1.-wb,wb,0.,0.]))
    tool.set_normal((R*arr[Mesh.ARRAY_NORMAL][idx]).normalized())
    if arr[Mesh.ARRAY_TEX_UV]!=null:tool.set_uv(arr[Mesh.ARRAY_TEX_UV][idx])
    tool.add_vertex(v)
 var mesh:=ArrayMesh.new()
 for key in slots:slots[key].index();slots[key].commit(mesh)
 var skinmesh:=MeshInstance3D.new();skinmesh.name="Handcrafted";skinmesh.mesh=mesh
 rig.add_child(skinmesh);skinmesh.owner=model;skinmesh.skeleton=NodePath("..");skinmesh.skin=skin
 skinmesh.layers=16;skinmesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var animator:=AnimationPlayer.new();animator.name="Performance";model.add_child(animator);animator.owner=model
 var lib:=AnimationLibrary.new()
 var clips={
 "raise":[.46,[0.,.17,.48,.76,1.],[0.,-.20,1.,.72,.60]],
 "lower":[.44,[0.,.19,.47,.77,1.],[.60,.84,.30,-.10,0.]],
 "rest":[2.8,[0.,.25,.60,.82,1.],[0.,.09,0.,-.07,0.]],
 "settle":[2.1,[0.,.26,.55,.79,1.],[.60,.70,.60,.49,.60]],
 "response":[.44,[0.,.08,.24,.46,.74,1.],[.60,1.70,2.1,.16,.79,.60]]}
 # The fingertips curl first, wrist follows the cuff on the upward movement;
 # release reverses the order. The three asymmetric channels per side are
 # keyed independently. Interpolated loops match their first/last pose.
 for clip:String in clips:
  var c:Array=clips[clip];var a:=Animation.new();a.length=c[0]
  if clip in ["rest","settle"]:a.loop_mode=Animation.LOOP_LINEAR
  for i in range(1,7):
   var k:=a.add_track(Animation.TYPE_ROTATION_3D)
   a.track_set_path(k,NodePath("Armature:"+names[i]))
   a.track_set_interpolation_type(k,Animation.INTERPOLATION_CUBIC)
   var kind:=(i-1)%3;var hand:=1. if i<4 else -1.
   var mag:Vector3=[Vector3(2.,1.5,2.),Vector3(-3.1,-1.7,-4.8),Vector3(-2.,-3.,6.4)][kind]
   if hand<0.:mag=mag*Vector3(.68,-.82,-.77)
   for j:int in c[1].size():
    var u:float=c[1][j]
    if j>0 and j<c[1].size()-1 and clip in ["raise","lower","response"]:
     u=clampf(u+[-.035,.015,.045][kind]*hand,.002,.998)
    a.rotation_track_insert_key(k,a.length*u,Quaternion.from_euler(mag*(PI/180.)*float(c[2][j])))
  lib.add_animation(clip,a)
 animator.add_animation_library("",lib)
 var packed:=PackedScene.new();assert(packed.pack(model)==OK)
 var result:=ResourceSaver.save(packed,args[1],ResourceSaver.FLAG_COMPRESS)
 print("SALT_RIG bones=",rig.get_bone_count()," clips=",animator.get_animation_list()," weighted_index_samples=",nweighted," surfaces=",mesh.get_surface_count()," result=",result)
 scene.free();model.free();quit(result)
