extends ColorRect
## Render the actual already-mounted rig, meshes and material variants before
## accepting gameplay. No second SubViewport, no mock shift and no audio cues.
var table
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Style=preload("res://scripts/systems/service_menu_style.gd")
const LoadingArt=preload("res://assets/jobs/guard/guard-loading-r30.webp")
const LoadingMotion=preload("res://scripts/jobs/guard_loading_art_r30.gdshader")
signal pass_completed(completed:int,total:int)
var art:TextureRect
var tag:Label
var heading:Label
var note:Label
var percent:Label
var bar:ProgressBar
var planned_passes:=0
var completed_passes:=0
var stamps:Array=[]
var restored:=false

func start(target:Control,exercise_without_graphics:=false)->void:
 table=target
 table.prepare_durak_panel()
 # Headless is used by old CI input tests; no GPU resources exist there.
 if DisplayServer.get_name()=="headless" and not exercise_without_graphics:
  # The queued node survives until the end of this frame. It must not swallow
  # the first real touch when no render warming is required.
  restored=true
  hide()
  queue_free()
  return
 name="GuardShiftLoading"
 process_mode=Node.PROCESS_MODE_ALWAYS
 table.process_mode=Node.PROCESS_MODE_DISABLED
 table.set_meta("guard_warming",true)
 size=table.size
 color=Color("#080707")
 mouse_filter=Control.MOUSE_FILTER_STOP
 z_index=100
 # Fit the supplied panoramic composition across the whole logical screen.
 # The footer extends beneath the art, without cropping characters/props.
 art=TextureRect.new()
 art.name="GuardLoadingArt"
 art.texture=LoadingArt
 art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 art.stretch_mode=TextureRect.STRETCH_SCALE
 art.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var motion:=ShaderMaterial.new()
 motion.shader=LoadingMotion
 art.material=motion
 add_child(art)
 tag=Style.label(self,"B E A V E R   M A Y H E M",Rect2(),18,Color("#f1a042"),true)
 tag.name="GameTitle"
 heading=Style.label(self,"НОЧНАЯ СМЕНА",Rect2(),40,Color("#ffe6b6"),true)
 heading.name="ShiftTitle"
 note=Style.label(self,"",Rect2(),18,Color("#f4e3bf"))
 note.name="LoadingPhase"
 note.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 percent=Style.label(self,"0%",Rect2(),23,Color("#fff0d1"),true)
 percent.name="CompletedPercent"
 percent.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 bar=ProgressBar.new()
 bar.name="CompletedPasses"
 bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var track:=StyleBoxFlat.new()
 track.bg_color=Color("#413936");track.set_corner_radius_all(4)
 var fill:=StyleBoxFlat.new()
 fill.bg_color=Color("#f6ac36");fill.set_corner_radius_all(4)
 bar.add_theme_stylebox_override("background",track)
 bar.add_theme_stylebox_override("fill",fill)
 bar.show_percentage=false
 planned_passes=_count_passes()
 bar.max_value=planned_passes
 add_child(bar)
 _layout_art()
 table.frame_plate.item_rect_changed.connect(_layout_art)
 _status(0,"Подготовка ночной смены")
 _warm.call_deferred()

func _layout_art()->void:
 # The guard's native picture can extend past its fixed HUD coordinates on
 # wide phones. Cover that true rectangle, not merely the 960x540 table;
 # never expose warmup camera moves along the edges of an expanded viewport.
 position=table.frame_plate.position
 size=table.frame_plate.size
 var art_width:=minf(size.x,size.y*float(LoadingArt.get_width())/float(LoadingArt.get_height()))
 art.size=Vector2(art_width,art_width*float(LoadingArt.get_height())/float(LoadingArt.get_width()))
 art.position=Vector2((size.x-art_width)*.5,0.)
 var inset:=size.x*.032
 var footer_y:=size.y-151.
 tag.position=Vector2(inset,footer_y);tag.size=Vector2(size.x-2.*inset,26.)
 heading.position=Vector2(inset,footer_y+25.);heading.size=Vector2(size.x*.45,57.)
 note.position=Vector2(size.x*.46,size.y-65.);note.size=Vector2(size.x*.41,34.)
 percent.position=Vector2(size.x*.88,size.y-65.);percent.size=Vector2(size.x*.088,34.)
 bar.position=Vector2(inset,size.y-24.);bar.size=Vector2(size.x-2.*inset,8.)

