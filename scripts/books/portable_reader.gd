extends Control
## Global inventory entry for the same rich physical book used in guard rooms.
signal changed(page:int)
signal closed(page:int)
signal revealed
signal progress_changed(progress:Dictionary)
const BookModel=preload("res://scripts/cards/spatial/book_3d.gd")
const Catalog=preload("res://scripts/books/catalog.gd")
var book:Node3D
var viewport:SubViewport
var surface:SubViewportContainer
var camera:Camera3D
var progress:Dictionary={}
var item_id:=""
var manuscript:Array=[]
var title_text:=""
var _legacy_style:Dictionary={}
var mark:int=0
var page_index:int=0
var _reading=false
var _closing=false
var effects_muted:bool=false:
 set(value):
  effects_muted=value
  if is_instance_valid(book):book.effects_muted=value
var _pointer:int=-2
var _start:=Vector2.ZERO
var _last:=Vector2.ZERO
var _dragged=false
var _open_button:Button
var _put_button:Button
var _contents_button:Button
var _bookmark_button:Button
var _caption:Label
var _dock:HBoxContainer
func setup(id:String,title:String,pages:Array,start_page:int,reading:Dictionary,style:Dictionary={})->void:
 item_id=id;title_text=title;manuscript=pages;mark=start_page;page_index=mark;progress=reading.duplicate(true);_legacy_style=style.duplicate()
func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 process_mode=Node.PROCESS_MODE_ALWAYS
 mouse_filter=MOUSE_FILTER_STOP
 surface=SubViewportContainer.new();surface.stretch=true;surface.mouse_filter=MOUSE_FILTER_IGNORE
 add_child(surface);surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 viewport=SubViewport.new();viewport.disable_3d=false;viewport.own_world_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
 viewport.msaa_3d=Viewport.MSAA_2X;surface.add_child(viewport)
 var space:=Node3D.new();viewport.add_child(space)
 var env:=WorldEnvironment.new();env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#182823")
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#e4e6d5");env.environment.ambient_light_energy=.75
 space.add_child(env)
 for setting in [[Vector3(-32,-45,-20),Color("#ffe5bd"),1.1],[Vector3(-58,110,15),Color("#cfede1"),.65]]:
  var light:=DirectionalLight3D.new();light.rotation_degrees=setting[0];light.light_color=setting[1];light.light_energy=setting[2];space.add_child(light)
 camera=Camera3D.new();camera.position=Vector3(0,0,.68);camera.current=true;camera.fov=49.;space.add_child(camera)
 book=BookModel.new();space.add_child(book);book.rotation.x=PI*.5;book.effects_muted=effects_muted
 var ok:bool=book.setup(Catalog.card_id(item_id),progress,camera,Vector2(.58,.42)) if Catalog.is_card(item_id) else book.setup_legacy(item_id,title_text,manuscript,mark,progress,camera,Vector2(.58,.42),Catalog.ITEMS.get(item_id,_legacy_style))
 if not ok:
  close_reader.call_deferred()
  return
 book.changed.connect(_record)
 book.inspection_changed.connect(_inspection)
 _dock=HBoxContainer.new();add_child(_dock)
 _dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
 _dock.offset_left=14;_dock.offset_right=-14;_dock.offset_top=-56;_dock.offset_bottom=-8
 _open_button=Button.new();_open_button.custom_minimum_size=Vector2(120,44);_dock.add_child(_open_button);_open_button.pressed.connect(_open_or_close)
 _contents_button=Button.new();_contents_button.text="Оглавление";_contents_button.tooltip_text="Оглавление";_contents_button.custom_minimum_size=Vector2(45,44);_dock.add_child(_contents_button);_contents_button.pressed.connect(func():book.goto_page(0))
 _bookmark_button=Button.new();_bookmark_button.text="К закладке";_bookmark_button.tooltip_text="К первой сохранённой закладке";_bookmark_button.custom_minimum_size=Vector2(45,44);_dock.add_child(_bookmark_button);_bookmark_button.pressed.connect(func():book.goto_bookmark())
 _caption=Label.new();_caption.size_flags_horizontal=SIZE_EXPAND_FILL;_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;_caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;_caption.add_theme_color_override("font_color",Color("#e7d9b4"));_dock.add_child(_caption)
 _put_button=Button.new();_put_button.text="Убрать";_put_button.custom_minimum_size=Vector2(102,44);_dock.add_child(_put_button);_put_button.pressed.connect(close_reader)
 book.begin_inspection();resized.connect(_fit);_fit.call_deferred()
 _record()
