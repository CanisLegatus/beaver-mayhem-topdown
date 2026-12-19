extends RefCounted
## A run, not a stop, owns the vehicle. Distant buses have only a clock and
## shared curves. Each trip is a continuous return service over the road graph.
const Art=preload("res://scripts/transit/bus_vehicle.gd")
const Route=preload("res://scripts/transit/bus_surface.gd")
const DWELL:=8.0
const SPEED:=244.0
const EXPERIMENT_SPEED_FACTOR:=3.0
const EXPERIMENT_ACCEL:=305.0
const GUARD:=165.0 # bigger than the half-diagonal of the painted bus
const WARM:=850.0
const BERTH_GUIDE:=160.0
const HEADING_SAMPLE:=8.0
var routes:Array[Dictionary]=[]
var clock:=0.0
var game
var rider:Dictionary={}
var by_stop:Dictionary={}
# Static timetable, not a city-wide entity tick: query corridor bounds first.
# Distant services keep exact phase from absolute time when they next appear.
var _line_groups:Array[Dictionary]=[]
var _active_groups:={}
var _active_runs:Array[Dictionary]=[]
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
   var ramp:=0.0
   var cruise:=0.0
   if game.level.model.generation>=11:
    # Preserve physical acceleration; a short leg may never reach cruise.
    cruise=minf(SPEED/(1.0-Route.RAMP)*EXPERIMENT_SPEED_FACTOR,sqrt(length*EXPERIMENT_ACCEL))
    ramp=cruise/EXPERIMENT_ACCEL
    duration=length/cruise+ramp
   var h:Vector2=network.bus_parking_heading(a)
   var next_h:Vector2=network.bus_parking_heading(b)
   var guide_span:=minf(BERTH_GUIDE,length*.49)
   var departure_yaw:=_berth_guide(curve,length,h,guide_span,true)
   var arrival_yaw:=_berth_guide(curve,length,next_h,guide_span,false)
   phases.append({"start":start,"end":start+DWELL+duration,"stop":a,"next":b,"curve":curve,"length":length,"seconds":duration,"ramp_seconds":ramp,"cruise":cruise,"heading":h,"next_heading":next_h,
    "baked_bounds":_baked_bounds(curve),"guide_span":guide_span,"departure_yaw":departure_yaw,"arrival_yaw":arrival_yaw})
   start+=DWELL+duration
  if phases.is_empty():continue
  var count:=maxi(1,ceili(start/float(line.get("bus_headway",65.0))))
  var group_runs:Array[Dictionary]=[]
  var group_bounds:Rect2=phases.front().baked_bounds
  for phase:Dictionary in phases:group_bounds=group_bounds.merge(phase.baked_bounds)
  for i in count:
   var run:Dictionary={"id":"%s/%d"%[line.id,i],"label":line.name,"phases":phases,"total":start,"spread":fposmod(absi(str(line.id).hash())*.01+start*i/count,start),"node":null,"phase":{},"open":false,"phase_clock":0.0,"door":Vector2.INF}
   routes.append(run);group_runs.append(run)
   for stop_id in line.stop_ids:
    if not by_stop.has(stop_id):by_stop[stop_id]=[]
    by_stop[stop_id].append(run)
  if game.level.model.generation==12:
   _line_groups.append({"line":line.id,"runs":group_runs,"bounds":group_bounds.grow(96.)})
 builder.free()

static func _baked_bounds(curve:Curve2D)->Rect2:
 # sample_baked uses linear interpolation by default. Its centreline
 # stays inside the bounds of the baked vertices, with a small FP margin.
 var points:=curve.get_baked_points()
 var bounds:=Rect2(points[0],Vector2.ZERO)
 for point in points:bounds=bounds.expand(point)
 return bounds.grow(1.0)

static func _tangent(curve:Curve2D,length:float,at:float,fallback:Vector2)->Vector2:
 var a:=curve.sample_baked(maxf(0.,at-50.))
 var b:=curve.sample_baked(minf(length,at+50.))
 return fallback if a.distance_squared_to(b)<.00001 else a.direction_to(b)

static func _berth_guide(curve:Curve2D,length:float,berth_heading:Vector2,span:float,departure:bool)->PackedFloat32Array:
 # Unwrap the approach once, starting where the bus is fully aligned to
 # the road. lerp_angle on each frame could choose opposite turns for
 # -180° and +180° and instantly push a bus across BOTH lanes.
 var segments:=maxi(1,ceili(span/HEADING_SAMPLE))
 var samples:=PackedFloat32Array()
 samples.resize(segments+1)
 var berth_yaw:=berth_heading.angle()
 var raw:=_tangent(curve,length,span if departure else length-span,berth_heading)
 var yaw:=raw.angle()
 var relative:=angle_difference(berth_yaw,yaw)
 if absf(absf(relative)-PI)<.001:relative=PI+angle_difference(PI,relative)
 samples[segments]=relative
 for i in range(segments-1,-1,-1):
  var d:=span*float(i)/float(segments)
  raw=_tangent(curve,length,d if departure else length-d,raw)
  var next:=raw.angle()
  relative+=angle_difference(yaw,next)
  yaw=next
  samples[i]=relative
 return samples

