extends Node2D
# A few static entrances close to the camera. Stops are authoritative data
# from the transit graph; these signs don't spawn traffic or colliders.
const BUS=Color("#efc777")
const METRO=Color("#77dbe9")
var game
var near:Array[Dictionary]=[]
var last:=Vector2(INF,INF)

func setup(owner)->void:
 game=owner
 z_index=4

func _process(_delta:float)->void:
 if not is_instance_valid(game.player) or not game.simulating():return
 var p:Vector2=game.player.position
 if last.distance_squared_to(p)<115.0*115.0:return
 last=p
 near.clear()
 for stop:Dictionary in game.transit_network.stops:
  if p.distance_squared_to(Vector2(stop.position))<1600.0*1600.0:near.append(stop)
 queue_redraw()

func _draw()->void:
 for stop:Dictionary in near:
  var p:Vector2=stop.position
  if stop.mode=="metro":
   draw_rect(Rect2(p-Vector2(29,31),Vector2(58,54)),Color("#233e40"))
   draw_rect(Rect2(p-Vector2(25,27),Vector2(50,46)),Color("#0b181d"))
   draw_rect(Rect2(p-Vector2(29,31),Vector2(58,54)),METRO,false,2)
   for i in 6:
    var inset:=float(i)*1.5
    var y:=p.y-23+float(i)*6.0
    draw_line(Vector2(p.x-22+inset,y),Vector2(p.x+22-inset,y),Color("#557279").darkened(float(i)*.055),2)
   _flag(p+Vector2(24,-11),"М",METRO)
  else:
   draw_rect(Rect2(p-Vector2(25,24),Vector2(38,23)),Color("#2b3637"))
   draw_rect(Rect2(p-Vector2(25,24),Vector2(38,23)),Color("#657168"),false,1)
   draw_line(p-Vector2(19,12),p+Vector2(6,-12),Color("#d0c699"),3)
   _flag(p+Vector2(18,3),"Б",BUS)

func _flag(p:Vector2,letter:String,tint:Color)->void:
 draw_line(p,p-Vector2(0,27),Color("#717c76"),3)
 draw_rect(Rect2(p-Vector2(11,41),Vector2(22,20)),Color("#27373b"))
 draw_rect(Rect2(p-Vector2(11,41),Vector2(22,20)),tint,false,2)
 draw_string(ThemeDB.fallback_font,p-Vector2(6,25),letter,HORIZONTAL_ALIGNMENT_CENTER,12,16,tint)
