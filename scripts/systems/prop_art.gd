extends RefCounted
# Presentation extents and anchors are independent from collision/navigation data.
# Canopies are overhead crowns anchored at their trunk centre, not side-view trees.
static func dimensions(type:String)->Vector2:
 if type.begins_with("tree"):return Vector2(140,140)
 match type:
  "fallen_tree":return Vector2(114,80)
  "roots":return Vector2(76,76)
  "undergrowth":return Vector2(86,86)
  "garden":return Vector2(104,104)
  "workbench":return Vector2(88,72)
  "sawmill_machine":return Vector2(92,92)
  "logs","timber":return Vector2(92,70)
  "tractor":return Vector2(82,104)
  "cart":return Vector2(78,96)
  "fence":return Vector2(104,48)
  "wheat","corn":return Vector2(110,110)
  "bush","flowers":return Vector2(78,78)
  "rock":return Vector2(72,66)
  "stump":return Vector2(66,66)
  "well":return Vector2(78,78)
  "hay":return Vector2(78,66)
 return Vector2(66,66)
