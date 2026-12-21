extends SceneTree
# Geometry-only complement to actual booth/yard screenshots.
# Run from the complete game: godot --headless -s tests/guard_blender_g3_neck.gd
# Optional external candidate .glbs: -- --full=/abs/path --low=/abs/path
const Motion := preload("res://scripts/jobs/zhuchka_motion.gd")
const Face := preload("res://scripts/jobs/zhuchka_release_face.gd")
const Chase := preload("res://scripts/jobs/guard_chase_cast.gd")
const WELD_EPS := 0.0001
const FAR := 0.10
const MAX_EXPOSED_P90 := 0.020
const MAX_EXPOSED_ANY := 0.035
const GRAFT := &"zhuchka_blender_g3_direct_coat"
const SECTORS := ["nape", "left cheek", "right cheek", "throat"]
var failures := 0
var missing_geometry := false
var report_only := false

func _initialize() -> void: _run.call_deferred()

func _bad(label: String) -> void:
	failures += 1
	print("NECK_GATE_FAIL ", label)

# Topology gives the actual open neck loop on main skin. Weld positional duplicates from UV splits.
func _seam(head: MeshInstance3D) -> PackedVector3Array:
	var surface := head.mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var tri: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
	var unique: Dictionary = {}
	var points: PackedVector3Array = []
	var mapping: PackedInt32Array = []
	for v: Vector3 in pos:
		var discretized := Vector3i((v / WELD_EPS).round())
		if not unique.has(discretized):
			unique[discretized] = points.size()
			points.push_back(v)
		mapping.push_back(unique[discretized])
	var edges: Dictionary = {}
	for i in range(0, tri.size(), 3):
		for k in 3:
			var a := mapping[tri[i + k]]
			var b := mapping[tri[i + (k+1)%3]]
			if a == b: continue
			var key := Vector2i(mini(a,b), maxi(a,b))
			edges[key] = int(edges.get(key, 0)) + 1
	var graph: Dictionary = {}
	for e: Vector2i in edges:
		if edges[e] == 1:
			if not graph.has(e.x): graph[e.x] = []
			if not graph.has(e.y): graph[e.y] = []
			graph[e.x].append(e.y)
			graph[e.y].append(e.x)
	var seen: Dictionary = {}
	var best: PackedInt32Array = []
	for i: int in graph:
		if seen.has(i): continue
		var queue: Array[int] = [i]
		var first := 0
		seen[i] = true
		var component: PackedInt32Array = []
		var lab := true
		while first < queue.size():
			var a := queue[first]
			first += 1
			component.push_back(a)
			var p := points[a]
			# Region of the approved overlay's rear opening, not brow/ear/lip micro-holes.
			lab = lab and p.x >= -0.134 and p.x <= 0.006 and p.y >= -0.09 and p.y <= 0.049 and absf(p.z) < 0.087
			for b: int in graph[a]:
				if not seen.has(b):
					seen[b] = true
					queue.append(b)
		if lab and component.size() > best.size(): best = component
	var result: PackedVector3Array = []
	for i in best: result.push_back(points[i])
	return result

func _face_position(face: Node3D, head: MeshInstance3D, p: Vector3) -> Vector3:
	# Production shader's ear/jaw vertex deformation. Blink morphs only affect the
	# orbital patch, not this opening; verify this separately if the overlay changes.
	var side := smoothstep(.058,.093,absf(p.z))*(1-smoothstep(.028,.073,p.x))*smoothstep(-.077,-.002,p.y)
	var lower := smoothstep(.049,.105,p.x)*(1-smoothstep(-.056,-.014,p.y))*(1-smoothstep(.040,.065,absf(p.z)))
	var ear: Transform3D = face.call("_joint_local_delta", &"ear_L" if p.z < 0. else &"ear_R")
	var jaw: Transform3D = face.call("_joint_local_delta", &"jaw")
	return head.to_global(p + (ear*p - p)*side + (jaw*p-p)*lower*.78)

func _sector(p: Vector3) -> int:
	if p.y > 0.003: return 0
	if p.y < -0.052: return 3
	return 1 if p.z < 0. else 2

func _skin_vertices(mesh: MeshInstance3D, sk: Skeleton3D, a: Array) -> PackedVector3Array:
	var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var stride := int(idx.size()/float(vertices.size()))
	var poses: Array[Transform3D] = []
	for i in mesh.skin.get_bind_count():
		var named := mesh.skin.get_bind_name(i)
		var k := mesh.skin.get_bind_bone(i) if named.is_empty() else sk.find_bone(named)
		if k < 0: return []
		poses.append(sk.global_transform * sk.get_bone_global_pose(k) * mesh.skin.get_bind_pose(i))
	var result: PackedVector3Array = []
	for v in vertices.size():
		var p := Vector3.ZERO
		for i in stride:
			var w := weights[v*stride+i]
			if w > 0.0: p += w * (poses[idx[v*stride+i]] * vertices[v])
		result.push_back(p)
	return result

