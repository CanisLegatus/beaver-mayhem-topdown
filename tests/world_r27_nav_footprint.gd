extends SceneTree
# Confirm exact half-open raster coverage across signs, chunk borders, tiny
# rectangles, aligned centers, clipping, and large real-world coordinates.
const Grid=preload("res://scripts/world/local_grid.gd")
func _initialize():
 var rng=RandomNumberGenerator.new()
 rng.seed=270120
 var checked=0
 for origin:Vector2i in [Vector2i.ZERO,Vector2i(-322,-119),Vector2i(9920,8900)]:
  var bounds=Rect2i(origin,Vector2i(24,16))
  var target=AStarGrid2D.new();target.region=bounds;target.update()
  for i in 320:
   var local=Vector2(rng.randf_range(-120,580),rng.randf_range(-120,420))
   if i%2==0:local=local.snapped(Vector2.ONE*20)+Vector2(28,28)
   var extent=Vector2(rng.randf_range(.001,220),rng.randf_range(.001,160))
   if i%3==0:extent=Vector2(4,24)
   if i%7==0:extent=Vector2.ZERO
   if i%11==0:extent=Vector2(-35.999,-10)
   var rect=Rect2(Vector2(origin)*Grid.STEP+local,extent)
   target.fill_solid_region(bounds,false);Grid.block_in(target,rect,bounds)
   for y in range(bounds.position.y,bounds.end.y):
    for x in range(bounds.position.x,bounds.end.x):
     var cell=Vector2i(x,y)
     var expected=rect.grow(18).has_point(Grid.center(cell))
     if target.is_point_solid(cell)!=expected:
      printerr("Mismatched occupancy ",cell," obstacle ",rect);quit(1);return
     checked+=1
 print("R27NAV parity: ",checked," cell queries agree with exact footprint.")
 quit()
