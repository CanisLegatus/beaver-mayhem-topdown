extends SceneTree
# Run in the complete Fashion staging checkout after the venue GLB import.
const Audience = preload("res://scripts/jobs/fashion/audience.gd")
const Venue = preload("res://assets/jobs/fashion/atelier-nocturne.glb")
var stage: Node3D
var triangles: Array[Dictionary] = []
var failures := 0
var checks := 0

func _initialize() -> void:
 _run.call_deferred()

func _assert(ok: bool, label: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  push_error(label)

func _traverse(node: Node) -> void:
 if node is MeshInstance3D:
  var holder: MeshInstance3D = node
  if holder.mesh != null:
   var b := holder.global_transform
   var faces := holder.mesh.get_faces()
   for i in range(0, faces.size(), 3):
    var a := b * faces[i]
    var c := b * faces[i+1]
    var d := b * faces[i+2]
    var lo := a.min(c).min(d)
    var hi := a.max(c).max(d)
    if lo.y <= 1.03 and hi.y >= -.04:
     triangles.append({"a":a,"b":c,"c":d,"lo":lo,"hi":hi,"name":holder.name})
 for child in node.get_children():
  _traverse(child)

func _under(p: Vector3, raise: float, drop: float) -> float:
 var best := -100.0
 var from := p + Vector3.UP*raise
 var to := p - Vector3.UP*drop
 for tri in triangles:
  if p.x < tri.lo.x or p.x > tri.hi.x or p.z < tri.lo.z or p.z > tri.hi.z or from.y < tri.lo.y or to.y > tri.hi.y:
   continue
  var contact: Variant = Geometry3D.segment_intersects_triangle(from,to,tri.a,tri.b,tri.c)
  if contact is Vector3:
   best=maxf(best,contact.y)
 return best

func _path_clear(a: Vector3, b: Vector3) -> bool:
 var lo := a.min(b)
 var hi := a.max(b)
 for tri in triangles:
  if hi.x < tri.lo.x or lo.x > tri.hi.x or hi.y < tri.lo.y or lo.y > tri.hi.y or hi.z < tri.lo.z or lo.z > tri.hi.z:
   continue
  var contact: Variant = Geometry3D.segment_intersects_triangle(a,b,tri.a,tri.b,tri.c)
  if contact is Vector3:
   return false
 return true

func _run() -> void:
 stage=Node3D.new();root.add_child(stage)
 var venue := Venue.instantiate()
 stage.add_child(venue)
 var cast := Audience.new()
 stage.add_child(cast)
 _traverse(venue)
 var max_cushion_error := 0.0
 var max_floor_error := 0.0
 for m in cast.members:
  var p: Vector3 = m.node.global_position
  var inner := p + Vector3(0,.45,0)
  var cushion := _under(inner,.045,.045)
  var seat_error := absf(cushion-inner.y)
  max_cushion_error = maxf(max_cushion_error,seat_error)
  _assert(seat_error < .025,"Physical chair cushion is at the seated hip: %s (%f)" % [p,seat_error])
  for x in [-.13,.13]:
   var foot: Vector3 = m.node.to_global(Vector3(x,.005,.47))
   var sole := _under(foot,.023,.023)
   var floor_error := absf(sole-foot.y)
   max_floor_error=maxf(max_floor_error,floor_error)
   _assert(floor_error < .023,"Foot contact is supported by actual carpet, dais or riser: %s (%f)" % [foot,floor_error])
  if m.judge:
   for x in [-.13,.13]:
    for y in [.035,.22,.435]:
     var near: Vector3 = m.node.to_global(Vector3(x,y,.292))
     var toe: Vector3 = m.node.to_global(Vector3(x,y,.585))
     _assert(_path_clear(near,toe),"Physically hollow desk at judge knee and shoe %s -> %s" % [near,toe])
 print("FASHION_PHYSICAL_SEATING %d/%d seats=27 max cushion delta=%.3fm max sole delta=%.3fm geometry triangles=%d" % [checks-failures,checks,max_cushion_error,max_floor_error,triangles.size()])
 quit(1 if failures else 0)
