extends Node2D
# Campus-specific painted operations station. Draw commands are cached by Godot;
# the roof reveal only changes opacity. Collisions and interactions live in base.gd.
const INK := Color("172431")
const TEAL := Color("86e0e5")
const PAINT := Color("dcebec")
const WARNING := Color("efbd74")
const ROOF = preload("res://assets/district_sx_dispatch_roof.svg")

var base_data: Dictionary
var station_walls: Array
var roof := Node2D.new()
var roof_alpha := 1.0

func setup(base: Dictionary, origin: Vector2, walls: Array, _assets):
 base_data = base
 station_walls = walls
 assert(base_data.rect.position == origin)
 z_as_relative = false
 z_index = 5
 roof.name = "OperationsRoof"
 roof.z_as_relative = false
 roof.z_index = 3480
 add_child(roof)
 roof.draw.connect(_draw_roof)

func tick(dt: float, player_local: Vector2):
 # Reveal both on entering the footprint and approaching the working entrance;
 # approach from the north doesn't turn neighboring scenery into a cutaway.
 var reveal := Rect2(-8, -8, 196, 106).has_point(player_local) or Rect2(40, 85, 100, 54).has_point(player_local)
 var alpha := move_toward(roof_alpha, 0.0 if reveal else 1.0, dt * 4.4)
 if alpha != roof_alpha:
  roof_alpha = alpha
  roof.modulate.a = alpha
  roof.visible = alpha > .002

func _draw():
 _draw_apron()
 _draw_control_room()

func _draw_apron():
 var origin: Vector2 = base_data.rect.position
 var parking := Rect2(base_data.parking.position - origin, base_data.parking.size)
 var drive := Rect2(base_data.driveway.position - origin, base_data.driveway.size)
 # Keep the seam at the road and do not repaint the street itself.
 var mouth := Rect2(drive.position + Vector2(0, 48), drive.size - Vector2(0, 48))
 draw_rect(mouth.grow(2), Color("414d51"))
 draw_rect(mouth, Color("76848a"))
 for edge in [mouth.position.x + 7, mouth.end.x - 7]:
  draw_line(Vector2(edge, mouth.position.y + 2), Vector2(edge, mouth.end.y - 2), Color(.89, .93, .91, .55), 1.5)
 draw_rect(parking.grow(2), Color("485559"))
 draw_rect(parking, Color("879397"))
 draw_rect(parking.grow(-5), Color("aab5b4"), false, 1)
 # Shop-built concrete slabs, drainage, and wiring stay surface-painted.
 for x in range(42, int(parking.size.x), 48):
  draw_line(parking.position + Vector2(x, 5), parking.position + Vector2(x, parking.size.y - 5), Color(.32, .40, .43, .43), 1)
 for y in range(68, int(parking.size.y), 57):
  draw_line(parking.position + Vector2(5, y), parking.position + Vector2(parking.size.x - 5, y), Color(.29, .36, .40, .46), 1)
 var plaque := Rect2(parking.position + Vector2(10, 10), Vector2(156, 23))
 draw_rect(plaque, INK)
 draw_rect(Rect2(plaque.position, Vector2(3, 23)), TEAL)
 draw_string(ThemeDB.fallback_font, plaque.position + Vector2(10, 16), "FLIGHT OPERATIONS", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PAINT)
 for i in range(base_data.slots.size()):
  var p: Vector2 = base_data.slots[i] - origin
  var stall := Rect2(p - Vector2(37, 83), Vector2(74, 152))
  draw_rect(stall, Color(.08, .20, .26, .17))
  draw_rect(stall, Color(.88, .95, .95, .75), false, 1.4)
  draw_line(p + Vector2(-36, -65), p + Vector2(36, -65), WARNING, 2)
  var stripe := p + Vector2(-32, -76)
  for n in range(7):
   draw_line(stripe + Vector2(n * 10, 7), stripe + Vector2(n * 10 + 5, 0), Color(.96, .79, .53, .78), 1.3)
  for x in [-23, 23]:
   draw_line(p + Vector2(x, -49), p + Vector2(x, 47), Color(.77, .87, .87, .65), 1.4)
  draw_rect(Rect2(p + Vector2(-26, 52), Vector2(52, 16)), Color(.11, .26, .32, .8))
  draw_string(ThemeDB.fallback_font, p + Vector2(-24, 64), "BAY %02d" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, 48, 11, PAINT)
 var arrow := Vector2(mouth.get_center().x, mouth.position.y + 15)
 draw_line(arrow - Vector2(0, 7), arrow + Vector2(0, 7), PAINT, 2, true)
 draw_polyline(PackedVector2Array([arrow + Vector2(-6, 1), arrow + Vector2(0, 7), arrow + Vector2(6, 1)]), PAINT, 2, true)

