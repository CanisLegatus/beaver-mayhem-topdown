extends Button

func _has_point(point:Vector2)->bool:
 return point.distance_squared_to(size*.5)<=pow(size.x*.5,2)