func _fit()->void:
 if not is_instance_valid(camera):return
 var aspect:=size.x/maxf(1.,size.y)
 # Enough clearance for the physical cover and bottom controls, in both orientations.
 var fit_height:=maxf(.49,.65/maxf(aspect,.4))
 camera.position.z=maxf(.68,fit_height/(2.*tan(deg_to_rad(camera.fov*.5))))
 if is_instance_valid(_contents_button):
  var narrow:=size.x<560
  _contents_button.text="≡" if narrow else "Оглавление"
  _bookmark_button.text="★→" if narrow else "К закладке"
  _open_button.custom_minimum_size.x=65 if narrow else 120
  _put_button.custom_minimum_size.x=67 if narrow else 102
func _inspection(inspecting:bool)->void:
 _reading=not inspecting
 if is_instance_valid(_open_button):
  _open_button.text="Открыть" if inspecting else "Закрыть"
  _caption.text="Вращайте книгу" if inspecting else ""
  _contents_button.visible=not inspecting
  _bookmark_button.visible=not inspecting
 if _reading:revealed.emit()
func _record()->void:
 if not is_instance_valid(book):return
 page_index=book.legacy_page()
 progress=book.reading.duplicate(true)
 if is_instance_valid(_bookmark_button):_bookmark_button.disabled=book.reading.get("books",{}).get(book.book_id,{}).get("marks",[]).is_empty()
 progress_changed.emit(progress)
 changed.emit(page_index)
func close_reader()->void:
 if _closing:return
 if is_instance_valid(book) and book.is_transitioning():return
 _closing=true;_record();closed.emit(page_index)
func _open_or_close()->void:
 if not is_instance_valid(book):return
 if book.is_inspecting():book.open_from_inspection()
 else:book.close_to_inspection()
func request_turn(direction:int)->void:
 if not _reading or not is_instance_valid(book):return
 if direction>0:book.next_page()
 elif direction<0:book.prev_page()
func _press(id:int,p:Vector2)->void:
 if _pointer!=-2:return
 _pointer=id;_start=p;_last=p;_dragged=false
func _motion(id:int,p:Vector2)->void:
 if _pointer!=id or not is_instance_valid(book):return
 if p.distance_to(_start)>5.:_dragged=true
 if book.is_inspecting():book.inspect_drag(p-_last)
 _last=p
func _release(id:int,p:Vector2)->void:
 if _pointer!=id:return
 _pointer=-2
 if not is_instance_valid(book):return
 if book.is_inspecting():book.inspect_release()
 elif _dragged and absf(p.x-_start.x)>40.:request_turn(1 if p.x<_start.x else -1)
 elif not _dragged:
  var vp_scale:=Vector2(viewport.size)/Vector2(maxf(size.x,1.),maxf(size.y,1.))
  book.choose_screen(p*vp_scale)
func _gui_input(event:InputEvent)->void:
 if event is InputEventScreenTouch:
  if event.pressed:_press(event.index,event.position)
  else:_release(event.index,event.position)
 elif event is InputEventScreenDrag:_motion(event.index,event.position)
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  if event.pressed:_press(-1,event.position)
  else:_release(-1,event.position)
 elif event is InputEventMouseMotion:_motion(-1,event.position)
 else:return
 accept_event()
func _unhandled_key_input(event:InputEvent)->void:
 if not event is InputEventKey or not event.pressed or event.echo:return
 match event.keycode:
  KEY_PAGEUP:request_turn(-1)
  KEY_PAGEDOWN:request_turn(1)
  KEY_ENTER:_open_or_close()
  _:return
 get_viewport().set_input_as_handled()
