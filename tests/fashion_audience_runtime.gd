extends SceneTree

const Audience = preload("res://scripts/jobs/fashion/audience.gd")
var failures := 0
var checks := 0
func check(ok: bool, label: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  push_error(label)

func _initialize() -> void:
 call_deferred("_run")

func _contains_approx(values: Array, value: float) -> bool:
 for v in values:
  if is_equal_approx(v, value):
   return true
 return false

func _run() -> void:
 var cast := Audience.new()
 root.add_child(cast)
 check(cast.members.size() == 27, "24 seated spectators and three judges")
 var unique_meshes := {}
 var chairs := {}
 var looks := {}
 var m0: Dictionary = cast.members[0]
 var hd0: Node3D = m0.head
 var pose0: Vector3 = hd0.rotation
 var head_left := 0
 var head_right := 0
 for m in cast.members:
  var p: Vector3 = m.node.position
  check(not chairs.has(p), "No duplicate seats")
  chairs[p] = true
  if m.judge:
   check(p in Audience.JUDGE_POS, "Judge grounded at an actual desk chair")
  else:
   check(_contains_approx(Audience.SEAT_X,absf(p.x)) and _contains_approx(Audience.SEAT_Y,p.y) and _contains_approx(Audience.SEAT_Z,p.z), "Patron grounded at an actual tier chair: %s" % p)
  looks[m.look] = true
  var body: MeshInstance3D
  for mesh_node in m.node.get_children():
   if mesh_node is MeshInstance3D:
    check(mesh_node.mesh.get_surface_count() == 1, "Single material surface per animated component")
    unique_meshes[mesh_node.mesh.get_instance_id()] = true
    if mesh_node.name.begins_with("SeatedBody"):
     body = mesh_node
  check(is_instance_valid(body), "Grounded wardrobe body exists")
  if is_instance_valid(body):
   var verts: PackedVector3Array = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
   var feet := 0
   var hips := 0
   for v in verts:
    if absf(v.y - 0.005) < .004 and v.z > .35: feet += 1
    if v.y > .443 and v.y < .485 and absf(v.x) < .23 and absf(v.z) < .105: hips += 1
   check(feet >= 4 and hips >= 5, "Vertices actually contact floor and seat after Blender mesh import")
  if p.x < -2.0: head_left += 1
  if p.x > 2.0: head_right += 1
 check(looks.size() == 9, "Six wardrobe silhouettes plus three distinct judges")
 check(unique_meshes.size() == 36, "27 people share just nine reusable four-piece models")
 check(head_left == 12 and head_right == 12, "Crowd evenly distributed on actual two-sided runway")
 cast.animate(1.0, .1, Vector3(0, 1.2, -8), false)
 check(hd0.rotation == pose0, "Backstage does not update the offscreen crowd")
 for j in range(24): cast.animate(1.0 + j * 0.03, .03, Vector3(0,1.3,-8), true)
 var down_runway := hd0.rotation.y
 for j in range(24): cast.animate(2.0 + j * 0.03, .03, Vector3(0,1.3,1), true)
 check(absf(hd0.rotation.y - down_runway) > .66, "Gaze tracks the moving contestant")
 for action in [&"applause",&"jeer",&"stain",&"verdict"]:
  cast.react(action,3.0)
  for j in range(15): cast.animate(3.0 + j * .035,.035,Vector3(0,1.3,-4),true)
  var responders := 0
  var judge_reactions := 0
  for m in cast.members:
   if m.judge and m.reaction == &"judge_" + action: judge_reactions += 1
   if not m.judge and m.reaction == action:
    responders += 1
    if action in [&"applause",&"jeer",&"stain"]:
     check(m.left.rotation.length() > .1 or m.right.rotation.length() > .1, "Reaction visibly moves the arms")
   check(m.node.position in chairs, "Reaction preserves seat/root contact")
  check(judge_reactions == 3, "All three judges respond to %s" % action)
  check(responders >= 5 and responders < 24, "Natural staggered audience response to %s" % action)
 print("FASHION_AUDIENCE_NATIVE: %d / %d checks" % [checks-failures,checks])
 quit(1 if failures else 0)