func _input(_event:InputEvent)->void:
 if is_visible_in_tree() and not restored:get_viewport().set_input_as_handled()

func _status(_phase:int,caption:String)->void:
 # Phase names indicate the actual work in flight, not a time estimate.
 note.text=caption

func _count_passes()->int:
 # Mirrors only conditional submissions in _warm and its helpers; every
 # completed _render_frame increments once, after actual frame_post_draw.
 var total:=9 # entry/yard/dog, 3 cards, kettle/coffee, restoration
 if table.night.has("payroll") and not table.state.get("dealt",true):total+=1
 if table.has_method("guard_warm_diagnostic_view"):
  total+=1
  var panel=table.get("diagnostic")
  if is_instance_valid(panel) and panel.has_method("_set_open_preview"):total+=1
 if is_instance_valid(table.supply) and is_instance_valid(table.supply.props):total+=11
 var walker=table.head_look.get("walk") if is_instance_valid(table.head_look) else null
 if is_instance_valid(walker):total+=9
 var grid=table.get("power_grid")
 var beam:=is_instance_valid(table.get("flashlight"))
 if grid!=null:
  total+=11 # all-powered bearings, 6 night bearings, refresh, restore
  if beam:total+=16 # 4 dry poses per grid state, at entry and midnight
 var weather=table.weather
 if is_instance_valid(weather) and is_instance_valid(weather.drops):
  total+=6
  if weather.plan.kind=="storm":total+=2
  if grid!=null:total+=1
  if beam:
   total+=10 # 4 wet poses per grid state, plus 2 wet-only tails
   if weather.plan.kind=="storm":total+=2 # 2 live flash combinations
 var group=table.raccoons
 if is_instance_valid(group) and not group.actors.is_empty():
  total+=1
  if is_instance_valid(group.team):
   total+=1
   if grid!=null:total+=1
 return total

func _show(node:Node3D)->void:
 if not is_instance_valid(node):return
 stamps.append([node,node.visible,node.transform])
 node.show()

func _undo_visuals()->void:
 for i in range(stamps.size()-1,-1,-1):
  var stamp:Array=stamps[i]
  if is_instance_valid(stamp[0]):
   stamp[0].visible=stamp[1]
   stamp[0].transform=stamp[2]
 stamps.clear()

func _render_frame()->void:
 # post_draw, not just process_frame: actually submit the active camera pass.
 await get_tree().process_frame
 if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
 completed_passes+=1
 bar.value=completed_passes
 percent.text="%d%%" % floori(100.*float(completed_passes)/float(planned_passes))
 pass_completed.emit(completed_passes,planned_passes)

