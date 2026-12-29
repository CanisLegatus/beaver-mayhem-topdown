extends Control
## Global inventory entry for the same rich physical book used in guard rooms.
signal exercise_requested(exercise:Dictionary)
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
# Camera framing and gesture arbitration are shared across all portable books.
var _dismiss_origin:=false
var _start_on_book:=false
var _dismiss_drag:=false
var _camera_target:=0.7
var _fit_points:=PackedVector3Array()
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
 var ok:bool=book.setup(Catalog.rich_id(item_id),progress,camera,Vector2(.58,.42)) if Catalog.is_rich(item_id) else book.setup_legacy(item_id,title_text,manuscript,mark,progress,camera,Vector2(.58,.42),Catalog.ITEMS.get(item_id,_legacy_style))
 if not ok:
  _closing=true
  closed.emit.call_deferred(page_index)
  return
 book.changed.connect(_record)
 book.exercise_requested.connect(func(exercise):exercise_requested.emit(exercise))
 book.inspection_changed.connect(_inspection)
 book.begin_inspection();resized.connect(_fit)
 _fit(true);_fit.call_deferred(true)
 _record()
func _physical_envelope()->PackedVector3Array:
 if not is_instance_valid(book):return PackedVector3Array()
 if book.has_method("visual_fit_points"):
  return book.call("visual_fit_points")
 var e:Vector2=book.extent
 var m:Node3D=book.get("_model")
 if not is_instance_valid(m):return PackedVector3Array()
 # The closed book occupies one side of the spine. During the fold the
 # complete spread is bounded; physical scale is untouched by camera framing.
 var closed_only:bool=book.is_inspecting() and not book.is_transitioning()
 var xmin:float=-e.x*.025 if closed_only else -.5*e.x
 var xmax:float=.50*e.x
 var points:=PackedVector3Array()
 for x in [xmin,xmax]:
  for y in [-.003,e.y*.10]:
   for z in [-e.y*.51,e.y*.51]:
    points.append(m.to_global(Vector3(x,y,z)))
 return points
func _fit(immediate:bool=false)->void:
 if not is_instance_valid(camera) or not is_instance_valid(book):return
 var aspect:=maxf(.1,size.x/maxf(1.,size.y))
 var tan_half:=tan(deg_to_rad(camera.fov*.5))
 _fit_points=_physical_envelope()
 var needed:=.16
 var margin_x:=.94
 var margin_y:=.92
 for p in _fit_points:
  var required:float=p.z+maxf(absf(p.x)/(aspect*tan_half*margin_x),absf(p.y)/(tan_half*margin_y))
  needed=maxf(needed,required)
 _camera_target=needed
 if immediate:camera.position.z=_camera_target
func _process(delta:float)->void:
 if not is_instance_valid(book) or not is_instance_valid(camera):return
 if book.is_inspecting() or book.is_transitioning() or absf(camera.position.z-_camera_target)>.001:
  _fit()
  # Smoothly zoom, but never let fast rotation clip a physical corner.
  camera.position.z=lerpf(camera.position.z,_camera_target,1.-exp(-12.*delta))
  var safe:=.10
  var aspect:=maxf(.1,size.x/maxf(1.,size.y));var t:=tan(deg_to_rad(camera.fov*.5))
  for p in _fit_points:
   safe=maxf(safe,p.z+maxf(absf(p.x)/(aspect*t*.99),absf(p.y)/(t*.99)))
  camera.position.z=maxf(camera.position.z,safe)
func _screen_point(local:Vector2)->Vector2:
 return local*Vector2(viewport.size)/Vector2(maxf(size.x,1.),maxf(size.y,1.))
func _physical_rect()->Rect2:
 if _fit_points.is_empty():return Rect2()
 var p:=camera.unproject_position(_fit_points[0]);var bounds:=Rect2(p,Vector2.ZERO)
 for point in _fit_points:bounds=bounds.expand(camera.unproject_position(point))
 return bounds
func _at_dismiss_edge(p:Vector2,on_book:bool)->bool:
 if not on_book:return true
 var rect:=_physical_rect()
 return p.y>=rect.end.y-maxf(18.,rect.size.y*.12)
func _inspection(inspecting:bool)->void:
 _reading=not inspecting
 _fit()
 if _reading:revealed.emit()
func _record()->void:
 if not is_instance_valid(book):return
 page_index=book.legacy_page()
 progress=book.reading.duplicate(true)
 progress_changed.emit(progress)
 changed.emit(page_index)
func close_reader()->void:
 if _closing:return
 if is_instance_valid(book):
  if book.is_transitioning():return
  if not book.is_inspecting():book.close_to_inspection();return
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
 if _pointer!=-2 or not is_instance_valid(book) or book.is_transitioning():return
 _pointer=id;_start=p;_last=p;_dragged=false;_dismiss_drag=false
 var screen:=_screen_point(p)
 var hit:String=book.book_hit(screen)
 _start_on_book=hit!="outside"
 _dismiss_origin=hit in ["outside","lower_edge"]
func _motion(id:int,p:Vector2)->void:
 if _pointer!=id or not is_instance_valid(book):return
 var delta:=p-_start
 if delta.length()>6.:_dragged=true
 var vertical_down:=delta.y>8. and delta.y>absf(delta.x)*1.25
 _dismiss_drag=_dismiss_origin and vertical_down
 # Dragging the middle of a closed volume must rotate, including pitch.
 # Only a pull down starting at its bottom edge or outside is dismissal.
 if book.is_inspecting() and _start_on_book and not _dismiss_drag and _dragged:
  book.inspect_drag(p-_last)
 _last=p
func _release(id:int,p:Vector2)->void:
 if _pointer!=id:return
 _pointer=-2
 if not is_instance_valid(book):return
 var delta:=p-_start
 var threshold:=maxf(42.,minf(60.,size.y*.12))
 var down:=_dismiss_origin and delta.y>=threshold and delta.y>absf(delta.x)*1.25
 if book.is_inspecting():book.inspect_release()
 if down:
  close_reader()
  return
 if book.is_inspecting():
  if not _dragged and _start_on_book and book.hit_book(_screen_point(p)):
   book.choose_screen(_screen_point(p))
 elif _dragged and _start_on_book and absf(delta.x)>=threshold and absf(delta.x)>absf(delta.y)*1.15:
  request_turn(1 if delta.x<0. else -1)
 elif not _dragged and _start_on_book:
  book.choose_screen(_screen_point(p))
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
  KEY_PAGEUP,KEY_LEFT:request_turn(-1)
  KEY_PAGEDOWN,KEY_RIGHT:request_turn(1)
  KEY_ENTER:_open_or_close()
  KEY_ESCAPE:close_reader()
  _:return
 get_viewport().set_input_as_handled()
