extends Control
## Surface service uses the same World2D, Camera2D, and streamed road chunks as walking.
## Only the ride and cosmetic traffic move physically; strategic time still advances.
signal arrived

const FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")
const BUS=preload("res://scripts/transit/bus_vehicle.gd")
const ENGINE=preload("res://assets/engine.wav")
const CREAM:=Color("#fff0c8")
const TAN:=Color("#e7bb67")
const EDGE_MARGIN:=190.0
const PLATFORM_WAIT:=1.6
const END_WAIT:=1.4
const STOP_DWELL:=1.8
const RAMP:=.12
const AVERAGE_CRUISE:=248.0
const UNITS_PER_METRE:=18.0

var game
var itinerary:Dictionary={}
var route:Curve2D
var vehicle:Sprite2D
var engine:AudioStreamPlayer
var progress:ProgressBar
var details:Label
var transit_name:Label
var odometer:Label
var elapsed:=0.0
var total:=1.0
var distance:=0.0
var phases:Array[Dictionary]=[]
var leg_index:=0
var finished:=false
var active:=false
var camera_position:=Vector2.ZERO
var camera_smoothing:=true
var player_visible:=true
var last_chunk:=Vector2i(-999,-999)
var last_clock:=-1
var last_phase:=-1
var last_speed:=-1
var route_mark:=0.0
var station_offsets:Dictionary={}

func setup(owner,journey:Dictionary)->void:
 game=owner
 itinerary=journey
 route=_make_curve(journey.get("points",PackedVector2Array()),journey.get("stops",[]),journey.get("stop_point_indexes",[]))
 distance=route.get_baked_length()
 _make_schedule(journey)

func _make_curve(points:PackedVector2Array,stops:Array=[],stop_point_indexes:Array=[])->Curve2D:
 var curve:=Curve2D.new()
 curve.bake_interval=6.0
 if points.is_empty():return curve
 curve.add_point(points[0])
 # A road position can occur twice when a whole route doubles back. Consume
 # the scheduled stops in travel order while building the path and save arc
 # length at that occurrence, not the global closest projection afterwards.
 station_offsets.clear()
 var first_id:String=itinerary.get("from",{}).get("id","")
 var last_id:String=itinerary.get("to",{}).get("id","")
 var pending:Array[Dictionary]=[]
 for stop in stops:
  if stop is Dictionary and stop.get("id","") not in [first_id,last_id]:pending.append(stop)
 var authoritative:=stop_point_indexes.size()==pending.size()+2
 var next_stop:=0
 for i in range(1,points.size()-1):
  var at:=points[i]
  var stop_at:=false
  if next_stop<pending.size():
   stop_at=i==int(stop_point_indexes[next_stop+1]) if authoritative else at.is_equal_approx(Vector2(pending[next_stop].get("road_position",Vector2.INF)))
  if stop_at:
   curve.add_point(at)
   station_offsets[pending[next_stop].id]=curve.get_baked_length()
   next_stop+=1
   continue
  var before:=points[i-1]
  var after:=points[i+1]
  var heading:=before.direction_to(at)
  var next:=at.direction_to(after)
  if heading.dot(next)>.993:
   curve.add_point(at)
   continue
  # The authored graph already bends the roads. Only round joins locally,
  # well within the pavement, without creating graph-skipping shortcuts.
  var trim:=minf(21.0,minf(at.distance_to(before),at.distance_to(after))*.27)
  if trim<1.0 or heading.dot(next)<-.88:
   curve.add_point(at)
   continue
  curve.add_point(at-heading*trim,Vector2.ZERO,heading*trim*.58)
  curve.add_point(at+next*trim,-next*trim*.58,Vector2.ZERO)
 if points.size()>1:curve.add_point(points[-1])
 return curve

func _make_schedule(journey:Dictionary)->void:
 var times:Array[float]=[0.0]
 var names:Array[String]=[_name(journey.get("from",{}),"Посадка")]
 for stop in journey.get("stops",[]):
  if not stop is Dictionary or stop.get("id","")==journey.get("from",{}).get("id","") or stop.get("id","")==journey.get("to",{}).get("id",""):continue
  var offset:float=station_offsets.get(stop.get("id",""),-1.0)
  if offset>times[-1]+.01 and offset<distance-.01:
   times.append(offset)
   names.append(_name(stop,"Остановка"))
 times.append(distance)
 names.append(_name(journey.get("to",{}),"Прибытие"))
 var duration:=maxf(5.0,distance/AVERAGE_CRUISE)
 var t:=PLATFORM_WAIT
 for i in range(times.size()-1):
  var weight:float=(times[i+1]-times[i])/maxf(1.0,distance)
  var end:=t+maxf(1.5,duration*weight)
  phases.append({"start":t,"end":end,"from":times[i],"to":times[i+1],"name":names[i+1]})
  t=end+STOP_DWELL
 total=t-STOP_DWELL+END_WAIT

