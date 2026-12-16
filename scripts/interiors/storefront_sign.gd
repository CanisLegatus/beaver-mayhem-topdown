extends Node2D
## Only the nearby sign updates; distant stores do not own draw/process nodes.
var game
var board:Dictionary={}
var market_board:Dictionary={}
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
  if not board.is_empty() or not market_board.is_empty():board={};market_board={};queue_redraw()
  return
 var b:Dictionary=game.nearby_service()
 var city=game.level.model.civilians
 var next:Dictionary={}
 if not b.is_empty():
  var s:Dictionary=city.storefront(b.id,game.strategy.state)
  next={"point":city.door(b)-Vector2(0,43),"state":s.state,"label":s.label}
 var market:Dictionary={}
 if not city.market_post.is_empty() and game.player.position.distance_squared_to(city.market_post.point)<152.0*152.0:
  market=city.fair_status(game.strategy.state)
  market.point-=Vector2(0,62)
 if next==board and market==market_board:return
 board=next;market_board=market
 queue_redraw()

func _draw()->void:
 if not board.is_empty():draw_board(board)
 if not market_board.is_empty():draw_board(market_board)

func draw_board(sign:Dictionary)->void:
 var p:Vector2=sign.point
 var font:=ThemeDB.fallback_font
 var words:String=sign.label
 var w:=font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+20
 var rect:=Rect2(p-Vector2(w*.5,15),Vector2(w,27))
 var edge:=Color("#88b39a") if sign.state=="open" else tint
 draw_rect(rect,Color("#1a2526ee"))
 draw_rect(rect,edge,false,1.3)
 draw_string(font,rect.position+Vector2(10,19),words,HORIZONTAL_ALIGNMENT_LEFT,-1,15,edge)
