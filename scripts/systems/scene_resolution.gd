extends Node
## A 3D viewport renders the physical rectangle where its texture appears.
## The surrounding controls remain in Godot's logical canvas coordinates.
const SETTINGS_META: StringName = &"beaver_graphics_settings"

var _surface:Control
var _target:SubViewport
var _settings
var _render_once:bool
var _refresh_queued:=false
var _native_msaa:int

static func texture_surface(parent:Control,target:SubViewport)->TextureRect:
 var image:=TextureRect.new()
 image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 image.mouse_filter=Control.MOUSE_FILTER_IGNORE
 image.texture=target.get_texture()
 parent.add_child(image)
 target.gui_disable_input=true
 target.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
 watch(image,target)
 return image

static func watch(surface:Control,target:SubViewport,render_once:=false,native_msaa:=-1)->void:
 var binding:=new()
 binding._surface=surface
 binding._target=target
 binding._render_once=render_once
 binding._native_msaa=native_msaa
 surface.add_child(binding)

func _ready()->void:
 _surface.item_rect_changed.connect(_queue_refresh)
 _surface.visibility_changed.connect(_queue_refresh)
 _surface.get_viewport().size_changed.connect(_queue_refresh)
 var window:=_surface.get_window()
 if _surface.get_viewport()!=window:window.size_changed.connect(_queue_refresh)
 window.dpi_changed.connect(_queue_refresh)
 _settings=_surface.get_viewport().get_meta(SETTINGS_META,null) if _surface.get_viewport().has_meta(SETTINGS_META) else null
 if _settings!=null:_settings.resolution_changed.connect(_queue_refresh)
 _refresh()
 _queue_refresh()

func _queue_refresh()->void:
 if _refresh_queued:return
 _refresh_queued=true
 _refresh.call_deferred()

static func pixel_extent(surface:Control)->Vector2i:
 var to_screen:=surface.get_viewport().get_screen_transform()*surface.get_global_transform_with_canvas()
 return Vector2i((surface.size*Vector2(to_screen.x.length(),to_screen.y.length())).round()).max(Vector2i.ONE)

func _refresh()->void:
 _refresh_queued=false
 if not is_instance_valid(_target) or not _surface.is_inside_tree() or _surface.size.x<1. or _surface.size.y<1.:return
 var physical:=pixel_extent(_surface)
 var target:=physical
 var native:bool=_settings==null or _settings.resolution=="native"
 if not native:
  # Use the window's short-edge scale for all partial views too.
  var screen:=_surface.get_window().size
  var scale:=float(_settings.render_size(screen).y)/maxi(1,screen.y)
  target=Vector2i((Vector2(physical)*scale).round()).max(Vector2i.ONE)
 var changed:=_target.size!=target
 if changed:_target.size=target
 if _native_msaa>=0:
  var aa:int=_native_msaa if native else Viewport.MSAA_DISABLED
  if _target.msaa_3d!=aa:
   _target.msaa_3d=aa
   changed=true
 if changed and _render_once and _target.render_target_update_mode!=SubViewport.UPDATE_ALWAYS:_target.render_target_update_mode=SubViewport.UPDATE_ONCE