func _name(row:Dictionary,fallback:String)->String:
 return str(row.get("name",fallback))

func _ready()->void:
 process_mode=Node.PROCESS_MODE_PAUSABLE
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 var parent_panel:=get_parent()
 if parent_panel.get_child_count()>0 and parent_panel.get_child(0) is ColorRect:parent_panel.get_child(0).hide()
 _hud()
 if not is_instance_valid(game) or not is_instance_valid(game.world) or distance<1.0:
  set_process(false)
  arrived.emit.call_deferred()
  return
 player_visible=game.player.visible
 camera_position=game.camera.position
 camera_smoothing=game.camera.position_smoothing_enabled
 game.player.hide()
 game.camera.position_smoothing_enabled=false
 game.display.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 game.world.show()
 game.display.picture.show()
 vehicle=BUS.make()
 game.world.add_child(vehicle)
 engine=AudioStreamPlayer.new()
 var loop:=ENGINE.duplicate() as AudioStreamWAV
 loop.loop_mode=AudioStreamWAV.LOOP_FORWARD
 loop.loop_begin=0;loop.loop_end=int(loop.get_length()*loop.mix_rate)
 engine.stream=loop;engine.bus="Ambience";engine.volume_db=-28.0
 add_child(engine)
 active=true
 _step(0.0)

func stop_surface()->void:
 if not active:return
 active=false
 if is_instance_valid(engine):engine.stop()
 if is_instance_valid(vehicle):vehicle.hide();vehicle.queue_free()
 if not is_instance_valid(game):return
 if is_instance_valid(game.player):game.player.visible=player_visible
 if is_instance_valid(game.camera):
  game.camera.position=camera_position
  game.camera.position_smoothing_enabled=camera_smoothing
  game.camera.reset_smoothing();game.camera.force_update_scroll()
 # An aborted booking returns to the departure. A completed ride streams its
 # destination in Game’s existing safe exit path, not the departure a second time.
 if not finished and is_instance_valid(game.level) and is_instance_valid(game.player):
  game.level.stream_at(game.player.position,true)
  _cull(game.player.position)

func _exit_tree()->void:
 stop_surface()

static func _distance_ratio(t:float)->float:
 # Trapezoidal velocity: normal pull-away, a steady cruise, and a real brake.
 var area:=1.0-RAMP
 if t<RAMP:return .5*t*t/(RAMP*area)
 if t>1.0-RAMP:return 1.0-.5*(1.0-t)*(1.0-t)/(RAMP*area)
 return (t-.5*RAMP)/area

func _progress_step()->float:
 while leg_index<phases.size()-1 and elapsed>=float(phases[leg_index+1].start):leg_index+=1
 var phase:=phases[leg_index]
 var frac:=clampf((elapsed-float(phase.start))/(float(phase.end)-float(phase.start)),0.,1.)
 var throttle:=minf(clampf(frac/RAMP,0.,1.),clampf((1.0-frac)/RAMP,0.,1.))
 if not game.sound.muted:
  engine.pitch_scale=.64+.45*throttle
  engine.volume_db=-29.0+throttle*11.0
  if not engine.playing:engine.play()
 elif engine.playing:engine.stop()
 return lerpf(float(phase.from),float(phase.to),_distance_ratio(frac))