func _warm()->void:
 var saved:Transform3D=table.camera.transform
 var lens:float=table.camera.fov
 var update:int=table.viewport.render_target_update_mode
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 await _render_frame()
 _status(1,"Подготовка двора и патруля")
 table.camera.transform=table.window_transform;table.camera.fov=56.
 for node:Node3D in [table.yard.thief,table.yard.traffic,table.yard.road_spill,table.yard.headlamp_air,
  table.salt.model]:
  _show(node)
 for beam:Node3D in table.yard.beams:_show(beam)
 if not table.yard.torn_bags.is_empty():_show(table.yard.torn_bags[0])
 table.yard.thief.position=Vector3(-.6,.02,-8.4)
 table.yard.traffic.position=Vector3(.0,.08,-20.56)
 if is_instance_valid(table.radio_cast):
  var i:=0
  for body:Node3D in table.radio_cast.warm_bodies():
   _show(body)
   body.position=Vector3(-1.9+.9*i,.02,-7.7)
   i+=1
 # Prime both real worker material/skin instances behind the loading HUD.
 var walker=table.head_look.get("walk") if is_instance_valid(table.head_look) else null
 if is_instance_valid(walker):
  var index:=0
  for row:Dictionary in walker.site.actors:
   _show(row.node)
   row.node.position=Vector3(-1.6+index*2.7,.04,-9.6)
   row.rig.stand(0.)
   index+=1
 table.salt.animator.advance(0.0)
 var thief_anim:AnimationPlayer=table.yard.cast.player
 if is_instance_valid(thief_anim) and thief_anim.has_animation(&"sneak_walk"):
  thief_anim.play(&"sneak_walk")
  thief_anim.advance(0.)
 await _render_frame()
 if is_instance_valid(thief_anim):thief_anim.stop()
 _undo_visuals()
 await _warm_practicals_and_weather()
 await _warm_incident_fx()
 _status(2,"Подготовка Жучки")
 table.camera.transform=table.dog_transform;table.camera.fov=71.
 var skeleton:Skeleton3D=table.cozy.dog.get("skeleton")
 if is_instance_valid(skeleton):skeleton.force_update_all_bone_transforms()
 await _render_frame()
 _status(3,"Подготовка карт")
 if table.night.has("payroll") and not table.state.get("dealt",true):
  table.camera.transform=table.table_transform;table.camera.fov=56.
  # Submit all genuine card faces without dealing them to the player. The
  # loading veil stays opaque and undo restores every node and the blank table.
  for id:int in table.card_nodes:
   var card:Node3D=table.card_nodes[id]
   _show(card)
   card.position=table.anchors[id%8]+Vector3(0.,.026+float(id/8)*.010,float(id/8)*.25)
  await _render_frame()
  _undo_visuals()
 table.camera.transform=table.durak_transform;table.camera.fov=63.
 _show(table.durak_tray)
 _show(table.tea.fill)
 table.durak_panel.show()
 # The physical attack/defend card labels used to be created on the first
 # actual move. Warm all 36 exact pooled faces, 12 at a time in real slots,
 # without modifying the rules, wallet, hidden hands or table_cards.
 for batch in range(3):
  for i in range(12):
   var card:MeshInstance3D=table.durak_tray.card_pool[batch*12+i]
   _show(card)
   card.position=table.durak_tray._slot(i/2,i%2==1)
  await _render_frame()
  # Keep the actual tray, liquid and UI warm across these passes.
  for i in range(12):
   var stamp:Array=stamps.pop_back()
   stamp[0].visible=stamp[1];stamp[0].transform=stamp[2]
 table.durak_panel.hide()
 _undo_visuals()
 _status(4,"Подготовка чайника")
 var kettle:Node3D=table.tea.kettle
 var eye:=kettle.position+Vector3(.32,.44,.49)
 table.camera.transform=Transform3D(Basis.looking_at(kettle.position-eye),eye)
 table.camera.fov=57.
 _show(table.tea.fill)
 _show(table.tea.stream)
 table.tea.stream.position=kettle.position+Vector3(.10,.12,0.)
 table.tea.stream.scale=Vector3(1.,.16,1.)
 var alphas:Array[float]=[]
 for i:int in table.tea.steam_nodes.size():
  _show(table.tea.steam_nodes[i])
  var material:ShaderMaterial=table.tea.steam_materials[i]
  alphas.append(float(material.get_shader_parameter("opacity")))
  material.set_shader_parameter("opacity",.16)
 await _render_frame()
 for i:int in alphas.size():table.tea.steam_materials[i].set_shader_parameter("opacity",alphas[i])
 _undo_visuals()
 var coffee:Node3D=table.tea.coffee
 var cup_at:Vector3=table.tea.cup.position
 table.camera.transform=coffee.camera_pose(cup_at)
 table.camera.fov=41.
 coffee.warm_preview(cup_at,true)
 coffee.light(true)
 await _render_frame()
 coffee.warm_preview(cup_at,false)
 coffee.light(false)
 if table.has_method("guard_warm_diagnostic_view"):
  _status(5,"Подготовка щитка")
  table.camera.transform=table.guard_warm_diagnostic_view()
  var panel:Node3D=table.get("diagnostic")
  if is_instance_valid(panel) and panel.has_method("_set_open_preview"):
   panel._set_open_preview(true)
   await _render_frame()
   panel._set_open_preview(false)
  await _render_frame()
 if is_instance_valid(table.supply) and is_instance_valid(table.supply.props):
  var p=table.supply.props
  _status(6,"Подготовка запасов")
  var old_water:float=p.water_amount
  p._set_water(2500.)
  for key:String in ["water","tea","coffee","food","ammo","battery","phone"]:
   table.camera.transform=p.camera_pose(key);table.camera.fov=p.camera_fov(key)
   if p.shelves.has(key):
    _show(p.shelves[key])
    for unit:Node3D in p.shelves[key].get_children():_show(unit)
   if key in ["tea","coffee"]:
    _show(p.cabinet_door);p.cabinet_door.rotation.y=-1.60
    _show(p.tea_lid);p.tea_lid.rotation.x=-1.02
    _show(p.coffee_lid);p.coffee_lid.rotation.x=-1.12
   elif key=="ammo":
    _show(p.drawer);p.drawer.position.z+=.404
   await _render_frame()
   _undo_visuals()
  p._set_water(old_water)
  # The refill stream is an ImmediateMesh, initially empty even though its
  # shader/material already exists. Submit the genuine stream, jug tilt
  # and food portion under the veil; never run the gameplay Tweens/foley.
  await _warm_supply_actions(p)
  _status(7,"Подготовка доставки")
  _show(p.car);p.car.position=p.CAR_STOP
  _show(p.courier);p.courier.position=p.PRESENT_MARK
  table.camera.transform=p.camera_pose("delivery_approach")
  table.camera.fov=p.camera_fov("delivery_approach")
  await _render_frame()
  var parent:Node=p.bag.get_parent()
  var bag_local:Transform3D=p.bag.transform
  p.bag.reparent(p,true)
  p.bag.position=p.PRESENT_BAG;p.bag.rotation=Vector3(0,PI,0)
  _show(p.bag_lid);p.bag_lid.rotation.x=-1.63
  _show(p.door);p.door.rotation.y=-1.63
  _show(p.bag_items)
  for unit:Node3D in p.bag_items.get_children():_show(unit)
  table.camera.transform=p.camera_pose("bag_right");table.camera.fov=p.camera_fov("bag_right")
  await _render_frame()
  _undo_visuals()
  p.bag.reparent(parent,false);p.bag.transform=bag_local
 if is_instance_valid(walker):
  # First free rotation from standing used to discover indoor meshes not
  # submitted by fixed desk/prop cameras. Submit actual walk sightlines,
  # without advancing shift time or changing the live player transform.
  var stand_eye:Vector3=walker.STAND+Vector3.UP*walker.EYE_HEIGHT
  for direction in [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]:
   table.camera.transform=Transform3D(Basis.looking_at(direction+Vector3.DOWN*.11,Vector3.UP),stand_eye)
   table.camera.fov=65.
   await _render_frame()
  # Outdoor side paths/materials submit once before live locomotion, without
  # moving the runtime body or consuming any shift time.
  _show(table.supply.props.rear_extensions)
  table.camera.transform=Transform3D(Basis.looking_at(Vector3(-.72,-.09,-.65),Vector3.UP),Vector3(2.42,1.56,-1.62))
  table.camera.fov=56.
  await _render_frame()
  # Compile the actual district materials in all four bearings before the
  # first street look. Do not initialize a second world or consume shift time.
  for direction in [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]:
   table.camera.transform=Transform3D(Basis.looking_at(direction+Vector3.UP*.10,Vector3.UP),Vector3(2.42,1.56,-8.2))
   await _render_frame()
  _undo_visuals()
 table.camera.transform=saved;table.camera.fov=lens
 _status(8,"Возвращаем исходное состояние")
 await _render_frame()
 if completed_passes!=planned_passes:push_error("Guard loading pass plan mismatch")
 table.viewport.render_target_update_mode=update
 restored=true
 table.remove_meta("guard_warming")
 table.process_mode=Node.PROCESS_MODE_INHERIT
 queue_free()

