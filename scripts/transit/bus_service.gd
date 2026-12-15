extends RefCounted
## A run, not a stop, owns the vehicle. Distant buses have only a clock and
## shared curves. Each trip is a continuous return service over the road graph.
const Art=preload("res://scripts/transit/bus_vehicle.gd")
const Route=preload("res://scripts/transit/bus_surface.gd")
const DWELL:=8.0
const SPEED:=244.0
const GUARD:=165.0 # bigger than the half-diagonal of the painted bus
const WARM:=850.0
var routes:Array[Dictionary]=[]
var clock:=0.0
var game
var rider:Dictionary={}
var by_stop:Dictionary={}
var doors:Array[Dictionary]=[]
const BOARD_RADIUS:=96.0

func setup(owner)->void:
 game=owner
 clock=game.strategy.state.time
 var network=game.transit_network
 var builder:=Route.new()
 for line in network.lines:
  if line.mode!="bus":continue
  var ids:Array=line.stop_ids.duplicate()
  for i in range(ids.size()-2,0,-1):ids.append(ids[i])
  var phases:Array[Dictionary]=[]
  var start:=0.0
  for i in range(ids.size()):
   var a:Dictionary=network.stop(ids[i])
   var b:Dictionary=network.stop(ids[(i+1)%ids.size()])
   var trip:Dictionary=network.itinerary(a.id,b.id,line.id)
   if trip.is_empty():phases.clear();break
   var curve:=builder._make_curve(trip.points)
   var length:=curve.get_baked_length()
   if length<1:phases.clear();break
   var duration:=maxf(2.0,length/SPEED)
   var h:Vector2=network.bus_parking_heading(a)
   var next_h:Vector2=network.bus_parking_heading(b)
   phases.append({"start":start,"end":start+DWELL+duration,"stop":a,"next":b,"curve":curve,"length":length,"seconds":duration,"heading":h,"next_heading":next_h})
   start+=DWELL+duration
  if phases.is_empty():continue
  var count:=maxi(1,ceili(start/65.0))
  for i in count:
   var run:Dictionary={"id":"%s/%d"%[line.id,i],"label":line.name,"phases":phases,"total":start,"spread":fposmod(absi(str(line.id).hash())*.01+start*i/count,start),"node":null,"phase":{},"open":false,"phase_clock":0.0,"door":Vector2.INF}
   routes.append(run)
   for stop_id in line.stop_ids:
    if not by_stop.has(stop_id):by_stop[stop_id]=[]
    by_stop[stop_id].append(run)
 builder.free()

func step(dt:float)->void:
 if not is_instance_valid(game.player) or not is_instance_valid(game.camera):return
 doors.clear()
 clock+=dt
 var center:Vector2=game.camera.get_screen_center_position()
 var half:Vector2=game.view_world_half()
 var screen:=Rect2(center-half,half*2).grow(GUARD)
 var active:=screen.grow(WARM)
 for run:Dictionary in routes:
  var t:=fposmod(clock+run.spread,run.total)
  var phase:Dictionary=run.phase
  if phase.is_empty() or t<phase.start or t>=phase.end:
   for row in run.phases:
    if t<row.end:phase=row;break
   run.phase=phase
  var here:=t-float(phase.start)
  run.phase_clock=here
  run.open=here>=.55 and here<DWELL-.55
  var fraction:=clampf((here-DWELL)/phase.seconds,0.0,1.0)
  var curve:Curve2D=phase.curve
  var distance:float=phase.length*Route._distance_ratio(fraction)
  var point:=curve.sample_baked(distance)
  var boarded:=is_same(run,rider)
  if not boarded and not active.has_point(point):
   if is_instance_valid(run.node):run.node.queue_free();run.node=null
   continue
  var direction:=curve.sample_baked(maxf(0.,distance-50.)).direction_to(curve.sample_baked(minf(phase.length,distance+50.)))
  # Ease into the curb pose on both directions. The end of one leg and the
  # start of the next are exactly the same world pose, even at a terminus.
  var angle:=direction.angle()
  if distance<160:angle=lerp_angle(phase.heading.angle(),angle,smoothstep(0.,160.,distance))
  if phase.length-distance<160:angle=lerp_angle(phase.next_heading.angle(),angle,smoothstep(0.,160.,phase.length-distance))
  var heading:=Vector2.from_angle(angle)
  # For deep shelters pull into the outer edge of the lane. The berth is
  # shared on arrival and departure; only the last 160 units are affected.
  var berth:=0.
  if distance<160.:
   berth=_curb_offset(phase.stop,phase.heading)*(1.-smoothstep(0.,160.,distance))
  if phase.length-distance<160.:
   berth=_curb_offset(phase.next,phase.next_heading)*(1.-smoothstep(0.,160.,phase.length-distance))
  point+=Art.right(heading)*(Art.LANE_OFFSET+berth)
  if not is_instance_valid(run.node):
   if screen.has_point(point):continue
   run.node=Art.make()
   game.world.add_child(run.node)
  run.node.position=point;run.node.rotation=angle
  run.door=point+Art.right(heading)*34.0
  if run.open:doors.append(run)
  if not run.node.has_meta("doors_open") or run.node.get_meta("doors_open")!=run.open:
   run.node.set_meta("doors_open",run.open)
   run.node.queue_redraw()
   if not run.node.has_meta("doors_painted"):
    run.node.set_meta("doors_painted",true)
    run.node.draw.connect(_mark_door.bind(weakref(run.node)))

