extends Node3D
## A small cast, not full player rigs: one shared four-component mesh set per look.
## Only three articulated pivots per seated character; rear rows animate less often.
const Cast = preload("res://assets/jobs/fashion/spectators-seated.glb")
const SEAT_X := [2.68, 4.10]
const SEAT_Y := [0.0, 0.235]
const SEAT_Z := [-2.18, -3.46, -4.74, -6.02, -7.30, -8.58]
const JUDGE_POS := [Vector3(-0.76, 0.24, -11.43), Vector3(0, 0.24, -11.43), Vector3(0.76, 0.24, -11.43)]
var members: Array[Dictionary] = []
var prototypes: Array[Node3D] = []
var reaction_serial := 0
var last_target := Vector3.ZERO
var update_budget := 0.0

func _ready() -> void:
 var cast := Cast.instantiate()
 # Duplicating nodes shares the imported mesh/material resources across all rows.
 for i in range(9):
  var entry := cast.find_child("Look_%02d" % i, true, false) as Node3D
  assert(entry != null, "Unknown fashion spectator look %s" % i)
  prototypes.append(entry)
 for side in [-1, 1]:
  for row in range(2):
   for j in range(SEAT_Z.size()):
    var look_index := (j + row * 2 + (3 if side > 0 else 0)) % 6
    _seat(look_index, Vector3(side * SEAT_X[row], SEAT_Y[row], SEAT_Z[j]),
      -PI * 0.5 if side > 0 else PI * 0.5, row, false)
 for i in range(JUDGE_POS.size()):
  _seat(i + 6, JUDGE_POS[i], 0.0, 0, true)
 prototypes.clear()
 cast.free()

func _seat(i: int, p: Vector3, yaw: float, row: int, is_judge: bool) -> void:
 var person := prototypes[i].duplicate(0) as Node3D
 person.name = ("Judge" if is_judge else "Spectator") + "%02d" % members.size()
 add_child(person)
 person.position = p
 person.rotation.y = yaw
 var head: Node3D
 var arms: Array[Node3D] = []
 for n in person.get_children():
  if n.name.begins_with("Head"):
   head = n as Node3D
  elif n.name.begins_with("Arm"):
   arms.append(n as Node3D)
  if n is MeshInstance3D and row == 1:
   n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 assert(head != null and arms.size() == 2, "Fashion spectator pivots missing")
 # Store anatomical left/right order rather than relying on glTF child order.
 if arms[0].position.x > arms[1].position.x:
  arms.reverse()
 members.append({
   "node": person, "head": head, "left": arms[0], "right": arms[1], "row": row,
   "judge": is_judge, "look": i, "phase": float(members.size()) * 1.573,
   "reaction": &"", "cue": -10.0, "heading": 0.0, "pitch": 0.0,
 })

func react(kind: StringName, t: float) -> void:
 reaction_serial += 1
 for i in range(members.size()):
  var m: Dictionary = members[i]
  var seed := (i * 13 + reaction_serial * 7) % 17
  if m.judge:
   m.reaction = &"judge_" + kind
   m.cue = t + float(seed % 5) * 0.045
  elif seed < (10 if kind == &"applause" else 7):
   # People who are already clapping finish their beat; don't reset at each correct step.
   if m.reaction == kind and t - float(m.cue) < 0.7:
    continue
   m.reaction = kind
   m.cue = t + float(seed % 7) * 0.035

func animate(t: float, dt: float, eye_target: Vector3, active: bool) -> void:
 if not active:
  return
 last_target = eye_target
 update_budget += dt
 var do_second := update_budget >= 1.0 / 24.0
 if do_second:
  update_budget = fmod(update_budget, 1.0 / 24.0)
 for m in members:
  if m.row == 1 and not do_second:
   continue
  var head: Node3D = m.head
  # Only the face pivots; torso, hips and feet stay seated.
  var d: Vector3 = m.node.global_basis.inverse() * (eye_target - head.global_position)
  var aim_yaw := clampf(atan2(d.x, d.z), -0.91, 0.91)
  var aim_pitch := clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -0.23, 0.16)
  var blend := 1.0 - exp(-7.0 * (maxf(dt, 1.0 / 24.0) if m.row == 1 else dt))
  m.heading = lerp_angle(m.heading, aim_yaw + 0.028 * sin(t * 0.87 + m.phase), blend)
  m.pitch = lerpf(m.pitch, aim_pitch + 0.016 * cos(t * 1.43 + m.phase), blend)
  var since: float = t - m.cue
  var pitch: float = m.pitch
  var tilt := 0.023 * sin(t * 0.61 + m.phase)
  var left := Vector3(0.016 * sin(t * 1.4 + m.phase), 0.0, 0.0)
  var right := Vector3(0.018 * sin(t * 1.3 + m.phase + 1.1), 0.0, 0.0)
  if since >= 0.0 and since < 1.6:
   var strength := smoothstep(0.0, 0.18, since) * (1.0 - smoothstep(0.94, 1.6, since))
   match m.reaction:
    &"applause":
     var reach := (0.72 + 0.18 * cos(since * TAU * 3.2)) * strength
     left += Vector3(-0.36 * strength, reach, 0.0)
     right += Vector3(-0.38 * strength, -reach, 0.0)
     pitch += 0.083 * sin(since * 7.0) * strength
    &"jeer":
     tilt += 0.105 * sin(since * 8.0) * strength
     pitch += -0.15 * strength
     if sin(m.phase) > 0.0:
      right += Vector3(-0.72 * strength, -0.31 * strength, 0.10 * strength)
     else:
      left += Vector3(-0.66 * strength, 0.34 * strength, -0.13 * strength)
    &"stain":
     tilt += 0.12 * sin(since * 11.0) * strength
     pitch -= 0.18 * strength
     left += Vector3(-0.44 * strength, 0.20 * strength, -0.18 * strength)
     right += Vector3(-0.54 * strength, -0.23 * strength, 0.18 * strength)
    &"judge_applause":
     pitch += 0.115 * sin(since * 8.0) * strength
    &"judge_jeer", &"judge_stain":
     tilt += 0.14 * strength
     pitch -= 0.077 * strength
    &"judge_verdict":
     pitch += (0.14 + 0.08 * sin(since * 7.5)) * strength
     right += Vector3(-0.32 * strength, -0.34 * strength, 0.0)
  head.rotation = Vector3(pitch, m.heading, tilt)
  m.left.rotation = left
  m.right.rotation = right