# Submit real all-powered indoor and outdoor light variants before the player
# ever operates a switch. Grid.state is a temporary view copy; the durable
# attention.grid dictionary, power hazard, timers and audio never change.
func _warm_practicals_and_weather()->void:
 var grid=table.get("power_grid")
 if grid==null:
  await _warm_weather()
  return
 var state:Dictionary=grid.state
 var old_power:bool=table.power_available
 var old_yard:bool=table.yard.power_available
 grid.state=state.duplicate(true)
 grid.state.mask=grid.ALL_MASK
 table.power_available=true
 table.yard.power_available=true
 table.yard.set_breakers(grid.ALL_MASK)
 table.yard._refresh_yard_lights()
 table._sync_breaker_bank(true)
 # Rear yard district ordinarily remains hidden behind the closed door.
 # Render its actual fixtures during the powered/precipitation bearings,
 # not just the unlit default exterior. Restore its normal portal state.
 var rear:Node3D=table.supply.props.rear_extensions if is_instance_valid(table.supply) and is_instance_valid(table.supply.props) else null
 var rear_visible:=rear.visible if is_instance_valid(rear) else false
 if is_instance_valid(rear):rear.show()
 _status(1,"Подготовка освещения")
 table.camera.transform=table.table_transform;table.camera.fov=65.
 await _render_frame()
 for eye:Vector3 in [Vector3(0.,1.56,-6.0),Vector3(-2.2,1.56,1.4)]:
  var direction:=Vector3(0.,-.24,-1.) if eye.z<0. else Vector3(.65,-.25,.75)
  table.camera.transform=Transform3D(Basis.looking_at(direction),eye)
  table.camera.fov=65.
  await _render_frame()
 if is_instance_valid(table.get("flashlight")):
  _status(1,"Подготовка фонаря")
  await _warm_flashlight_grid_views()
 await _warm_weather()
 await _warm_powered_night_walk()
 if is_instance_valid(rear):rear.visible=rear_visible
 grid.state=state
 table.power_available=old_power
 table.yard.power_available=old_yard
 table.yard.set_breakers(grid.mask())
 table.yard._refresh_yard_lights()
 table._sync_breaker_bank(true)
 await _render_frame()