func _draw_control_room():
 var slab := Rect2(0, 0, 180, 90)
 var threshold := Rect2(54, 80, 72, 31)
 draw_rect(slab.grow(2), Color(.08, .14, .16, .43))
 draw_rect(threshold, Color("67777e"))
 draw_rect(threshold.grow(-3), Color("88999e"))
 draw_line(Vector2(57, 103), Vector2(123, 103), PAINT, 1.5)
 for x in [57, 121]:
  draw_line(Vector2(x, 84), Vector2(x, 102), TEAL, 1.4)
 draw_rect(slab, Color("a1adb1"))
 for x in range(14, 172, 14):
  draw_line(Vector2(x, 8), Vector2(x, 82), Color(.32, .42, .47, .24), 1)
 for y in range(16, 82, 11):
  draw_line(Vector2(8, y), Vector2(172, y), Color(.29, .39, .44, .21), 1)
 # Keep decorations around existing walls, not in the collider-free access lane.
 for wall: Rect2 in station_walls:
  if wall.size.x < 40 and wall.size.y < 20:
   continue
  draw_rect(wall, INK)
  draw_rect(wall.grow(-1), Color("c2d0d1"))
  if wall.size.x > wall.size.y:
   draw_line(wall.position + Vector2(1, 2), Vector2(wall.end.x - 1, wall.position.y + 2), PAINT, 1)
  else:
   draw_line(wall.position + Vector2(2, 1), Vector2(wall.position.x + 2, wall.end.y - 1), PAINT, 1)
 for x in [14.0, 113.0]:
  var rack := Rect2(x, 10, 53, 14)
  draw_rect(rack, INK)
  draw_rect(rack.grow(-2), Color("2a4b59"))
  for divider in [17.0, 35.0]:
   draw_line(rack.position + Vector2(divider, 2), rack.position + Vector2(divider, 12), INK, 1)
  var point := rack.position + Vector2(3, 9)
  draw_polyline(PackedVector2Array([point, point + Vector2(7, -4), point + Vector2(11, 0), point + Vector2(18, -2), point + Vector2(25, 1), point + Vector2(30, -5), point + Vector2(34, 1), point + Vector2(45, -1)]), TEAL, .9, true)
 for x in [12.0, 149.0]:
  draw_rect(Rect2(x, 69, 19, 9), Color("65767f"))
  draw_rect(Rect2(x + 2, 71, 15, 5), Color("c2d0d1"))
 var desk := Rect2(73, 20, 34, 14)
 draw_rect(desk, INK)
 draw_rect(desk.grow(-1), Color("51616b"))
 draw_rect(Rect2(78, 20, 24, 9), Color("273d49"))
 draw_polyline(PackedVector2Array([Vector2(80, 26), Vector2(85, 23), Vector2(89, 26), Vector2(93, 22), Vector2(99, 24)]), TEAL, 1, true)
 draw_rect(Rect2(86, 30, 8, 2), PAINT)
 draw_line(Vector2(70, 47), Vector2(110, 47), Color("62747b"), 2)
 draw_line(Vector2(74, 48), Vector2(106, 48), PAINT, 1)
 # A floor marking, not an extra access target. Terminal remains at (90, 54).
 draw_arc(Vector2(90, 54), 9, 0, TAU, 22, Color(.14, .34, .39, .58), 1.4, true)

func _draw_roof():
 roof.draw_texture_rect(ROOF, Rect2(-16, -12, 212, 116), false)
 roof.draw_rect(Rect2(36, 54, 108, 13), INK)
 roof.draw_line(Vector2(36, 67), Vector2(144, 67), TEAL, 1)
 roof.draw_string(ThemeDB.fallback_font, Vector2(37, 64), "ORBITAL CONTROL", HORIZONTAL_ALIGNMENT_CENTER, 106, 10, PAINT)
