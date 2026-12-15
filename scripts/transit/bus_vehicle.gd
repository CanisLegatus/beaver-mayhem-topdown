extends RefCounted
## One scale and artwork for curbside and boarded world actors.
const TEXTURE=preload("res://assets/transit/city_bus.svg")
# 8.8 times the 30-unit player collision diameter and over four times
# the length of a local compact vehicle. The roof is wider than classic
# player's visible torso width (~61u), measured on the normally drawn sprite.
const SIZE:=Vector2(264.0,68.0)
const LANE_OFFSET:=38.0

static func make()->Sprite2D:
 var vehicle:=Sprite2D.new()
 vehicle.texture=TEXTURE
 vehicle.scale=SIZE/TEXTURE.get_size()
 vehicle.z_index=15
 return vehicle

static func right(heading:Vector2)->Vector2:
 return Vector2(-heading.y,heading.x)