func _step(dt:float)->void:
 var length_:=_progress_step()
 var point:=route.sample_baked(length_,true)
 var direction:=route.sample_baked(minf(distance,length_+60.0),true)-route.sample_baked(maxf(0.,length_-60.0),true)
 if direction.length_squared()>.01:
  direction=direction.normalized()
  var aim:=direction.angle()
  vehicle.rotation=aim if dt<=0 else lerp_angle(vehicle.rotation,aim,1.0-exp(-11.0*dt))
  point+=BUS.right(direction)*BUS.LANE_OFFSET
 var kilometers:=0 if dt<=.0 else roundi(maxf(0.0,length_-route_mark)/dt/UNITS_PER_METRE*3.6)
 route_mark=length_
 var hard_snap:bool=dt<=.0 or point.distance_to(vehicle.position)>game.view_world_half().x*.55
 vehicle.position=point
 # Do not lock the bus to the screen centre: keep the original overhead zoom
 # and let the rig lead the road. It glides around corners and settles on the stop.
 var focus:=point+direction*lerpf(38.0,116.0,clampf(kilometers/43.0,0.0,1.0))
 game.camera.global_position=focus if hard_snap else game.camera.global_position.lerp(focus,1.0-exp(-5.4*dt))
 game.camera.force_update_scroll()
 var cell:=Vector2i((point/800.0).floor())
 var changed:=cell!=last_chunk
 if changed:
  game.level.stream_at(point)
  last_chunk=cell
 for signs in get_tree().get_nodes_in_group("surface_transit_signs"):
  if signs.get_parent()==game.world:signs.refresh_at(point,false)
 var busy:bool=not game.level.pending.is_empty() or not game.level.chunk_jobs.tasks.is_empty()
 if busy:game.level.pump_stream()
 _cull(game.camera.get_screen_center_position())
 progress.value=elapsed/total
 var second:=ceili(total-elapsed)
 if second!=last_clock or last_speed!=kilometers:
  last_speed=kilometers
  odometer.text="%d км/ч   ·   %d / %d м"%[kilometers,roundi(length_/UNITS_PER_METRE),roundi(distance/UNITS_PER_METRE)]
 if second!=last_clock or last_phase!=leg_index:
  last_clock=second;last_phase=leg_index
  var phase:=phases[leg_index]
  if elapsed<PLATFORM_WAIT:details.text="Посадка · отправляемся"
  elif elapsed>=float(phases[-1].end):details.text="Прибыли · выходим на остановке"
  elif elapsed>=float(phase.end):details.text="%s · остановка"%phase.name
  else:details.text="Следующая: %s   ·   %d с до прибытия"%[phase.name,second]

func _cull(center:Vector2)->void:
 var half:Vector2=game.view_world_half()+Vector2.ONE*EDGE_MARGIN
 var view:=Rect2(center-half,half*2.0)
 for chunk in game.level.loaded.values():
  chunk.visible=view.intersects(Rect2(Vector2(chunk.data.cell)*800.0,Vector2.ONE*800.0))

func _process(dt:float)->void:
 if not active or finished:return
 elapsed=minf(total,elapsed+dt)
 _step(dt)
 if elapsed>=total:
  finished=true
  engine.stop()
  arrived.emit()

func clear_controls()->void:
 pass

func _hud()->void:
 var p:=PanelContainer.new()
 p.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(p)
 p.set_anchors_preset(Control.PRESET_CENTER_TOP)
 p.offset_left=-310.;p.offset_right=310.;p.offset_top=19.;p.offset_bottom=106.
 var b:=StyleBoxFlat.new()
 b.bg_color=Color("#182329f2");b.border_color=Color("#b69561");b.set_border_width_all(1);b.set_corner_radius_all(10)
 b.content_margin_left=18.;b.content_margin_right=18.;b.content_margin_top=11.;b.content_margin_bottom=10.
 p.add_theme_stylebox_override("panel",b)
 var stack:=VBoxContainer.new()
 p.add_child(stack)
 transit_name=Label.new()
 var line:=str(itinerary.get("line",""))
 var origin:=_name(itinerary.get("from",{}),"Посадка").trim_prefix("Автобус · ")
 var target:=_name(itinerary.get("to",{}),"Прибытие").trim_prefix("Автобус · ")
 transit_name.text="%s   %s → %s"%["Автобус" if line.is_empty() else "Автобус "+line+" ·",origin,target]
 transit_name.add_theme_font_override("font",FONT)
 transit_name.add_theme_font_size_override("font_size",22)
 transit_name.add_theme_color_override("font_color",CREAM)
 transit_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 stack.add_child(transit_name)
 details=Label.new()
 details.add_theme_font_size_override("font_size",16)
 details.add_theme_color_override("font_color",Color("#decaae"))
 details.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 var caption:=HBoxContainer.new()
 stack.add_child(caption)
 details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 caption.add_child(details)
 odometer=Label.new()
 odometer.add_theme_font_size_override("font_size",15)
 odometer.add_theme_color_override("font_color",TAN)
 caption.add_child(odometer)
 progress=ProgressBar.new()
 progress.show_percentage=false;progress.max_value=1.0;progress.step=0.0
 progress.custom_minimum_size.y=4.0
 var fill:=StyleBoxFlat.new()
 fill.bg_color=TAN;fill.set_corner_radius_all(2)
 var track:=StyleBoxFlat.new()
 track.bg_color=Color("#493f33");track.set_corner_radius_all(2)
 progress.add_theme_stylebox_override("fill",fill)
 progress.add_theme_stylebox_override("background",track)
 stack.add_child(progress)
