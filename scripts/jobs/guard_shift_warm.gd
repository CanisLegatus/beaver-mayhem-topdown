extends ColorRect
## Render the actual already-mounted rig, meshes and material variants before
## accepting gameplay. No second SubViewport, no mock shift and no audio cues.
var table
var note:Label
var bar:ProgressBar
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
 color=Color("#101813")
 mouse_filter=Control.MOUSE_FILTER_STOP
 z_index=100
 note=Label.new()
 note.position=Vector2(184,197);note.size=Vector2(592,58)
 note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 note.add_theme_font_size_override("font_size",24)
 note.add_theme_color_override("font_color",Color("#efc27f"))
 add_child(note)
 bar=ProgressBar.new()
 bar.position=Vector2(230,273);bar.size=Vector2(500,24)
 bar.max_value=8;bar.show_percentage=false;add_child(bar)
 _status(0,"Подготовка ночной смены")
 _warm.call_deferred()

func _input(_event:InputEvent)->void:
 if is_visible_in_tree() and not restored:get_viewport().set_input_as_handled()

func _status(progress:int,caption:String)->void:
 bar.value=progress
 note.text=caption

func _show(node:Node3D)->void:
 if not is_instance_valid(node):return
 stamps.append([node,node.visible,node.transform])
 node.show()

func _undo_visuals()->void:
 for stamp in stamps:
  if is_instance_valid(stamp[0]):
   stamp[0].visible=stamp[1]
   stamp[0].transform=stamp[2]
 stamps.clear()

func _render_frame()->void:
 # post_draw, not just process_frame: actually submit the active camera pass.
 await get_tree().process_frame
 if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw

func _warm()->void:
 var saved:Transform3D=table.camera.transform
 var lens:float=table.camera.fov
 var update:int=table.viewport.render_target_update_mode
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 await _render_frame()
 _status(1,"Подготовка двора и патруля")
 table.camera.transform=table.window_transform;table.camera.fov=56.
 for node:Node3D in [table.yard.thief,table.yard.traffic,table.yard.road_spill,table.yard.headlamp_air,
  table.weather.drops,table.weather.wet,table.salt.model]:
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
 if is_instance_valid(table.raccoons):
  var r_index:=0
  for body:Node3D in table.raccoons.warm_bodies():
   _show(body);body.position=Vector3(-1.3+r_index*.8,.04,-7.2);r_index+=1
  if is_instance_valid(table.raccoons.van):
   _show(table.raccoons.van);table.raccoons.van.position=Vector3(5.,.04,-20.56)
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
 await _render_frame()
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
  for key:String in ["water","tea","coffee","food","ammo","phone"]:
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
 _status(8,"Готово")
 await _render_frame()
 table.viewport.render_target_update_mode=update
 restored=true
 table.remove_meta("guard_warming")
 table.process_mode=Node.PROCESS_MODE_INHERIT
 queue_free()