# The previous all-on warm pass covered the desk and yards only at entry
# daylight. Warm the genuine sky/exposure and active local-light combinations
# seen on the first *nighttime* turns, while the existing veil owns input.
# The durable clock is always restored before a rendered frame is awaited.
func _warm_powered_night_walk()->void:
 var seconds:float=table.night.seconds
 var span:float=Watch.duration(table.night)
 var profile:int=int(table.night.get("clock_profile",0))
 table.night.seconds=Watch.active_seconds_at_minutes(360.,span,profile)
 table._refresh_environment()
 table.night.seconds=seconds
 var walker=table.head_look.get("walk") if is_instance_valid(table.head_look) else null
 var eye:=Vector3(-1.05,1.56,-2.74)
 if is_instance_valid(walker):eye=walker.STAND+Vector3.UP*walker.EYE_HEIGHT
 for direction:Vector3 in [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]:
  table.camera.transform=Transform3D(Basis.looking_at(direction+Vector3.DOWN*.11),eye)
  table.camera.fov=65.
  await _render_frame()
 # Both actual exits expose different combinations of indoor and outdoor
 # lighting in the same frustum. No hidden alternate scene is created.
 for pair:Array in [[Vector3(-2.,1.56,-5.15),Vector3(.32,-.07,1.)],[Vector3(-.2,1.56,.10),Vector3(.31,-.10,-1.)]]:
  table.camera.transform=Transform3D(Basis.looking_at(pair[1]),pair[0])
  table.camera.fov=65.
  await _render_frame()
 if is_instance_valid(table.get("flashlight")):
  _status(1,"Подготовка ночного фонаря")
  await _warm_flashlight_grid_views()
 # Recreate the real current exposure/sky before restoring grid state.
 table._refresh_environment()
 await _render_frame()

# The lamp is a real shadowed SpotLight3D mounted to the actual camera. The
# held asset is already resident but hidden. Use representative player poses
# in *both* grid states: the prior blackout-only samples missed the mixed
# practical + flashlight pass, and the rear exterior alone missed front-yard
# materials. This is render-only; never play a toggle cue or spend charge.
func _flashlight_poses()->Array[Transform3D]:
 var walker=table.head_look.get("walk") if is_instance_valid(table.head_look) else null
 var eye:=Vector3(-1.05,1.56,-2.74)
 if is_instance_valid(walker):eye=walker.STAND+Vector3.UP*walker.EYE_HEIGHT
 return [
  Transform3D(Basis.looking_at(Vector3(.30,-.12,-1.)),eye),
  table.table_transform,
  Transform3D(Basis.looking_at(Vector3(0.,-.24,-1.)),Vector3(0.,1.56,-6.0)),
  Transform3D(Basis.looking_at(Vector3(.65,-.25,.75)),Vector3(-2.2,1.56,1.4)),
 ]

func _warm_flashlight_views(poses:Array[Transform3D])->void:
 var flash:SpotLight3D=table.get("flashlight")
 var held:Node3D=table.get("flashlight_model")
 var shelf:Node3D=table.supply.props.flashlight_shelf
 var old_flash:=flash.visible
 var old_held:=held.visible if is_instance_valid(held) else false
 var old_shelf:=shelf.visible if is_instance_valid(shelf) else false
 # Match production's mutually exclusive hand/shelf visual transition.
 # No gameplay mode, input callback, audio or inventory changes.
 table._set_flashlight_visual(true)
 for pose:Transform3D in poses:
  table.camera.transform=pose
  table.camera.fov=56. if pose==table.table_transform else 65.
  await _render_frame()
 flash.visible=old_flash
 if is_instance_valid(held):held.visible=old_held
 if is_instance_valid(shelf):shelf.visible=old_shelf