static func _guide_yaw(samples:PackedFloat32Array,along:float,influence:float,berth:Vector2)->float:
 var t:=along*float(samples.size()-1)
 var a:=mini(samples.size()-1,floori(t))
 var b:=mini(samples.size()-1,a+1)
 return berth.angle()+lerpf(samples[a],samples[b],t-float(a))*influence

func _runs_near(area:Rect2)->Array[Dictionary]:
 if _line_groups.is_empty():return routes
 var dirty:=false
 for group in _line_groups:
  if area.intersects(group.bounds,true) or (not rider.is_empty() and String(rider.id).begins_with(String(group.line)+"/")):
   if not _active_groups.has(group.line):_active_groups[group.line]=group;dirty=true
  elif _active_groups.erase(group.line):
   # Also handles an instant world transition while a street vehicle exists.
   for r in group.runs:
    if is_instance_valid(r.node):r.node.queue_free();r.node=null
   dirty=true
 if dirty:
  _active_runs.clear()
  for group in _line_groups:
   if _active_groups.has(group.line):_active_runs.append_array(group.runs)
 return _active_runs

func step(dt:float)->void:
 if not is_instance_valid(game.player) or not is_instance_valid(game.camera):return
 doors.clear()
 clock+=dt
 var center:Vector2=game.camera.get_screen_center_position()
 var half:Vector2=game.view_world_half()
 var screen:=Rect2(center-half,half*2).grow(GUARD)
 var active:=screen.grow(WARM)
 for run:Dictionary in _runs_near(active):
  var t:=fposmod(clock+run.spread,run.total)
  var phase:Dictionary=run.phase
  if phase.is_empty() or t<phase.start or t>=phase.end:
   for row in run.phases:
    if t<row.end:phase=row;break
   run.phase=phase
  var here:=t-float(phase.start)
  run.phase_clock=here
  run.open=here>=.55 and here<DWELL-.55
  var boarded:=is_same(run,rider)
  # The existing exact cull also tests the unshifted centreline. Skip
  # sampling only when every point on this entire phase is outside it.
  if not boarded and not active.intersects(phase.baked_bounds,true):
   if is_instance_valid(run.node):run.node.queue_free();run.node=null
   continue
  var curve:Curve2D=phase.curve
  var distance:float=distance_at(phase,here-DWELL)
  var point:=curve.sample_baked(distance)
  if not boarded and not active.has_point(point):
   if is_instance_valid(run.node):run.node.queue_free();run.node=null
   continue
  var course:=_tangent(curve,phase.length,distance,phase.heading)
  var angle:=course.angle()
  var lane_side:=Art.right(course)
  var berth:=0.
  var span:float=phase.guide_span
  var until_stop:float=phase.length-distance
  # Interpolate the lane centre separately from body yaw. A vehicle
  # rotating toward its berth cannot move its whole centre in a circle.
  # The blend stays between the existing road lane and the existing berth.
  if distance<span:
   var approach:=clampf(distance/span,0.,1.)
   var w:=smoothstep(0.,1.,approach)
   angle=_guide_yaw(phase.departure_yaw,approach,w,phase.heading)
   lane_side=Art.right(phase.heading).lerp(lane_side,w)
   berth=_curb_offset(phase.stop,phase.heading)*(1.-w)
  elif until_stop<span:
   var approach:=clampf(until_stop/span,0.,1.)
   var w:=smoothstep(0.,1.,approach)
   angle=_guide_yaw(phase.arrival_yaw,approach,w,phase.next_heading)
   lane_side=Art.right(phase.next_heading).lerp(lane_side,w)
   berth=_curb_offset(phase.next,phase.next_heading)*(1.-w)
  var heading:=Vector2.from_angle(angle)
  point+=lane_side*(Art.LANE_OFFSET+berth)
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

static func distance_at(phase:Dictionary,elapsed:float)->float:
 var t:=clampf(elapsed,0.,phase.seconds)
 var ramp:float=phase.get("ramp_seconds",0.)
 if ramp<=0.:return phase.length*Route._distance_ratio(t/phase.seconds)
 if t<ramp:return 0.5*EXPERIMENT_ACCEL*t*t
 var remaining:float=phase.seconds-t
 if remaining<ramp:return phase.length-0.5*EXPERIMENT_ACCEL*remaining*remaining
 return phase.cruise*(t-0.5*ramp)

static func speed_at(phase:Dictionary,elapsed:float)->float:
 var t:=clampf(elapsed,0.,phase.seconds)
 var ramp:float=phase.get("ramp_seconds",0.)
 if ramp>0.:return minf(phase.cruise,EXPERIMENT_ACCEL*minf(t,phase.seconds-t))
 var fraction:float=t/phase.seconds
 return phase.length/phase.seconds/(1.-Route.RAMP)*minf(clampf(fraction/Route.RAMP,0.,1.),clampf((1.-fraction)/Route.RAMP,0.,1.))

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