func _nearest_sq(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var ab := b-a
	var ac := c-a
	var normal := ab.cross(ac)
	var n2 := normal.length_squared()
	if n2 > 1e-14:
		var p2 := p - normal * ((p-a).dot(normal)/n2)
		if normal.dot(ab.cross(p2-a)) >= 0. and normal.dot((c-b).cross(p2-b)) >= 0. and normal.dot((a-c).cross(p2-c)) >= 0.:
			return p.distance_squared_to(p2)
	return minf(p.distance_squared_to(Geometry3D.get_closest_point_to_segment(p,a,b)),
		minf(p.distance_squared_to(Geometry3D.get_closest_point_to_segment(p,b,c)),
			p.distance_squared_to(Geometry3D.get_closest_point_to_segment(p,c,a))))

func _measure(label: String, mesh: MeshInstance3D, sk: Skeleton3D, face: Node3D, head: MeshInstance3D,
		loop: PackedVector3Array, a: Array, tri: PackedInt32Array) -> void:
	var vertices := _skin_vertices(mesh,sk,a)
	if vertices.is_empty() or tri.size() < 3:
		missing_geometry=true
		_bad(label+" has no evaluable triangles")
		return
	var near: PackedVector3Array = []
	for p in loop: near.push_back(_face_position(face,head,p))
	var center := Vector3.ZERO
	for p in near: center += p
	center /= near.size()
	var bounds := AABB(center, Vector3.ZERO)
	for p in near: bounds=bounds.expand(p)
	bounds = bounds.grow(FAR)
	# Deformed neck neighbourhood. Rays leave forward and obey parity; using an
	# upward-forward and outward-forward ray avoids an edge hit becoming coverage.
	var faces: Array[PackedVector3Array] = []
	var boxes: Array[AABB] = []
	for i in range(0, tri.size(), 3):
		var x := vertices[tri[i]]
		var y := vertices[tri[i+1]]
		var z := vertices[tri[i+2]]
		var box := AABB(x,Vector3.ZERO).expand(y).expand(z).grow(.00002)
		if box.intersects(bounds):
			faces.append(PackedVector3Array([x,y,z]))
			boxes.append(box.grow(FAR))
	var samples: Array[Array] = [[],[],[],[]]
	var inside := 0
	for i in near.size():
		var p := near[i]
		var direction := (head.global_basis * Vector3(1.,.393,0.129)).normalized()
		var second := (head.global_basis * Vector3(1., .127, -.391 if loop[i].z<0 else .391)).normalized()
		var hit := [[],[]]
		var distance := FAR*FAR
		for t in faces.size():
			var f := faces[t]
			if not boxes[t].has_point(p): continue
			distance = minf(distance, _nearest_sq(p,f[0],f[1],f[2]))
			for d in 2:
				var toward := direction if d==0 else second
				var cut = Geometry3D.segment_intersects_triangle(p+0.00005*toward,p+FAR*toward,f[0],f[1],f[2])
				if cut is Vector3:
					var v := p.distance_to(cut)
					if not hit[d].any(func(h):return absf(h-v)<0.0001): hit[d].append(v)
		var covered: bool = hit[0].size()%2 == 1 and hit[1].size()%2 == 1
		inside += int(covered)
		samples[_sector(loop[i])].append(0.0 if covered else sqrt(distance))
	var out: Array[String] = []
	for k in 4:
		var x := samples[k]
		if x.size() < 6:
			missing_geometry=true
			_bad(label+" missing anatomical region "+SECTORS[k])
			continue
		x.sort()
		var p90: float = x[int(floor((x.size()-1)*.9))]
		var worst: float = x.back()
		out.append("%s %.1f/%.1f mm (%d)" % [SECTORS[k],p90*1000,worst*1000,x.size()])
		if p90 > MAX_EXPOSED_P90 or worst > MAX_EXPOSED_ANY:
			_bad(label+" exposed gap "+out.back())
	print(label," covered ",inside,"/",loop.size()," || ", ", ".join(out))

func _instance(path: String) -> Node3D:
	if path.begins_with("res://"):
		var asset := load(path) as PackedScene
		return asset.instantiate() as Node3D if asset else null
	var importer := GLTFDocument.new()
	var state := GLTFState.new()
	return importer.generate_scene(state) as Node3D if importer.append_from_file(path,state)==OK else null

func _quality(path: String, low: bool) -> void:
	var label := "mobile" if low else "close"
	var holder := Node3D.new();root.add_child(holder)
	var dog := Motion.new();holder.add_child(dog)
	var model := _instance(path)
	if model == null:
		missing_geometry=true
		_bad(label+" could not load "+path);holder.queue_free();return
	dog.add_child(model)
	var rigs := model.find_children("*","Skeleton3D",true,false)
	if rigs.size() != 1:
		missing_geometry=true
		_bad(label+" no unambiguous production skeleton");holder.queue_free();return
	var sk := rigs[0] as Skeleton3D
	if not dog.configure(sk,low):
		missing_geometry=true
		_bad(label+" failed to configure production motion");holder.queue_free();return
	dog.set_process(false)
	var face := Face.new();dog.add_child(face)
	var body := model.find_child("hounds_coat",true,false) as MeshInstance3D
	if body == null or body.skin == null:
		missing_geometry=true
		_bad(label+" missing runtime skin");holder.queue_free();return
	# Actual setup calls production trim on the body. Never protect the candidate
	# from that path just to make acceptance green.
	face.setup(sk,model,low,null,Vector3(.4,.6,.4))
	dog.visual_face=face
	var head := face.head
	var loop := _seam(head)
	var actual := body.mesh as ArrayMesh
	var surface := -1
	for i in actual.get_surface_count():
		if actual.surface_get_material(i) and String(actual.surface_get_material(i).resource_name).begins_with(String(GRAFT)):
			surface=i
			break
	if surface < 0 or loop.size() < 70:
		missing_geometry=true
		_bad(label+" wrong graft/neck loop (mesh surface %d, boundary %d)" % [surface,loop.size()])
		holder.queue_free();return
	var a := actual.surface_get_arrays(surface)
	if a[Mesh.ARRAY_VERTEX] == null or a[Mesh.ARRAY_BONES] == null or a[Mesh.ARRAY_WEIGHTS] == null:
		missing_geometry=true
		_bad(label+" graft absent skin channels");holder.queue_free();return
	var tiers: Array[PackedInt32Array] = [a[Mesh.ARRAY_INDEX]]
	var data: Array = actual.get("_surfaces")
	var lods: Array = data[surface].get("lods",[])
	for i in range(1,lods.size(),2):
		if lods[i] is PackedInt32Array:
			tiers.push_back(lods[i])
		elif lods[i] is PackedByteArray:
			var bytes: PackedByteArray = lods[i]
			var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var step := 2 if verts.size() <= 65536 else 4
			if bytes.size() % (step*3) != 0:
				_bad(label+" malformed renderer LOD buffer")
				continue
			var indices: PackedInt32Array = []
			for at in range(0,bytes.size(),step):
				indices.push_back(bytes.decode_u16(at) if step==2 else bytes.decode_u32(at))
			if not indices.is_empty(): tiers.push_back(indices)
	var chase:=Chase.new();chase.dog=dog
	print(label," actual post-trim Blender G3 DIRECT: ",tiers[0].size()/3," tris; active overlay loop ",loop.size(),"; renderer index tiers ",tiers.size())
	dog._evaluate(0.016)
	for index in tiers.size(): _measure(label+" neutral tier "+str(index),body,sk,face,head,loop,a,tiers[index])
	# Real production IK, sampled both planted/airborne beats and full forward lunge.
	for phase in [.08,.32,.56,.81]:
		chase._gallop(phase,1.0,1.0 if phase>.8 else 0.,.033,.98)
		sk.force_update_all_bone_transforms()
		for index in tiers.size():
			_measure(label+" gallop %.2f tier %d" % [phase,index],body,sk,face,head,loop,a,tiers[index])
	holder.queue_free()

func _run() -> void:
	var paths := ["res://assets/jobs/guard/zhuchka-rigged.glb","res://assets/jobs/guard/zhuchka-rigged-low.glb"]
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--full="): paths[0]=arg.trim_prefix("--full=")
		if arg.begins_with("--low="): paths[1]=arg.trim_prefix("--low=")
		if arg=="--report-only": report_only=true
	_quality(paths[0],false)
	await process_frame
	_quality(paths[1],true)
	print("Blender G3 DIRECT neck geometry acceptance: ",failures," threshold breaches (p90 20 mm / max 35 mm)")
	quit(1 if missing_geometry or (failures>0 and not report_only) else 0)