func _warm_flashlight_grid_views()->void:
 var grid=table.get("power_grid")
 if grid==null:return
 var mask:int=grid.mask()
 for sample:int in [grid.ALL_MASK,0]:
  grid.state.mask=sample;table._sync_breaker_bank(true)
  await _warm_flashlight_views(_flashlight_poses())
 grid.state.mask=mask
 table._sync_breaker_bank(true)

func _warm_supply_actions(p)->void:
 var old_amount:float=p.water_amount
 var old_normal:Vector3=p.water_normal
 var old_water_mesh:Mesh=p.water_mesh.mesh
 _show(p.jug)
 p.jug.position=p.KETTLE_FILL+Vector3(-.347,.243,0)
 p.jug.rotation=Vector3(0.,0.,-1.77)
 p.water_normal=(p.jug.global_basis.inverse()*Vector3.UP).normalized()
 p._set_water(2500.)
 p._render_water()
 _show(p.water_mesh)
 _show(p.pour)
 p._stream()
 table.camera.transform=p.camera_pose("refill");table.camera.fov=p.camera_fov("refill")
 await _render_frame()
 _undo_visuals()
 p.water_amount=old_amount
 p.water_normal=old_normal
 p.water_mesh.mesh=old_water_mesh
 p.water_mesh.visible=old_amount>.01
 # The real stream's first-use geometry stays resident but hidden. Every
 # active refill still updates it using the actual jug and authoritative time.
 _show(p.feeding)
 _show(p.can_show)
 p.can_show.position=p.feeding.position+Vector3(0,.19,.01)
 p.can_show.rotation.z=1.20
 var lid:Node3D=p._node3d(p.can_show,"CanLid")
 _show(lid)
 if is_instance_valid(lid):lid.rotation.x=-1.65
 table.camera.transform=p.camera_pose("feed");table.camera.fov=p.camera_fov("feed")
 await _render_frame()
 _undo_visuals()

