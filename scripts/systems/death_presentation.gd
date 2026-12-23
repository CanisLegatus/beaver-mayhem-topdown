extends CanvasLayer
## One continuous camera move, no flash/snap or extra full-scene render.
## Owns only the brief lock and visuals. The normal respawn resolves recovery.
const DURATION:=1.95
const ZOOM:=1.42
var game
var source_mode:=""
var source:="normal"
var room:Control
var elapsed:=0.0
var complete:=false
var body:=Vector2.ZERO
var camera_base_local:=Vector2.ZERO
var camera_base_offset:=Vector2.ZERO
var camera_base_zoom:=Vector2.ONE
var camera_base_smoothing:=true
var start_center:=Vector2.ZERO
var room_base_position:=Vector2.ZERO
var room_base_scale:=Vector2.ONE
var room_old_process:=Node.PROCESS_MODE_INHERIT
var world_old_process:=Node.PROCESS_MODE_INHERIT
var dark:ColorRect
var tint:ColorRect
var vignette:TextureRect
var visual_rotation:=0.0
var visual_modulate:=Color.WHITE

func start(owner,indoors:Control)->void:
 game=owner
 source_mode=game.mode
 source=str(game.get_meta("death_source","normal"))
 room=indoors
 layer=91
 process_mode=Node.PROCESS_MODE_ALWAYS
 world_old_process=game.world.process_mode
 game.world.process_mode=Node.PROCESS_MODE_DISABLED
 game.view.hud.hide()
 game.aim_indicator.hide()
 game.controls.reset()
 camera_base_local=game.camera.position
 camera_base_offset=game.camera.offset
 camera_base_zoom=game.camera.zoom
 camera_base_smoothing=game.camera.position_smoothing_enabled
 visual_rotation=game.player.visual.rotation
 visual_modulate=game.player.visual.modulate
 if is_instance_valid(room):
  room_base_position=room.position
  room_base_scale=room.scale
  room_old_process=room.process_mode
  room.process_mode=Node.PROCESS_MODE_DISABLED
  start_center=room.size*.5
  if room.has_method("avatar_on_screen"):body=room.avatar_on_screen()
  else:body=Vector2(room.frame_origin)+Vector2(room.avatar)*float(room.frame_scale)
  game.world.hide();game.display.picture.hide()
 else:
  start_center=game.camera.get_screen_center_position()
  body=game.player.global_position
  game.camera.position_smoothing_enabled=false
  game.camera.offset=Vector2.ZERO
  game.camera.global_position=start_center
  game.camera.force_update_scroll()
  game.view.panel.hide()
  game.world.show();game.display.picture.show()
 tint=ColorRect.new();add_child(tint)
 tint.mouse_filter=Control.MOUSE_FILTER_STOP
 tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 tint.color=Color(0.52,0.015,0.045,0.0)
 var gradient:=Gradient.new()
 gradient.offsets=PackedFloat32Array([0.0,.38,.76,1.0])
 gradient.colors=PackedColorArray([Color(0.28,0.0,0.02,0.0),Color(0.28,0.0,0.02,.08),Color(0.24,0.009,0.025,.65),Color(0.045,0.003,0.008,.98)])
 var texture:=GradientTexture2D.new()
 texture.width=160;texture.height=160
 texture.fill=GradientTexture2D.FILL_RADIAL
 texture.fill_from=Vector2(.5,.46)
 texture.fill_to=Vector2(1.0,.9)
 texture.gradient=gradient
 vignette=TextureRect.new();add_child(vignette)
 vignette.mouse_filter=Control.MOUSE_FILTER_IGNORE
 vignette.texture=texture
 vignette.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 vignette.modulate.a=0.0
 dark=ColorRect.new();add_child(dark)
 dark.mouse_filter=Control.MOUSE_FILTER_IGNORE
 dark.color=Color(.11,.009,.02,0.0)
 dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(dt:float)->void:
 if complete or not is_instance_valid(game):return
 elapsed=minf(DURATION,elapsed+dt)
 var ratio:=elapsed/DURATION
 var move:=smoothstep(0.0,.88,ratio)
 var pose:=smoothstep(0.0,.39,ratio)
 var zoom:=lerpf(1.0,ZOOM,move)
 var red:=smoothstep(0.0,.53,ratio)
 tint.color.a=.34*red
 vignette.modulate.a=.79*red
 # Close the frame once. Never pulse, alternate exposure or flash in/out.
 dark.color.a=.97*smoothstep(.78,1.0,ratio)
 if is_instance_valid(room):
  room.set_meta("death_pose",pose)
  room.scale=room_base_scale*zoom
  room.position=room_base_position+(start_center-start_center.lerp(body,move)*zoom)*room_base_scale
  room.queue_redraw()
  var paint_layer=room.get("layer")
  if is_instance_valid(paint_layer):paint_layer.queue_redraw()
 else:
  game.camera.zoom=camera_base_zoom*zoom
  var settle:=Vector2(-12.0,-16.0)*sin(PI*move)
  game.camera.global_position=start_center.lerp(body,move)+settle
  game.camera.force_update_scroll()
  if is_instance_valid(game.player.visual):
   game.player.visual.rotation=visual_rotation+1.23*pose
   game.player.visual.modulate=Color.WHITE.lerp(Color("#a78a81"),pose);game.player._sync_kit()
 if elapsed>=DURATION:
  complete=true
  game.finish_death_presentation(self)

func restore_scene()->void:
 if not is_instance_valid(game):return
 game.world.process_mode=world_old_process
 if is_instance_valid(room):
  room.remove_meta("death_pose")
  room.position=room_base_position
  room.scale=room_base_scale
  room.process_mode=room_old_process
 game.camera.position=camera_base_local
 game.camera.offset=camera_base_offset
 game.camera.zoom=camera_base_zoom
 game.camera.position_smoothing_enabled=camera_base_smoothing
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 if is_instance_valid(game.player.visual):
  game.player.visual.rotation=visual_rotation
  game.player.visual.modulate=visual_modulate;game.player._sync_kit()
