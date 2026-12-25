extends Node
# One world and physics space stay alive through graphics changes and campaign restarts.
var viewport:SubViewport
var picture:TextureRect
var window:Window
var settings

func setup(root_window:Window,prefs):
 window=root_window
 settings=prefs
 get_viewport().set_meta(&"beaver_graphics_settings",settings)

 viewport=SubViewport.new()
 viewport.name="WorldViewport"
 viewport.world_2d=World2D.new()
 viewport.audio_listener_enable_2d=true
 viewport.disable_3d=true
 viewport.gui_disable_input=true
 viewport.size_2d_override_stretch=true
 add_child(viewport)

 picture=TextureRect.new()
 picture.name="WorldPicture"
 picture.texture=viewport.get_texture()
 picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
 picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 picture.stretch_mode=TextureRect.STRETCH_SCALE
 add_child(picture)
 resize()
 window.size_changed.connect(resize,CONNECT_DEFERRED)
 window.dpi_changed.connect(resize,CONNECT_DEFERRED)

func resize():
 var logical=window.get_visible_rect()
 var canvas_size=Vector2i(logical.size.round())
 # The root uses canvas_items + expand, so the window is the native surface.
 # ViewportTexture.get_size() on a Window also includes the stretch transform.
 var surface=window.size
 if surface.x<2 or surface.y<2:surface=canvas_size
 var target:Vector2i=settings.render_size(surface)
 if viewport.size!=target:viewport.size=target
 if viewport.size_2d_override!=canvas_size:viewport.size_2d_override=canvas_size
 if picture.position!=logical.position:picture.position=logical.position
 if picture.size!=logical.size:picture.size=logical.size