# These bearings put the actual front and rear wet hardstanding in the frustum
# while the veil is opaque. No forecast, clock, sound or event is advanced.
func _warm_weather()->void:
 var weather=table.weather
 var saved:Dictionary=weather.begin_render_warmup()
 if saved.is_empty():return
 _status(1,"Подготовка дождя и грозы")
 var sky=table.sky
 # Sample the deepest part of this shift's actual wet interval. A clear
 # forecast allocates no rain meshes and returns above. No live clock or
 # weather value survives the synchronous exposure projection.
 var old_seconds:float=table.night.seconds
 var old_rain:float=weather.rain
 var old_flash:float=weather.flash
 var midnight:=Watch.active_seconds_at_minutes(360.,Watch.duration(table.night),int(table.night.get("clock_profile",0)))
 table.night.seconds=clampf(midnight,float(weather.plan.start)+12.,float(weather.plan.end)-18.)
 weather.rain=.85
 weather.flash=.65 if weather.plan.kind=="storm" else 0.
 table._refresh_environment()
 table.night.seconds=old_seconds
 weather.rain=old_rain
 weather.flash=old_flash
 if is_instance_valid(sky):sky.refresh_clouds_now()
 for eye:Vector3 in [Vector3(0.,1.56,-6.0),Vector3(-2.2,1.56,1.4)]:
  var direction:=Vector3(0.,-.24,-1.) if eye.z<0. else Vector3(.65,-.25,.75)
  table.camera.transform=Transform3D(Basis.looking_at(direction),eye)
  table.camera.fov=65.
  await _render_frame()
 if weather.plan.kind=="storm":
  # Most of a storm has no flash. The additional powered pass must not
  # first expose the ordinary rain+shadowed light combination in gameplay.
  weather.lightning.hide();weather.lightning.light_energy=0.
  for mat:ShaderMaterial in [weather.rain_mat,weather.splash_mat,weather.wet_mat]:mat.set_shader_parameter("flash",0.)
  if is_instance_valid(sky):sky.gradient.set_shader_parameter("strike_flash",0.)
  await _render_frame()
 # The ordinary weather transition does not necessarily coincide with a
 # flash or a live electrical grid. Exercise those real shader/light variants
 # before entry too, using the same actual mounted scene and opaque veil.
 var grid=table.get("power_grid")
 var old_mask:int=grid.mask() if grid!=null else 0
 if grid!=null:
  grid.state.mask=0
  table._sync_breaker_bank(true)
 weather.lightning.hide()
 weather.lightning.light_energy=0.
 weather.rain_mat.set_shader_parameter("flash",0.)
 weather.splash_mat.set_shader_parameter("flash",0.)
 weather.wet_mat.set_shader_parameter("flash",0.)
 weather.wet_mat.set_shader_parameter("lamp_power",0.)
 if is_instance_valid(sky):sky.gradient.set_shader_parameter("strike_flash",0.)
 table.camera.transform=table.window_transform;table.camera.fov=65.
 await _render_frame()
 table.camera.transform=Transform3D(Basis.looking_at(Vector3(0.,-.24,-1.)),Vector3(0.,1.56,-6.0))
 await _render_frame()
 if weather.plan.kind=="storm":
  # First flash while the ordinary rain and blackout are already visible.
  weather.lightning.show();weather.lightning.light_energy=.65*1.10
  weather.rain_mat.set_shader_parameter("flash",.65)
  weather.splash_mat.set_shader_parameter("flash",.65)
  weather.wet_mat.set_shader_parameter("flash",.65)
  if is_instance_valid(sky):sky.gradient.set_shader_parameter("strike_flash",.65)
  await _render_frame()
 # Render the actual beam in ordinary rain for each representative
 # player pose, with the powered practicals both off and on. Storm flashes
 # add directional light independently of the mains.
 if is_instance_valid(table.get("flashlight")):
  weather.lightning.hide();weather.lightning.light_energy=0.
  for mat:ShaderMaterial in [weather.rain_mat,weather.splash_mat,weather.wet_mat]:mat.set_shader_parameter("flash",0.)
  if is_instance_valid(sky):sky.gradient.set_shader_parameter("strike_flash",0.)
  for sample:int in [0,old_mask]:
   if grid!=null:
    grid.state.mask=sample;table._sync_breaker_bank(true)
   weather.wet_mat.set_shader_parameter("lamp_power",1. if sample!=0 else 0.)
   await _warm_flashlight_views(_flashlight_poses())
  if weather.plan.kind=="storm":
   weather.lightning.show();weather.lightning.light_energy=.65*1.10
   for mat:ShaderMaterial in [weather.rain_mat,weather.splash_mat,weather.wet_mat]:mat.set_shader_parameter("flash",.65)
   if is_instance_valid(sky):sky.gradient.set_shader_parameter("strike_flash",.65)
   for sample:int in [0,old_mask]:
    if grid!=null:
     grid.state.mask=sample;table._sync_breaker_bank(true)
    weather.wet_mat.set_shader_parameter("lamp_power",1. if sample!=0 else 0.)
    var views:Array[Transform3D]=[_flashlight_poses()[2]]
    await _warm_flashlight_views(views)
  if grid!=null:
   grid.state.mask=0;table._sync_breaker_bank(true)
  weather.wet_mat.set_shader_parameter("lamp_power",0.)
 # Wet-only tail naturally occurs after the falling rain has stopped.
 weather.drops.hide();weather.splash.hide();weather.lightning.hide();weather.lightning.light_energy=0.
 weather.wet_mat.set_shader_parameter("rain_amount",0.)
 weather.wet_mat.set_shader_parameter("flash",0.)
 if is_instance_valid(sky):sky.gradient.set_shader_parameter("strike_flash",0.)
 table.camera.transform=Transform3D(Basis.looking_at(Vector3(.65,-.25,.75)),Vector3(-2.2,1.56,1.4))
 await _render_frame()
 if is_instance_valid(table.get("flashlight")):
  var tail_views:Array[Transform3D]=[_flashlight_poses()[3]]
  await _warm_flashlight_views(tail_views)
 if grid!=null:
  grid.state.mask=old_mask
  table._sync_breaker_bank(true)
  weather.wet_mat.set_shader_parameter("lamp_power",1.)
  await _render_frame()
 if is_instance_valid(table.get("flashlight")):
  var tail_views:Array[Transform3D]=[_flashlight_poses()[3]]
  await _warm_flashlight_views(tail_views)
 weather.end_render_warmup(saved)
 table._refresh_environment()
 if is_instance_valid(sky):sky.refresh_clouds_now()
 await _render_frame()

