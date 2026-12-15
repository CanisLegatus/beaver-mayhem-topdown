extends Node2D
## Only the nearby sign updates; distant stores do not own draw/process nodes.
var game
var board:Dictionary={}
var clock:=0.0
var tint:=Color("#e4c890")
func setup(owner)->void:
 game=owner
 z_index=3650 # Above the exterior roof layer (3500).

func _process(dt:float)->void:
 clock-=dt
 if clock>0.0:return
 clock=.22
 if not game.simulating() or not is_instance_valid(game.strategy):
  if not board.is_empty():board={};queue_redraw()
  return
 var b:Dictionary=game.nearby_service()
 var next:Dictionary={}
 if not b.is_empty():
  var city=game.level.model.civilians
  var s:Dictionary=city.storefront(b.id,game.strategy.state)
  next={"point":city.door(b)-Vector2(0,43),"state":s.state,"label":s.label}
 if next==board:return
 board=next
 queue_redraw()

func _draw()->void:
 if board.is_empty():return
 var p:Vector2=board.point
 var font:=ThemeDB.fallback_font
 var words:String=board.label
 var w:=font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+20
 var rect:=Rect2(p-Vector2(w*.5,15),Vector2(w,27))
 var edge:=Color("#88b39a") if board.state=="open" else tint
 draw_rect(rect,Color("#1a2526ee"))
 draw_rect(rect,edge,false,1.3)
 draw_string(font,rect.position+Vector2(10,19),words,HORIZONTAL_ALIGNMENT_LEFT,-1,15,edge)