func _curb_offset(stop:Dictionary,heading:Vector2)->float:
 var edge:Vector2=stop.position-stop.road_position
 return clampf(edge.dot(Art.right(heading))-210.,0.,14.)

func _mark_door(ref:WeakRef)->void:
 var bus=ref.get_ref()
 if not is_instance_valid(bus) or not bus.get_meta("doors_open",false):return
 var scale:Vector2=bus.texture.get_size()
 bus.draw_rect(Rect2(scale*Vector2(-.07,.42),scale*Vector2(.14,.08)),Color("#ffd279"))
 bus.draw_line(Vector2(0,scale.y*.5),Vector2(0,scale.y*.68),Color("#ffe6a0"),5)

# Restrict the invitation to a single visit of a single physical vehicle.
# Recheck the same visit at touch-up; never fall through to a substitute.
func visit(run:Dictionary)->String:
 if run.is_empty():return ""
 return "%s:%s:%s:%d"%[run.id,run.phase.stop.id,run.phase.next.id,floori((clock+run.spread)/run.total)]

func at_stop(id:String="")->Dictionary:
 var result:Dictionary={}
 var best:=INF
 for run:Dictionary in doors:
  if not run.open or not is_instance_valid(run.node):continue
  if not id.is_empty() and run.phase.stop.id!=id:continue
  var dist:=Vector2(run.door).distance_squared_to(game.player.position)
  if dist>BOARD_RADIUS*BOARD_RADIUS or dist>=best:continue
  if not game.line_clear(game.player.position,run.door):continue
  best=dist;result=run
 return result

func door_stop()->Dictionary:
 var nearest:=at_stop()
 return {} if nearest.is_empty() else nearest.phase.stop

func destination(run:Dictionary,phase:Dictionary)->String:
 return "%s → %s"%[str(run.label).trim_prefix("Автобус "),str(phase.next.name).trim_prefix("Автобус · ")]

func estimate(id:String)->String:
 var eta:=INF
 var label:=""
 var best:=INF
 for run in by_stop.get(id,[]):
  if run.open and is_instance_valid(run.node) and run.phase.stop.id==id:
   var dist:=Vector2(run.door).distance_squared_to(game.player.position)
   if dist<best:
    best=dist;label=destination(run,run.phase)
  if is_finite(best):continue
  for row in run.phases:
   if row.stop.id!=id:continue
   var left:=fposmod(row.start+.55-clock-run.spread,run.total)
   if left<eta:
    eta=left;label=destination(run,row)
 if is_finite(best):return label+"\nПодойди к двери"
 return "%s\nПрибытие через %d с"%[label,ceili(eta)] if is_finite(eta) else "Нет рейса"

func landing(run:Dictionary)->Vector2:
 if not run.open or not is_instance_valid(run.node):return Vector2.INF
 # Unload on the pavement, not at a remote stop pin or behind a wall.
 var heading:=Vector2.from_angle(run.node.rotation)
 var side:=Art.right(heading)
 var door:Vector2=run.door
 var curb:Vector2=run.phase.stop.position
 var nearest:=Vector2.INF
 var best:=INF
 for outward:float in [48.,65.,79.,90.,35.]:
  for offset:float in [0.,18.,-18.,36.,-36.,52.,-52.]:
   var point:=door+side*outward+heading*offset
   var cost:=point.distance_squared_to(curb)+point.distance_squared_to(door)*.22
   if cost>=best or game.level.blocked(point,19.):continue
   if game.level.model.flooded(Rect2(point-Vector2.ONE*17.,Vector2.ONE*34.)):continue
   if not game.line_clear(door,point):continue
   best=cost;nearest=point
 return nearest
