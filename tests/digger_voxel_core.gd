extends SceneTree
const Terrain=preload("res://scripts/jobs/mining/voxel_quarry.gd")
const Terminal=preload("res://scripts/jobs/mining/terminal.gd")
var total:=0
var failed:=0
func check(ok:bool,msg:String)->void:
 total+=1
 if not ok:failed+=1;printerr("FAIL DIGGER CORE: ",msg)
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var quarry=Terrain.new();root.add_child(quarry);quarry.setup()
 await physics_frame;await process_frame
 check(quarry.field.size()==Terrain.DIM.x*Terrain.DIM.y*Terrain.DIM.z,"bounded 3D scalar field")
 check(Terrain.DIM.y*Terrain.CELL>=30.,"31m volume")
 check(quarry.get_cell(Vector3i(45,12,45)) in [2,3],"real deep excavatable solid")
 check(not quarry.nodes.has(Vector3i(4,1,4)),"buried interior has no eager mesh or collider")
 check(quarry.get_cell(Vector3i(45,0,45))==4,"fixed bottom bedrock")
 check(quarry.get_cell(Vector3i(0,20,45))==4,"fixed deep side bedrock")
 var mixed:=0;var seam_count:=0;var seam_good:=true;var identical_shape_count:=0
 var seen:Dictionary={}
 for key:Vector3i in quarry.nodes:
  var row:Dictionary=quarry.nodes[key]
  var mesh:ArrayMesh=row.mesh.mesh
  if mesh==null:continue
  var arr:=mesh.surface_get_arrays(0);var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
  for i in vertices.size():
   var n:Vector3=normals[i]
   if absf(n.x)>.08 and absf(n.y)>.08 or absf(n.z)>.08 and absf(n.y)>.08 or absf(n.x)>.08 and absf(n.z)>.08:mixed+=1
   var p:Vector3=vertices[i];var token:=Vector3i((p*100000.).round())
   if seen.has(token) and seen[token][0]!=key:
    seam_count+=1
    if n.distance_to(seen[token][1])>.0001 or p.distance_to(seen[token][2])>.0001:seam_good=false
   else:seen[token]=[key,n,p]
  var shape:ConcavePolygonShape3D=row.shape.shape
  if shape and shape.get_faces().size()==mesh.get_faces().size():identical_shape_count+=1
 check(mixed>100,"surface normals include real curved slopes, not orthogonal cube-only faces")
 check(seam_count>100 and seam_good,"same positions and normals across chunk seams")
 check(identical_shape_count==quarry.nodes.size(),"every rendered mesh has matching physical triangle count")
 var initial:int=quarry.removed_total
 var blocked=quarry.dig(Vector3.ZERO,Vector3.UP,Vector3.ZERO,false,true)
 check(blocked.count==0,"no shovel")
 blocked=quarry.dig(Vector3.ZERO,Vector3.UP,Vector3.ZERO,true,false)
 check(blocked.count==0,"no support")
 check(quarry.removed_total==initial,"rejected stroke never changes density")
 # Independent unit fixture hits the initial surface from a safe work pose.
 var hit:=Vector3(0.,-.02,-1.)
 var r:Dictionary=quarry.dig(hit,Vector3.UP,Vector3(0.,0.,1.5),true,true)
 check(r.count>0 and r.count<=Terrain.MAX_CELLS,"bounded finite scoop")
 check(r.work<=Terrain.MAX_ENERGY and is_equal_approx(r.volume,float(r.count)*pow(Terrain.CELL,3.)),"budget & accounted cubic volume")
 for c:Vector3i in r.get("cells",[]):check(quarry.get_cell(c)==0 and quarry.density(c)<0.,"actual scalar samples removed")
 check(quarry.last_dirty_count<=8,"local seam chunks")
 await physics_frame
 var occupied:=0
 for m:int in quarry.occupancy:
  if m>0:occupied+=1
 check(occupied==quarry.initial_solid-quarry.removed_total,"persistent 3D mass ledger")
 print("DIGGER_CORE_GEOMETRY mixed=",mixed," seam_shared=",seam_count," shape_chunks=",identical_shape_count," last_us=",quarry.last_build_us)
 var fs=Terminal.new();fs.metrics=func():return "volume="+str(quarry.volume())
 check(fs.execute("pwd")=="/home/bobr","pwd")
 check(fs.execute("mkdir lab").is_empty() and fs.execute("cd lab").is_empty(),"mkdir+cd")
 check(fs.execute("touch a").is_empty() and fs.execute("echo 'field work' > a").is_empty() and fs.execute("cat a")=="field work\n","actual file edits/read")
 check(fs.execute("cat /proc/dig_status").begins_with("volume="),"dynamic file")
 check(fs.execute("echo fail > /proc/dig_status").contains("недоступный"),"protected proc")
 check(fs.execute("cat /etc/passwd").begins_with("cat:"),"no host files")
 check(fs.execute("echo $(whoami)")=="$(whoami)","literal command substitution; no OS")
 check(fs.execute("cd ../../../../..").is_empty() and fs.cwd=="/","root bounded")
 fs.execute("clear");check(fs.history.is_empty(),"clear terminal")
 print("DIGGER_CORE ",total-failed,"/",total)
 quit(0 if failed==0 else 1)
