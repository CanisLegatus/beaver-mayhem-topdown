extends Control
## Thin translucent left-thumb visual; input stays on the viewport, so a
## distinct right thumb can turn the camera without stealing locomotion.
var axis:=Vector2.ZERO:
 set(value):
  if axis.is_equal_approx(value):return
  axis=value
  queue_redraw()
func _draw()->void:
 var center:=size*.5
 draw_circle(center,52.,Color(.07,.12,.10,.27))
 draw_arc(center,52.,0.,TAU,48,Color(.86,.88,.69,.36),1.6,true)
 draw_circle(center+axis*37.,17.,Color(.86,.9,.74,.34))
 draw_arc(center+axis*37.,17.,0.,TAU,32,Color(.95,.94,.81,.52),1.4,true)
