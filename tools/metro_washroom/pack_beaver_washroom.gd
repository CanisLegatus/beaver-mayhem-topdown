extends SceneTree
# Offline-only: strip only the previous fixtures out of both material-batched shells,
# then pack the Blender assembly as a native Godot resource. The doors are independent.
func old_fixture(v:Vector3)->bool:
 for z in [-6.19,-4.22]:
  if v.x>9.76 and v.x<10.90 and v.y>0.0 and v.y<1.74 and absf(v.z-z)<.34:return true
  if v.x>9.29 and v.x<9.60 and v.y>.57 and v.y<.85 and absf(v.z-(z-.69))<.13:return true
  if v.x>8.59 and v.x<8.76 and v.y>1.47 and v.y<1.70 and v.z>z-.97 and v.z<z-.70:return true
 # Refit the whole sink alcove, including the former roots that intersected
 # both mirror faces and an obsolete mid-wall shelf that protruded through them.
 if v.x>5.62 and v.x<7.975 and v.y>.067 and v.y<3.86 and v.z> -7.437 and v.z< -6.835:return true
 if v.x>6.70 and v.x<8.235 and v.y>1.187 and v.y<2.136 and v.z> -7.324 and v.z< -7.205:return true
 return false

func cabinet_fixture(v:Vector3)->bool:
 return v.x>6.70 and v.x<8.235 and v.y>1.187 and v.y<2.136 and v.z> -7.324 and v.z< -7.205

func _initialize():
 var args:=OS.get_cmdline_user_args()
 var dst:=args[0]
 var packed:=PackedScene.new()
 var doc:=GLTFDocument.new();var state:=GLTFState.new()
 if doc.append_from_file(args[1],state)!=OK:push_error("Cannot import authored blend assembly");quit(1);return
 var authored:=doc.generate_scene(state) as Node3D
 authored.name="BeaverWashroomJoinery"
 var faces:=0;var surfaces:=0
 for n:MeshInstance3D in authored.find_children("*","MeshInstance3D",true,false):
  n.owner=authored
  # The inherited encounter renderer is mobile-compatible; mesh geometry is immutable after load.
  n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  n.visibility_range_end=8.5
  for i in n.mesh.get_surface_count():
   faces+=n.mesh.surface_get_array_index_len(i)/3;surfaces+=1
 if packed.pack(authored)!=OK or ResourceSaver.save(packed,dst.path_join("beaver_washroom.scn"),ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
 authored.free()
 print("Blender assembly ",faces," triangles, ",surfaces," material-part surfaces")
 for lod in ["near","far"]:
  var p:PackedScene=load("res://assets/metro/production/beaver/%s/facilities.scn"%lod)
  var room:=p.instantiate()
  var model:MeshInstance3D=room.get_child(0)
  var mesh:ArrayMesh=model.mesh
  var clean:=ArrayMesh.new();var removed:=0
  for i in mesh.get_surface_count():
   var a:=mesh.surface_get_arrays(i)
   var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX]
   var kept:=PackedInt32Array()
   for tri in range(0,ids.size(),3):
    var pa:=v[ids[tri]]
    var pb:=v[ids[tri+1]]
    var pc:=v[ids[tri+2]]
    # Centroid with per-vertex guard: preserve structural wall/floor faces that
    # run beyond the removed fixture volume.
    if (cabinet_fixture(pa) and cabinet_fixture(pb) and cabinet_fixture(pc)) or (old_fixture((pa+pb+pc)/3.) and pa.distance_to(pb)<1.02 and pa.distance_to(pc)<1.02 and pb.distance_to(pc)<1.02):
     removed+=1;continue
    for j in 3:kept.append(ids[tri+j])
   if kept.is_empty():continue
   var remap:={}
   var source:=PackedInt32Array()
   for j in kept.size():
    var index:=kept[j]
    if not remap.has(index):
     remap[index]=source.size();source.append(index)
    kept[j]=remap[index]
   for j in range(Mesh.ARRAY_INDEX):
    var attrib=a[j]
    if attrib==null or attrib.size()==0:continue
    var stride:int=attrib.size()/v.size()
    var trimmed=attrib.duplicate()
    trimmed.resize(source.size()*stride)
    for k in source.size():
     for m in stride:trimmed[k*stride+m]=attrib[source[k]*stride+m]
    a[j]=trimmed
   a[Mesh.ARRAY_INDEX]=kept
   clean.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
   clean.surface_set_material(clean.get_surface_count()-1,mesh.surface_get_material(i))
  model.mesh=clean
  var result:=PackedScene.new()
  if result.pack(room)!=OK or ResourceSaver.save(result,dst.path_join("facilities-"+lod+".scn"),ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
  print(lod,": removed ",removed," stale fixture triangles; retained shell and ",clean.get_surface_count()," surfaces")
  room.free()
 quit()
