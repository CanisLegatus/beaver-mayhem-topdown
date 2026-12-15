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
  if stop.mode=="metro":_metro_pavilion(stop)
  else:_bus_stop(stop)

static func metro_exterior_angle(stop:Dictionary)->float:
 var curb:=Vector2(stop.position).direction_to(Vector2(stop.road_position))
 # The front door faces the nearest main verge. Keep a cardinal building
 # alignment so the exterior matches the game's orthogonal lot architecture.
 var front:=Vector2(signf(curb.x),0.0) if absf(curb.x)>absf(curb.y) else Vector2(0.0,signf(curb.y))
 if front.is_zero_approx():front=Vector2.DOWN
 return front.angle()-PI*.5

func _metro_pavilion(stop:Dictionary)->void:
 var p:Vector2=stop.position
 var face:=metro_exterior_angle(stop)
 draw_set_transform(p,face)
 # Building outline, segmented stone apron, recessed stair opening and
 # proper roof planes. All drawing stays in the graph's reserved footprint.
 draw_rect(Rect2(-63,-48,131,92),Color(.06,.09,.09,.49))
 draw_rect(Rect2(-63,-54,126,94),Color("#343a38"))
 draw_rect(Rect2(-60,-51,120,88),Color("#8c9383"))
 for x in range(-48,60,16):
  draw_line(Vector2(x,6),Vector2(x,37),Color("#6b746b"),1.0)
 for y in [12.0,23.0,35.0]:
  draw_line(Vector2(-59,y),Vector2(59,y),Color("#616b60"),1.0)
 draw_rect(Rect2(-57,-49,114,52),Color("#253a3e"))
 draw_rect(Rect2(-54,-47,108,44),Color("#375963"))
 for i in 6:
  var left:=-52.0+i*17.4
  draw_rect(Rect2(left,-44,15.2,37),Color("#446c76").lightened(float(i%3)*.035))
  draw_colored_polygon(PackedVector2Array([Vector2(left+1,-43),Vector2(left+9,-43),Vector2(left+3,-8),Vector2(left+1,-8)]),Color(.56,.78,.79,.27))
  draw_line(Vector2(left+14.5,-43),Vector2(left+14.5,-8),Color("#2b454a"),1.35)
 draw_line(Vector2(-54,-46),Vector2(54,-46),Color("#a3bbaf"),2.0)
 draw_line(Vector2(-53,-6),Vector2(53,-6),Color("#77a8a5"),2.0)
 draw_rect(Rect2(-57,-2,114,9),Color("#27373a"))
 draw_line(Vector2(-52,4),Vector2(-28,4),METRO,1.8)
 draw_line(Vector2(28,4),Vector2(52,4),METRO,1.8)
 draw_rect(Rect2(-28,0,56,29),Color("#232d30"))
 draw_rect(Rect2(-24,1,48,25),Color("#121d24"))
 for i in 6:
  var y:=3.6+float(i)*3.65
  draw_line(Vector2(-21,y),Vector2(21,y),Color("#71807a").lightened(float(i)*.041),1.6)
 draw_rect(Rect2(-28,27,56,4),Color("#d2b988"))
 draw_line(Vector2(-26,5),Vector2(-26,27),Color("#bfbd9f"),2.5)
 draw_line(Vector2(26,5),Vector2(26,27),Color("#bfbd9f"),2.5)
 # Lamp pools stay on the apron, rather than dressing or narrowing a lane.
 for x in [-35.0,35.0]:
  draw_circle(Vector2(x,17),9.2,Color(.39,.73,.68,.19))
  draw_circle(Vector2(x,15),2.6,Color("#a7e4dc"))
 draw_set_transform(Vector2.ZERO)
 var marker:=p+Vector2(46,17).rotated(face)
 draw_circle(marker,10.0,Color("#15313a"))
 draw_arc(marker,10.0,0.0,TAU,24,METRO,1.5,true)
 draw_string(ThemeDB.fallback_font,marker+Vector2(-6,5),"М",HORIZONTAL_ALIGNMENT_CENTER,12,15,METRO)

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