# Only visuals already allocated for the current shift can be submitted. Two
# compact passes avoid the former long line of mostly offscreen warm-up nodes.
func _warm_incident_fx()->void:
 var group=table.raccoons
 if not is_instance_valid(group) or group.actors.is_empty():return
 _status(1,"Подготовка животных и эффектов")
 table.camera.transform=Transform3D(Basis.looking_at(Vector3(0.,-.20,-1.)),Vector3(0.,1.56,-6.0))
 table.camera.fov=65.
 var indices:Array[int]=[0]
 if group.actors.size()>1:indices.append(1)
 if group.actors.size()>8:indices.append(8)
 for i in indices.size():
  var row:Dictionary=group.actors[indices[i]]
  _show(row.node);row.node.position=Vector3(-.8+.8*i,.04,-8.4)
  _show(row.helmet)
 if is_instance_valid(group.fight):
  var fx=group.fight
  _show(fx)
  var params:Array=[]
  for card:MeshInstance3D in [fx.puffs[0],fx.sparkles[0]]:
   _show(card)
   card.global_transform=Transform3D(table.camera.global_basis.scaled(Vector3.ONE*.45),Vector3(.1,.8,-7.7) if card==fx.puffs[0] else Vector3(.65,1.1,-7.7))
   var m:=card.material_override as ShaderMaterial
   params.append([m,m.get_shader_parameter("opacity")]);m.set_shader_parameter("opacity",.8)
  await _render_frame()
  for row:Array in params:row[0].set_shader_parameter("opacity",row[1])
 else:await _render_frame()
 _undo_visuals()
 var team=group.team
 if not is_instance_valid(team):return
 for i in mini(3,team.cast.size()):
  var body:Node3D=team.cast[i].body
  _show(body);body.position=Vector3(-1.3+1.3*i,.04,-9.6)
 if is_instance_valid(group.van):
  _show(group.van);group.van.position=Vector3(0.,.04,-13.6)
 var sprites:Array=[]
 for i in mini(2,team.effects.size()):
  var sprite:Sprite3D=team.effects[i].sprite
  _show(sprite)
  sprites.append([sprite,sprite.texture,sprite.modulate])
  sprite.texture=team.flash_texture if i==0 else team.smoke_texture
  sprite.modulate=Color.WHITE
  sprite.position=Vector3(-.55+1.1*i,1.,-8.6)
 var lamps:Array=[]
 for lamp:OmniLight3D in [team.flash_lamp,team.beacon_a,team.beacon_b]:
  if not is_instance_valid(lamp):continue
  _show(lamp);lamps.append([lamp,lamp.light_energy]);lamp.light_energy=.7
 team.flash_lamp.position=Vector3(0.,1.2,-8.6)
 await _render_frame()
 for row:Array in lamps:row[0].light_energy=row[1]
 for row:Array in sprites:row[0].texture=row[1];row[0].modulate=row[2]
 _undo_visuals()
 # The service billing collector and intruding animals move onto the room
 # light layer in gameplay. Submit that real material/light variant too.
 # No state-machine or movement/animation cue is fired to achieve it.
 var grid=table.get("power_grid")
 if grid==null:return
 var state:Dictionary=grid.state
 var old_power:bool=table.power_available
 var old_yard:bool=table.yard.power_available
 grid.state=state.duplicate(true);grid.state.mask=grid.ALL_MASK
 table.power_available=true;table.yard.power_available=true
 table._sync_breaker_bank(true)
 var layers:Array=[]
 for i in indices.size():
  var row:Dictionary=group.actors[indices[i]]
  _show(row.node);row.node.position=Vector3(-.75+.48*i,.04,-3.15)
  for visual:VisualInstance3D in row.cover:
   layers.append([visual,visual.layers])
   visual.layers=table.cozy.INTERIOR_LIGHT_LAYER
 if not team.cast.is_empty():
  var row:Dictionary=team.cast[0]
  _show(row.body);row.body.position=Vector3(.3,.04,-3.54)
  for visual:MeshInstance3D in row.skin.find_children("*","MeshInstance3D",true,false):
   layers.append([visual,visual.layers])
   visual.layers=table.cozy.INTERIOR_LIGHT_LAYER
 table.camera.transform=Transform3D(Basis.looking_at(Vector3(-.18,-.21,-1.)),Vector3(.3,1.56,-1.3))
 table.camera.fov=65.
 await _render_frame()
 for row:Array in layers:row[0].layers=row[1]
 _undo_visuals()
 grid.state=state
 table.power_available=old_power;table.yard.power_available=old_yard
 table._sync_breaker_bank(true)
