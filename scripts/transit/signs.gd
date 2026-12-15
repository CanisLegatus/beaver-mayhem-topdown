extends Node2D
# A few static entrances close to the camera. Stops are authoritative data
# from the transit graph; these signs don't spawn traffic or colliders.
const BUS=Color("#efc777")
const BusVehicle=preload("res://scripts/transit/bus_vehicle.gd")
const METRO=Color("#77dbe9")
var game
var near:Array[Dictionary]=[]
var last:=Vector2(INF,INF)
var waiting_bus:Sprite2D
var parked_at:=""

func setup(owner)->void:
 game=owner
 z_index=4
 add_to_group("surface_transit_signs")
 waiting_bus=BusVehicle.make()
 waiting_bus.z_as_relative=false;waiting_bus.hide()
 add_child(waiting_bus)

func _process(_delta:float)->void:
 if not is_instance_valid(game.player) or not game.simulating():return
 refresh_at(game.player.position,game.mode=="playing")

func refresh_at(p:Vector2,show_waiting:bool)->void:
 if last.distance_squared_to(p)>=115.0*115.0:
  last=p
  near.clear()
  for stop:Dictionary in game.transit_network.stops:
   if p.distance_squared_to(Vector2(stop.position))<1600.0*1600.0:near.append(stop)
  queue_redraw()
 if not is_instance_valid(waiting_bus):return
 var stop:Dictionary=game.transit_network.near_stop(p,260.0,"bus") if show_waiting else {}
 var key:=str(stop.get("id",""))
 if key==parked_at:return
 parked_at=key
 waiting_bus.visible=not key.is_empty()
 if key.is_empty():return
 var heading:=_bus_heading(stop)
 waiting_bus.rotation=heading.angle()
 waiting_bus.position=Vector2(stop.road_position)+BusVehicle.right(heading)*BusVehicle.LANE_OFFSET

func _bus_heading(stop:Dictionary)->Vector2:
 var fallback:=BusVehicle.right(Vector2(stop.position).direction_to(Vector2(stop.road_position)))
 if fallback.is_zero_approx():fallback=Vector2.RIGHT
 var network=game.transit_network
 if network.has_method("bus_parking_heading"):
  var road_heading:Vector2=network.bus_parking_heading(stop)
  if not road_heading.is_zero_approx():return road_heading
 return fallback

func _draw()->void:
 for stop:Dictionary in near:
  var p:Vector2=stop.position
  if stop.mode=="metro":
   # Small street pavilion, with a glazed roof over a recessed entrance
   # and an illuminated approach, rather than a marker painted on the street.
   draw_rect(Rect2(p-Vector2(42,35),Vector2(84,58)),Color("#181e20"))
   draw_rect(Rect2(p-Vector2(39,39),Vector2(78,55)),Color("#58615b"))
   draw_rect(Rect2(p-Vector2(37,37),Vector2(74,38)),Color("#253b3e"))
   for i in 4:
    var x:=p.x-34.0+float(i)*17.5
    draw_rect(Rect2(x,p.y-33,15,29),Color("#446971"))
    draw_line(Vector2(x,p.y-15),Vector2(x+13,p.y-28),Color("#62848a"),1)
   draw_rect(Rect2(p-Vector2(39,4),Vector2(78,9)),Color("#b2bcac"))
   draw_rect(Rect2(p-Vector2(19,2),Vector2(38,23)),Color("#111c23"))
   for i in 5:
    var y:=p.y+5+float(i)*3.2
    draw_line(Vector2(p.x-16,y),Vector2(p.x+16,y),Color("#749093").darkened(float(i)*.08),2)
   draw_line(p+Vector2(-20,25),p+Vector2(20,25),METRO,2)
   _flag(p+Vector2(32,13),"М",METRO)
  else:
   _bus_stop(stop)

func _bus_stop(stop:Dictionary)->void:
 var p:Vector2=stop.position
 var road:Vector2=stop.road_position
 var heading:=_bus_heading(stop)
 var curb:=BusVehicle.right(heading)
 # Platform art only, contained around the existing safe stop center. No
 # colliders, live vehicles, or new routes are created by the visual layer.
 draw_set_transform(p- curb*12.0,heading.angle())
 draw_rect(Rect2(-47,-21,94,48),Color("#252c2b"))
 draw_rect(Rect2(-44,-19,88,43),Color("#71766a"))
 for i in 5:draw_line(Vector2(-36.0+18.0*i,-18),Vector2(-36.0+18.0*i,23),Color("#575c52"),1.0)
 draw_rect(Rect2(-36,2,73,25),Color("#182a2c"))
 draw_rect(Rect2(-34,3,69,20),Color("#647f79"))
 draw_rect(Rect2(-33,4,67,13),Color("#8da09a"))
 draw_line(Vector2(-30,19),Vector2(30,19),Color("#af916b"),5.0)
 draw_line(Vector2(-26,5),Vector2(-26,26),Color("#395052"),3.0)
 draw_line(Vector2(24,5),Vector2(24,26),Color("#395052"),3.0)
 draw_line(Vector2(-44,-18),Vector2(44,-18),BUS,2.4)
 draw_set_transform(road+curb*76.0,heading.angle())
 for i in 6:
  var x:=float(i)*34.0-102.0
  draw_line(Vector2(x,0),Vector2(x+19.0,0),Color(.89,.73,.47,.72),2.6)
 draw_set_transform(Vector2.ZERO)
 _flag(p+heading*42.0,"Б",BUS)

func _flag(p:Vector2,letter:String,tint:Color)->void:
 draw_line(p,p-Vector2(0,27),Color("#717c76"),3)
 draw_rect(Rect2(p-Vector2(11,41),Vector2(22,20)),Color("#27373b"))
 draw_rect(Rect2(p-Vector2(11,41),Vector2(22,20)),tint,false,2)
 draw_string(ThemeDB.fallback_font,p-Vector2(6,25),letter,HORIZONTAL_ALIGNMENT_CENTER,12,16,tint)
